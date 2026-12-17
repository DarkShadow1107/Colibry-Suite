package com.colibry.desktop.cast

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Rect
import android.net.ConnectivityManager
import android.net.IpPrefix
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.PixelCopy
import android.view.View
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.net.Inet4Address
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.SocketTimeoutException
import java.security.SecureRandom
import java.util.concurrent.CompletableFuture
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import kotlin.math.roundToInt

/** A read-only view of the visible workspace, bound to one local network address. */
internal class WorkspaceBrowserReceiver(
    private val activity: Activity,
    private val workspace: View,
    private val onReady: (String, String) -> Unit,
    private val onFailure: (String) -> Unit,
) : AutoCloseable {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val deadlines = Executors.newSingleThreadScheduledExecutor()
    private val lock = Any()
    @Volatile private var closed = false
    private var server: ServerSocket? = null
    private var client: Socket? = null
    private var spareBitmap: Bitmap? = null // Main thread only.
    private var lastFrame: ByteArray? = null // Server thread only.
    private var lastCaptureAt = 0L
    private val code = SecureRandom().let { random ->
        val alphabet = "23456789abcdefghjkmnpqrstuvwxyz"
        buildString { repeat(12) { append(alphabet[random.nextInt(alphabet.length)]) } }
    }

    fun start() {
        worker.execute {
            try {
                listen()
            } catch (error: Exception) {
                main.post { if (!closed) onFailure(error.message ?: "Workspace sharing stopped.") }
            }
        }
    }

    private fun listen() {
        val connectivity = activity.getSystemService(ConnectivityManager::class.java)
        val candidates = listOfNotNull(connectivity.activeNetwork) + connectivity.allNetworks
        val (network, link) = candidates.distinct().firstNotNullOfOrNull { candidate ->
            val caps = connectivity.getNetworkCapabilities(candidate) ?: return@firstNotNullOfOrNull null
            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)) return@firstNotNullOfOrNull null
            if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) &&
                !caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) return@firstNotNullOfOrNull null
            connectivity.getLinkProperties(candidate)?.linkAddresses
                ?.filter { it.prefixLength > 0 && !it.address.isLinkLocalAddress && !it.address.isLoopbackAddress }
                ?.sortedByDescending { it.address is Inet4Address }?.firstOrNull()
                ?.let { candidate to it }
        } ?: error("Connect the phone to the same Wi-Fi or Ethernet network as the display.")
        val address = link.address
        val subnet = IpPrefix(address, link.prefixLength)
        ServerSocket().use { listener ->
            synchronized(lock) {
                if (closed) return
                listener.bind(InetSocketAddress(address, 0), 4)
                listener.soTimeout = 1000
                server = listener
            }
            val host = if (address is Inet4Address) address.hostAddress else "[${address.hostAddress?.substringBefore('%')}]"
            val url = "http://$host:${listener.localPort}"
            main.post { if (!closed) onReady(url, code) }
            while (!closed) {
                check(connectivity.getLinkProperties(network)?.linkAddresses?.contains(link) == true) {
                    "The local network disconnected. Start sharing again on the new network."
                }
                val connection = try { listener.accept() } catch (_: SocketTimeoutException) { continue }
                connection.use { socket ->
                    if (!subnet.contains(socket.inetAddress)) return@use
                    val deadline = synchronized(lock) {
                        if (closed) return
                        client = socket
                        deadlines.schedule({ runCatching { socket.close() } }, 4, TimeUnit.SECONDS)
                    }
                    try {
                        socket.soTimeout = 1500
                        serve(socket)
                    } catch (_: IOException) {
                        // A TV can abandon a page or frame request at any time.
                    } finally {
                        deadline.cancel(false)
                        synchronized(lock) { client = null }
                    }
                }
            }
        }
    }

    private fun serve(socket: Socket) {
        val input = socket.getInputStream().buffered()
        val headers = ByteArrayOutputStream()
        var tail = 0
        while (headers.size() < 8192) {
            val next = input.read()
            if (next < 0) return
            headers.write(next)
            tail = (tail shl 8) or next
            if (tail == 0x0d0a0d0a) break
        }
        if (tail != 0x0d0a0d0a) return
        val request = headers.toString("US-ASCII").substringBefore("\r\n").split(' ')
        if (request.size != 3 || request.first() != "GET") return
        val path = request[1]
        when (path) {
            "/" -> respond(socket, "200 OK", "text/html; charset=utf-8", PAIR_PAGE.toByteArray())
            "/view?code=$code" -> {
                val page = """<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
                    <title>Workspace</title><style>body{margin:0;background:#101521;color:white}
                    img{width:100vw;height:100vh;object-fit:contain}</style>
                    <noscript>Enable JavaScript for live updates. <a href="/frame/$code">Open current frame</a></noscript>
                    <img id="desk" alt="Waiting for Workspace">
                    <script>var img=document.getElementById('desk');
                    function frame(){img.src='/frame/$code?t='+Date.now()}
                    img.onload=function(){setTimeout(frame,200)};
                    img.onerror=function(){setTimeout(frame,1500)};frame();</script>"""
                respond(socket, "200 OK", "text/html; charset=utf-8", page.toByteArray())
            }
            else -> if (path.substringBefore('?') == "/frame/$code") {
                val now = SystemClock.elapsedRealtime()
                if (lastFrame == null || now - lastCaptureAt >= 200) {
                    lastFrame = capture()
                    lastCaptureAt = now
                }
                val jpeg = lastFrame
                if (jpeg == null) respond(socket, "503 Service Unavailable", "text/plain", byteArrayOf())
                else respond(socket, "200 OK", "image/jpeg", jpeg)
            } else {
                respond(socket, "404 Not Found", "text/plain", "Check the workspace code on the phone.".toByteArray())
            }
        }
    }

    private fun respond(socket: Socket, status: String, type: String, data: ByteArray) {
        val output = socket.getOutputStream().buffered()
        output.write(("HTTP/1.1 $status\r\nContent-Type: $type\r\nContent-Length: ${data.size}\r\n" +
            "Cache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Frame-Options: DENY\r\n" +
            "X-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n").toByteArray(Charsets.US_ASCII))
        output.write(data)
        output.flush()
    }

    private fun capture(): ByteArray? {
        val result = CompletableFuture<Bitmap?>()
        main.post {
            if (closed || result.isCancelled || !workspace.isShown || workspace.width < 1 || workspace.height < 1) {
                result.complete(null)
                return@post
            }
            val location = IntArray(2)
            workspace.getLocationInWindow(location)
            val rect = Rect(location[0], location[1], location[0] + workspace.width, location[1] + workspace.height)
            val scale = minOf(1f, 1280f / maxOf(rect.width(), rect.height()))
            val width = (rect.width() * scale).roundToInt().coerceAtLeast(1)
            val height = (rect.height() * scale).roundToInt().coerceAtLeast(1)
            var bitmap = spareBitmap
            spareBitmap = null
            if (bitmap == null || bitmap.width != width || bitmap.height != height) {
                bitmap?.recycle()
                bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            }
            val target = bitmap
            try {
                PixelCopy.request(activity.window, rect, target, { status ->
                    if (status != PixelCopy.SUCCESS || closed || !result.complete(target)) {
                        target.recycle()
                        result.complete(null)
                    }
                }, main)
            } catch (_: IllegalArgumentException) {
                target.recycle()
                result.complete(null)
            }
        }
        val bitmap = try {
            result.get(2, TimeUnit.SECONDS)
        } catch (_: TimeoutException) {
            if (result.cancel(false)) null else result.getNow(null)
        } ?: return null
        try {
            val bytes = ByteArrayOutputStream()
            return if (bitmap.compress(Bitmap.CompressFormat.JPEG, 72, bytes)) bytes.toByteArray() else null
        } finally {
            main.post { if (closed) bitmap.recycle() else spareBitmap = bitmap }
        }
    }

    override fun close() {
        synchronized(lock) {
            closed = true
            runCatching { server?.close() }
            runCatching { client?.close() }
        }
        deadlines.shutdownNow()
        worker.shutdown()
        spareBitmap?.recycle()
        spareBitmap = null
    }

    companion object {
        private const val PAIR_PAGE = """<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
            <title>Workspace</title><h1>Workspace</h1><form action="/view" method="get">
            <label>Workspace code <input name="code" maxlength="12" autocomplete="off" autocapitalize="none"></label>
            <button>View workspace</button></form>"""
    }
}
