package com.colibry.desktop.linux

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.net.LocalSocket
import android.net.LocalSocketAddress
import android.text.InputType
import android.text.Selection
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputConnection
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow

/** RFB 3.8 over a private Unix socket; the guest never listens on TCP. */
internal class FedoraDesktopView(
    context: Context,
    private val onDevice: Boolean = false,
    private val resizeWithWindow: Boolean = onDevice,
) : View(context), AutoCloseable {
    enum class ConnectionState { CONNECTING, READY, RECONNECTING, CLOSED }
    enum class TouchMode { DIRECT, SCROLL, RIGHT_CLICK }

    var touchMode = TouchMode.DIRECT
        set(value) {
            if (field == value) return
            releaseInput()
            field = value
        }

    private val mutableConnectionState = MutableStateFlow(ConnectionState.CONNECTING)
    val connectionState = mutableConnectionState.asStateFlow()
    @Volatile var receivedFrame = false
        private set
    @Volatile var startedDisplayStream = false
        private set
    private val frameLock = Any()
    private var frame: Bitmap? = null
    private val fit = RectF()
    private val paint = Paint(Paint.FILTER_BITMAP_FLAG).apply { color = Color.WHITE; textSize = 20f }
    private val writer = ThreadPoolExecutor(1, 1, 0, TimeUnit.SECONDS, ArrayBlockingQueue(128))
    private val writeLock = Any()
    private val requestLock = Any()
    private var frameRequested = false
    private var framesPaused = false
    @Volatile private var socket: LocalSocket? = null
    private data class DesktopScreen(val id: Int, val flags: Int)
    private class Connection(
        val socket: LocalSocket,
        val output: DataOutputStream,
        var size: LinuxViewportSize,
    ) {
        // The socket reader and writer both access these under writeLock.
        var screen: DesktopScreen? = null
        var resizePending = false
        var lastResize: LinuxViewportSize? = null
    }
    @Volatile private var connection: Connection? = null
    @Volatile private var desiredSize: LinuxViewportSize? = null
    @Volatile private var closed = false
    private var pointerButtons = 0
    private var wheelRemainder = 0f
    private var lastPointer: GuestPointer? = null
    private var touchScrollY: Float? = null
    private var rightClickStart: GuestPointer? = null
    private var rightClickX = 0f
    private var rightClickY = 0f
    private val touchSlop = ViewConfiguration.get(context).scaledTouchSlop
    private data class GuestPointer(val x: Int, val y: Int)
    private class PointerMove(var position: GuestPointer, val buttons: Int)
    private val pointerLock = Any()
    private var pendingMove: PointerMove? = null
    private val pressedKeys = mutableMapOf<Int, Int>()
    private var message = "Starting Linux desktop…"
    private var phoneCursor: Pair<Float, Float>? = null
    private val cursorPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val cursorPath = android.graphics.Path().apply {
        moveTo(0f, 0f); lineTo(0f, 22f); lineTo(6f, 17f)
        lineTo(10f, 25f); lineTo(14f, 23f); lineTo(10f, 15f); lineTo(18f, 15f); close()
    }

    fun setPhoneCursor(x: Float, y: Float) {
        phoneCursor = x to y
        postInvalidateOnAnimation()
    }

    fun fitPhoneCursor(x: Float, y: Float): Pair<Float, Float> {
        if (fit.width() <= 1f || fit.height() <= 1f) return x to y
        return x.coerceIn(fit.left, fit.right - 1f) to y.coerceIn(fit.top, fit.bottom - 1f)
    }

    init {
        isFocusableInTouchMode = true
        contentDescription = "Linux graphical desktop"
        // Serialize bitmap reads against the RFB decoder.
        setLayerType(LAYER_TYPE_SOFTWARE, null)
    }

    fun run(socketFile: File, process: Process) {
        startedDisplayStream = true
        val directory = checkNotNull(socketFile.parentFile)
        val failed = File(directory, "failure")
        val loggedOut = File(directory, "logged-out")
        var retries = 0
        while (!closed) {
            val remote = connect(socketFile, process, if (retries == 0) 100 else 2)
            val connectedAt = System.nanoTime()
            try {
                streamFrames(remote)
                return
            } catch (error: IOException) {
                if (closed) return
                if (error.cause is OutOfMemoryError) throw error
                if (System.nanoTime() - connectedAt >= TimeUnit.SECONDS.toNanos(20)) retries = 0
                if (retries >= 2 || !process.isAlive || failed.isFile || loggedOut.isFile) throw error
                retries++
                mutableConnectionState.compareAndSet(ConnectionState.READY, ConnectionState.RECONNECTING)
                mutableConnectionState.compareAndSet(ConnectionState.CONNECTING, ConnectionState.RECONNECTING)
                post(::releaseInput)
                postInvalidateOnAnimation()
                Thread.sleep(250L * retries)
            }
        }
    }

    private fun streamFrames(remote: LocalSocket) {
        try {
            val input = DataInputStream(BufferedInputStream(remote.inputStream))
            val output = DataOutputStream(BufferedOutputStream(remote.outputStream))
            val version = ByteArray(12).also(input::readFully).toString(Charsets.US_ASCII)
            require(version == "RFB 003.008\n") { "The guest returned an unsupported display protocol" }
            output.write(version.toByteArray(Charsets.US_ASCII))
            output.flush()
            val authTypes = ByteArray(input.readUnsignedByte()).also(input::readFully)
            require(authTypes.any { it == 1.toByte() }) { "The guest did not offer private-socket display access" }
            output.writeByte(1)
            output.flush()
            check(input.readInt() == 0) { "The guest rejected the display connection" }
            output.writeByte(1)
            output.flush()
            var width = input.readUnsignedShort()
            var height = input.readUnsignedShort()
            validateSize(width, height)
            skip(input, 16)
            skip(input, input.readInt())

            // RGB565 little-endian, true color. Request a separate cursor
            // so the workspace arrow is the only pointer drawn over Fedora.
            output.write(byteArrayOf(0, 0, 0, 0, 16, 16, 0, 1))
            output.writeShort(31)
            output.writeShort(63)
            output.writeShort(31)
            output.write(byteArrayOf(11, 5, 0, 0, 0, 0))
            output.writeByte(2)
            output.writeByte(0)
            output.writeShort(if (resizeWithWindow) 4 else 3)
            output.writeInt(0)
            output.writeInt(-239)
            if (resizeWithWindow) output.writeInt(EXTENDED_DESKTOP_SIZE)
            output.writeInt(DESKTOP_SIZE)
            output.flush()
            replaceFrame(width, height)
            if (closed) return
            synchronized(requestLock) { frameRequested = false }
            val session = Connection(remote, output, LinuxViewportSize(width, height))
            connection = session
            val rgb = ByteArray(LinuxViewportSize.MAX_EDGE * STRIP_ROWS * 2)
            val pixels = IntArray(LinuxViewportSize.MAX_EDGE * STRIP_ROWS)
            val discard = ByteArray(4096)
            requestFrameIfNeeded(output, width, height, incremental = false)
            remote.soTimeout = 0  // an unchanged desktop can legitimately stay idle
            while (!closed) {
                val messageType = input.readUnsignedByte()
                // Idle is normal; a message that stops midway should not
                // hold a frozen display open indefinitely.
                remote.soTimeout = 8_000
                when (messageType) {
                    0 -> {
                        input.readUnsignedByte()
                        val count = input.readUnsignedShort()
                        require(count <= 4096) { "Too many display rectangles" }
                        var updatedPixels = 0
                        var resized = false
                        var extendedResize = false
                        repeat(count) {
                            val x = input.readUnsignedShort()
                            val y = input.readUnsignedShort()
                            val w = input.readUnsignedShort()
                            val h = input.readUnsignedShort()
                            val encoding = input.readInt()
                            if (encoding == DESKTOP_SIZE || (resizeWithWindow && encoding == EXTENDED_DESKTOP_SIZE)) {
                                if (encoding == EXTENDED_DESKTOP_SIZE) {
                                    extendedResize = true
                                    if (!readDesktopLayout(input, session, x, y, LinuxViewportSize(w, h), discard)) return@repeat
                                }
                                validateSize(w, h)
                                if (width != w || height != h) {
                                    width = w
                                    height = h
                                    replaceFrame(w, h)
                                    resized = true
                                    updatedPixels = 0
                                }
                                return@repeat
                            }
                            if (encoding == -239) {
                                require(w <= 512 && h <= 512) { "Invalid guest cursor update" }
                                skip(input, w * h * 2 + ((w + 7) / 8) * h, discard)
                                return@repeat
                            }
                            require(encoding == 0 && w > 0 && h > 0 &&
                                x + w <= width && y + h <= height) { "Invalid guest display rectangle ($x,$y ${w}×$h, encoding $encoding)" }
                            updatedPixels += w * h
                            require(updatedPixels <= width * height * 4) { "Guest display update is too large" }
                            for (row in 0 until h step STRIP_ROWS) {
                                val rows = minOf(STRIP_ROWS, h - row)
                                val area = w * rows
                                input.readFully(rgb, 0, area * 2)
                                for (index in 0 until area) {
                                    val offset = index * 2
                                    val value = (rgb[offset].toInt() and 255) or ((rgb[offset + 1].toInt() and 255) shl 8)
                                    pixels[index] = RGB565_COLORS[value]
                                }
                                synchronized(frameLock) { frame?.setPixels(pixels, 0, w, x, y + row, w, rows) }
                            }
                        }
                        if (updatedPixels != 0 || resized) {
                            if (updatedPixels != 0) receivedFrame = true
                            if (receivedFrame || !onDevice) {
                                mutableConnectionState.compareAndSet(ConnectionState.CONNECTING, ConnectionState.READY)
                                mutableConnectionState.compareAndSet(ConnectionState.RECONNECTING, ConnectionState.READY)
                            }
                            postInvalidateOnAnimation()
                        }
                        synchronized(requestLock) { frameRequested = false }
                        if (resizeWithWindow) synchronized(writeLock) { requestDesktopResize(session) }
                        // ExtendedDesktopSize is itself returned on full update requests.
                        requestFrameIfNeeded(output, width, height, incremental = extendedResize || !resized)
                    }
                    1 -> {
                        skip(input, 3)
                        skip(input, input.readUnsignedShort() * 6, discard)
                    }
                    2 -> Unit // bell
                    3 -> {
                        skip(input, 3)
                        skip(input, input.readInt(), discard)
                    }
                    else -> error("Unsupported guest display message")
                }
                remote.soTimeout = 0
            }
        } finally {
            connection = null
            writer.queue.clear()
            synchronized(pointerLock) { pendingMove = null }
            runCatching { remote.close() }
        }
    }

    private fun validateSize(width: Int, height: Int) {
        require(LinuxViewportSize(width, height).isSupported) {
            "Guest resolution ${width}×$height exceeds the display client's supported size"
        }
    }

    fun resizeDesktop(size: LinuxViewportSize) {
        if (!resizeWithWindow || size == desiredSize) return
        desiredSize = size
        val session = connection ?: return
        send {
            if (connection === session) requestDesktopResize(session)
        }
    }

    // ExtendedDesktopSize is advertised only for the on-device viewer.
    // On success the server sends the new dimensions; a denied resize leaves the previous frame intact.
    private fun readDesktopLayout(
        input: DataInputStream,
        session: Connection,
        reason: Int,
        result: Int,
        size: LinuxViewportSize,
        discard: ByteArray,
    ): Boolean {
        val screenCount = input.readUnsignedByte()
        skip(input, 3, discard)
        val accepted = reason != 1 || result == 0
        val screen = if (accepted && screenCount == 1) {
            val id = input.readInt()
            skip(input, 8, discard)
            DesktopScreen(id, input.readInt())
        } else {
            skip(input, screenCount * 16, discard)
            null
        }
        synchronized(writeLock) {
            if (reason == 1) session.resizePending = false
            if (accepted) {
                session.size = size
                session.screen = screen
            }
        }
        return accepted
    }

    private fun requestDesktopResize(session: Connection) {
        val size = desiredSize ?: return
        val screen = session.screen ?: return
        if (session.resizePending || size == session.size || size === session.lastResize) return
        session.output.apply {
            writeByte(251) // SetDesktopSize
            writeByte(0)
            writeShort(size.width)
            writeShort(size.height)
            writeByte(1)
            writeByte(0)
            writeInt(screen.id)
            writeShort(0) // single screen at x=0, y=0
            writeShort(0)
            writeShort(size.width)
            writeShort(size.height)
            writeInt(screen.flags)
            flush()
        }
        session.lastResize = size
        session.resizePending = true
    }

    private fun replaceFrame(width: Int, height: Int) {
        synchronized(frameLock) {
            if (closed) return
            val old = frame
            if (old?.width == width && old.height == height) return
            if (onDevice) {
                frame = null
                old?.recycle()
            }
            try {
                frame = Bitmap.createBitmap(width, height, Bitmap.Config.RGB_565)
            } catch (error: OutOfMemoryError) {
                if (!onDevice) throw error
                throw IOException("Android could not allocate the ${width}×$height Linux display.", error)
            }
            if (!onDevice) old?.recycle()
        }
    }

    private fun connect(file: File, process: Process, timeoutSeconds: Long): LocalSocket {
        val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(timeoutSeconds)
        val ready = File(file.parentFile, "ready")
        while (!closed && process.isAlive && System.nanoTime() < deadline) {
            if (!ready.isFile) {
                Thread.sleep(100)
                continue
            }
            val candidate = LocalSocket()
            socket = candidate
            try {
                if (closed) throw IOException("Display closed")
                candidate.connect(LocalSocketAddress(file.absolutePath, LocalSocketAddress.Namespace.FILESYSTEM))
                check(candidate.peerCredentials.uid == android.os.Process.myUid()) { "Unexpected guest display owner" }
                candidate.soTimeout = 5_000
                return candidate
            } catch (error: IOException) {
                candidate.close()
                if (!closed) Thread.sleep(100)
            } catch (error: Exception) {
                candidate.close()
                throw error
            }
        }
        throw IOException("The guest did not open its private display. See the Linux output in recovery.")
    }

    private fun skip(input: DataInputStream, length: Int, buffer: ByteArray = ByteArray(4096)) {
        require(length in 0..1_048_576) { "Invalid display metadata length" }
        var remaining = length
        while (remaining > 0) {
            val count = minOf(remaining, buffer.size)
            input.readFully(buffer, 0, count)
            remaining -= count
        }
    }

    private fun requestFrameIfNeeded(output: DataOutputStream, width: Int, height: Int, incremental: Boolean) {
        synchronized(requestLock) {
            if (closed || framesPaused || frameRequested) return
            frameRequested = true
        }
        synchronized(writeLock) {
            output.writeByte(3)
            output.writeByte(if (incremental) 1 else 0)
            output.writeShort(0)
            output.writeShort(0)
            output.writeShort(width)
            output.writeShort(height)
            output.flush()
        }
    }

    fun pauseFrames() {
        releaseInput()
        synchronized(requestLock) { framesPaused = true }
    }

    fun resumeFrames() {
        synchronized(requestLock) { framesPaused = false }
        val size = synchronized(frameLock) { frame?.let { it.width to it.height } } ?: return
        send { requestFrameIfNeeded(this, size.first, size.second, incremental = false) }
    }

    fun showFailure(error: String?) {
        synchronized(frameLock) {
            frame?.recycle()
            frame = null
        }
        message = error ?: "Linux desktop ended"
        invalidate()
    }

    override fun onDraw(canvas: Canvas) {
        canvas.drawColor(0xFF101521.toInt())
        synchronized(frameLock) {
            val bitmap = frame
            if (bitmap == null) {
                if (!onDevice) canvas.drawText(message.take(96), 16f, 36f, paint)
                fit.setEmpty()
                return
            }
            val aspectError = kotlin.math.abs(bitmap.width.toLong() * height - bitmap.height.toLong() * width)
            if (onDevice && aspectError <= maxOf(width, height)) {
                // Ignore whole-pixel rounding at 720p so no seam is left at the edge.
                fit.set(0f, 0f, width.toFloat(), height.toFloat())
            } else {
                val scale = minOf(width.toFloat() / bitmap.width, height.toFloat() / bitmap.height)
                val w = bitmap.width * scale
                val h = bitmap.height * scale
                fit.set((width - w) / 2, (height - h) / 2, (width + w) / 2, (height + h) / 2)
            }
            canvas.drawBitmap(bitmap, null, fit, paint)
            phoneCursor?.let { (x, y) ->
                canvas.save()
                canvas.translate(x, y)
                cursorPaint.color = Color.WHITE; cursorPaint.style = Paint.Style.FILL
                canvas.drawPath(cursorPath, cursorPaint)
                cursorPaint.color = Color.BLACK; cursorPaint.style = Paint.Style.STROKE; cursorPaint.strokeWidth = 2f
                canvas.drawPath(cursorPath, cursorPaint)
                canvas.restore()
            }
            if (!onDevice && connectionState.value == ConnectionState.RECONNECTING) {
                canvas.drawText("Reconnecting to Linux desktop…", 16f, 36f, paint)
            }
        }
    }

    private fun send(command: DataOutputStream.() -> Unit): Boolean {
        val target = connection ?: return false
        if (closed) return false
        return try {
            writer.execute {
                try {
                    synchronized(writeLock) {
                        if (connection === target) {
                            target.output.command()
                            target.output.flush()
                        }
                    }
                } catch (_: IOException) {
                    runCatching { target.socket.close() }
                }
            }
            true
        } catch (_: RejectedExecutionException) {
            // Disconnect rather than silently lose a button/key release.
            runCatching { target.socket.close() }
            false
        }
    }

    private fun guestPointer(event: MotionEvent, clamp: Boolean): GuestPointer? {
        if (connectionState.value != ConnectionState.READY) return null
        val size = synchronized(frameLock) { frame?.let { it.width to it.height } } ?: return null
        if (fit.isEmpty || (!clamp && !fit.contains(event.x, event.y))) return null
        val x = ((event.x - fit.left) * size.first / fit.width()).toInt().coerceIn(0, size.first - 1)
        val y = ((event.y - fit.top) * size.second / fit.height()).toInt().coerceIn(0, size.second - 1)
        return GuestPointer(x, y)
    }

    private fun movePointer(position: GuestPointer) {
        lastPointer = position
        synchronized(pointerLock) {
            pendingMove?.let {
                it.position = position
                return
            }
            val move = PointerMove(position, pointerButtons)
            pendingMove = move
            val queued = send {
                val point = synchronized(pointerLock) {
                    if (pendingMove === move) pendingMove = null
                    move.position
                }
                writePointer(point.x, point.y, move.buttons)
            }
            if (!queued) pendingMove = null
        }
    }

    private fun sendPointer(position: GuestPointer, buttons: Int, wheel: Int = 0) {
        lastPointer = position
        // Button and wheel changes close the previous motion batch. New
        // positions cannot move ahead of a press or release in the queue.
        synchronized(pointerLock) {
            pendingMove = null
            send {
                if (wheel == 0) {
                    writePointer(position.x, position.y, buttons)
                } else {
                    repeat(kotlin.math.abs(wheel)) {
                        writePointer(position.x, position.y, buttons or (if (wheel > 0) 8 else 16))
                        writePointer(position.x, position.y, buttons)
                    }
                }
            }
        }
    }

    private fun DataOutputStream.writePointer(x: Int, y: Int, buttons: Int) {
        writeByte(5)
        writeByte(buttons)
        writeShort(x)
        writeShort(y)
    }

    private fun mouseButtons(event: MotionEvent): Int {
        var mask = 0
        if (event.buttonState and MotionEvent.BUTTON_PRIMARY != 0) mask = mask or 1
        if (event.buttonState and MotionEvent.BUTTON_TERTIARY != 0) mask = mask or 2
        if (event.buttonState and MotionEvent.BUTTON_SECONDARY != 0) mask = mask or 4
        return mask
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.deviceId != 0 && phoneCursor != null) { phoneCursor = null; invalidate() }
        if (touchMode != TouchMode.DIRECT && event.pointerCount > 0 && event.getToolType(0) == MotionEvent.TOOL_TYPE_FINGER) {
            return handleAlternateTouch(event)
        }
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                val point = guestPointer(event, clamp = false) ?: return false
                requestFocus()
                pointerButtons = mouseButtons(event).takeUnless { it == 0 } ?: 1
                sendPointer(point, pointerButtons)
            }
            MotionEvent.ACTION_MOVE -> {
                if (pointerButtons == 0) return false
                guestPointer(event, clamp = true)?.let(::movePointer)
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                if (pointerButtons == 0) return false
                pointerButtons = 0
                (guestPointer(event, clamp = true) ?: lastPointer)?.let { sendPointer(it, 0) }
            }
            MotionEvent.ACTION_POINTER_DOWN, MotionEvent.ACTION_POINTER_UP -> {
                if (pointerButtons != 0) releasePointer()
            }
            else -> return false
        }
        return true
    }

    private fun handleAlternateTouch(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                val point = guestPointer(event, clamp = false) ?: return false
                requestFocus()
                if (touchMode == TouchMode.RIGHT_CLICK) {
                    rightClickStart = point
                    rightClickX = event.x
                    rightClickY = event.y
                } else {
                    touchScrollY = event.y
                }
            }
            MotionEvent.ACTION_MOVE -> {
                if (rightClickStart != null && (kotlin.math.abs(event.x - rightClickX) > touchSlop ||
                        kotlin.math.abs(event.y - rightClickY) > touchSlop)) {
                    rightClickStart = null
                }
                val previous = touchScrollY ?: return true
                val stepHeight = 24 * resources.displayMetrics.density
                val steps = ((event.y - previous) / stepHeight).toInt().coerceIn(-8, 8)
                if (steps != 0) {
                    touchScrollY = previous + steps * stepHeight
                    guestPointer(event, clamp = true)?.let { sendPointer(it, 0, wheel = steps) }
                }
            }
            MotionEvent.ACTION_UP -> {
                val start = rightClickStart
                releasePointer()
                if (start != null) {
                    synchronized(pointerLock) {
                        pendingMove = null
                        lastPointer = start
                        send {
                            writePointer(start.x, start.y, 4)
                            writePointer(start.x, start.y, 0)
                        }
                    }
                    touchMode = TouchMode.DIRECT
                }
            }
            MotionEvent.ACTION_CANCEL, MotionEvent.ACTION_POINTER_DOWN -> releasePointer()
        }
        return true
    }

    override fun onHoverEvent(event: MotionEvent): Boolean {
        if (event.deviceId != 0 && phoneCursor != null) { phoneCursor = null; invalidate() }
        if (event.actionMasked != MotionEvent.ACTION_HOVER_EXIT) {
            guestPointer(event, clamp = false)?.let(::movePointer)
        }
        return true
    }

    override fun onGenericMotionEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_BUTTON_PRESS ||
            event.actionMasked == MotionEvent.ACTION_BUTTON_RELEASE) {
            val point = guestPointer(event, clamp = pointerButtons != 0) ?: return false
            val buttons = mouseButtons(event)
            if (buttons != pointerButtons) {
                if (buttons != 0) requestFocus()
                pointerButtons = buttons
                sendPointer(point, buttons)
            }
            return true
        }
        if (event.actionMasked != MotionEvent.ACTION_SCROLL) return super.onGenericMotionEvent(event)
        val point = guestPointer(event, clamp = false) ?: return false
        wheelRemainder += event.getAxisValue(MotionEvent.AXIS_VSCROLL)
        val steps = wheelRemainder.toInt().coerceIn(-8, 8)
        wheelRemainder %= 1f
        if (steps != 0) sendPointer(point, pointerButtons, wheel = steps)
        return true
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent) =
        handleKey(keyCode, event, true) || super.onKeyDown(keyCode, event)

    override fun onKeyUp(keyCode: Int, event: KeyEvent) =
        handleKey(keyCode, event, false) || super.onKeyUp(keyCode, event)

    private fun handleKey(keyCode: Int, event: KeyEvent, down: Boolean): Boolean {
        if (connectionState.value != ConnectionState.READY) return false
        if (!down) {
            val pressed = pressedKeys.remove(keyCode) ?: return false
            send { key(pressed, false) }
            return true
        }
        val keysym = when (keyCode) {
            KeyEvent.KEYCODE_DEL -> LinuxKey.BACKSPACE
            KeyEvent.KEYCODE_FORWARD_DEL -> LinuxKey.DELETE
            KeyEvent.KEYCODE_TAB -> LinuxKey.TAB
            KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> LinuxKey.ENTER
            KeyEvent.KEYCODE_ESCAPE -> LinuxKey.ESCAPE
            KeyEvent.KEYCODE_DPAD_LEFT -> LinuxKey.LEFT
            KeyEvent.KEYCODE_DPAD_UP -> LinuxKey.UP
            KeyEvent.KEYCODE_DPAD_RIGHT -> LinuxKey.RIGHT
            KeyEvent.KEYCODE_DPAD_DOWN -> LinuxKey.DOWN
            KeyEvent.KEYCODE_MOVE_HOME -> LinuxKey.HOME
            KeyEvent.KEYCODE_MOVE_END -> LinuxKey.END
            KeyEvent.KEYCODE_PAGE_UP -> LinuxKey.PAGE_UP
            KeyEvent.KEYCODE_PAGE_DOWN -> LinuxKey.PAGE_DOWN
            KeyEvent.KEYCODE_INSERT -> LinuxKey.INSERT
            KeyEvent.KEYCODE_CTRL_LEFT -> LinuxKey.Modifier.CTRL.left
            KeyEvent.KEYCODE_CTRL_RIGHT -> LinuxKey.Modifier.CTRL.right
            KeyEvent.KEYCODE_ALT_LEFT -> LinuxKey.Modifier.ALT.left
            KeyEvent.KEYCODE_ALT_RIGHT -> LinuxKey.Modifier.ALT.right
            KeyEvent.KEYCODE_SHIFT_LEFT -> LinuxKey.Modifier.SHIFT.left
            KeyEvent.KEYCODE_SHIFT_RIGHT -> LinuxKey.Modifier.SHIFT.right
            KeyEvent.KEYCODE_META_LEFT -> LinuxKey.Modifier.SUPER.left
            KeyEvent.KEYCODE_META_RIGHT -> LinuxKey.Modifier.SUPER.right
            in KeyEvent.KEYCODE_F1..KeyEvent.KEYCODE_F12 -> LinuxKey.F1 + keyCode - KeyEvent.KEYCODE_F1
            else -> LinuxKey.fromCodePoint(event.getUnicodeChar(event.metaState and
                (KeyEvent.META_CTRL_MASK or KeyEvent.META_ALT_MASK).inv()))
        }
        if (keysym == 0) return false
        val pressed = pressedKeys.getOrPut(keyCode) { keysym }
        send { key(pressed, true) }
        return true
    }

    override fun onFocusChanged(gainFocus: Boolean, direction: Int, previouslyFocusedRect: Rect?) {
        super.onFocusChanged(gainFocus, direction, previouslyFocusedRect)
        if (!gainFocus) releaseInput()
    }

    fun releaseInput() {
        releasePointer()
        val release = pressedKeys.values.toList().asReversed()
        pressedKeys.clear()
        if (release.isNotEmpty()) send { release.forEach { key(it, false) } }
    }

    private fun releasePointer() {
        if (pointerButtons != 0) {
            pointerButtons = 0
            lastPointer?.let { sendPointer(it, 0) }
        }
        wheelRemainder = 0f
        touchScrollY = null
        rightClickStart = null
    }

    override fun onCheckIsTextEditor() = !onDevice

    override fun onCreateInputConnection(outAttrs: EditorInfo): InputConnection {
        if (onDevice) return BaseInputConnection(this, true)
        outAttrs.inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS or
            InputType.TYPE_TEXT_FLAG_MULTI_LINE
        outAttrs.imeOptions = EditorInfo.IME_FLAG_NO_EXTRACT_UI or EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING or
            EditorInfo.IME_ACTION_NONE
        // Keep IME composition local until the user commits it. The guest
        // receives the committed string once, without the intermediate edits.
        return object : BaseInputConnection(this, true) {
            override fun commitText(text: CharSequence?, newCursorPosition: Int): Boolean {
                return commitToGuest(text ?: "")
            }

            override fun finishComposingText(): Boolean = commitToGuest(editable ?: "")

            private fun commitToGuest(text: CharSequence): Boolean {
                val value = text.take(16384).toString()
                val accepted = value.isEmpty() || (connectionState.value == ConnectionState.READY && send {
                    value.codePoints().forEach { point ->
                        val symbol = LinuxKey.fromCodePoint(point)
                        if (symbol != 0) tapKey(symbol)
                    }
                })
                // Discard pending edits on disconnect rather than replaying
                // them in an unrelated guest window after reconnection.
                editable?.let { local ->
                    removeComposingSpans(local)
                    local.clear()
                    Selection.setSelection(local, 0)
                }
                return accepted
            }

            override fun deleteSurroundingText(beforeLength: Int, afterLength: Int): Boolean {
                if (!editable.isNullOrEmpty()) return super.deleteSurroundingText(beforeLength, afterLength)
                if (connectionState.value != ConnectionState.READY) return false
                return send {
                    repeat(beforeLength.coerceIn(0, 4096)) { tapKey(LinuxKey.BACKSPACE) }
                    repeat(afterLength.coerceIn(0, 4096)) { tapKey(LinuxKey.DELETE) }
                }
            }

            override fun deleteSurroundingTextInCodePoints(beforeLength: Int, afterLength: Int): Boolean {
                return if (!editable.isNullOrEmpty()) super.deleteSurroundingTextInCodePoints(beforeLength, afterLength)
                else deleteSurroundingText(beforeLength, afterLength)
            }
        }
    }

    private fun DataOutputStream.tapKey(keysym: Int) {
        key(keysym, true)
        key(keysym, false)
    }

    private fun DataOutputStream.key(keysym: Int, down: Boolean) {
        writeByte(4)
        writeByte(if (down) 1 else 0)
        writeShort(0)
        writeInt(keysym)
    }

    override fun close() {
        closed = true
        mutableConnectionState.value = ConnectionState.CLOSED
        connection = null
        writer.shutdownNow()
        runCatching { socket?.close() }
        showFailure(null)
    }

    private companion object {
        const val DESKTOP_SIZE = -223
        const val EXTENDED_DESKTOP_SIZE = -308
        const val STRIP_ROWS = 32
        val RGB565_COLORS = IntArray(65_536) { value ->
            Color.rgb((value ushr 11) * 255 / 31, ((value ushr 5) and 63) * 255 / 63, (value and 31) * 255 / 31)
        }
    }
}
