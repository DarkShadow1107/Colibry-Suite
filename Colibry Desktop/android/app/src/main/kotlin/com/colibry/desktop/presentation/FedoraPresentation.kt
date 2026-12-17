package com.colibry.desktop.presentation

import android.app.Presentation
import android.content.Context
import android.os.Bundle
import android.os.PowerManager
import android.os.SystemClock
import android.view.Display
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.widget.FrameLayout
import com.colibry.desktop.linux.FedoraDesktopView
import com.colibry.desktop.linux.FedoraEnvironment
import kotlin.math.min

/** A full-screen guest, owned by the display service rather than the phone activity. */
internal class FedoraPresentation(context: Context, display: Display, private val fedora: FedoraEnvironment,
    private val lowerDisplayLoad: Boolean, private val ended: (String?) -> Unit) :
    Presentation(context, display) {
    private lateinit var guest: FedoraDesktopView
    val connectionState get() = if (::guest.isInitialized) guest.connectionState else null
    private val cpu = context.getSystemService(PowerManager::class.java)
        .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Colibry:ExternalFedora")
    private var released = false
    private var x = 0f
    private var y = 0f
    private var down = 0L
    private var dragging = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        guest = FedoraDesktopView(context)
        // A Presentation's decor view may not exist during onCreate. Ask the
        // attached content view for its controller instead of dereferencing
        // the window's not-yet-created decor.
        guest.addOnAttachStateChangeListener(object : View.OnAttachStateChangeListener {
            override fun onViewAttachedToWindow(view: View) {
                view.windowInsetsController?.let { controller ->
                    controller.systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                    controller.hide(WindowInsets.Type.systemBars())
                }
            }

            override fun onViewDetachedFromWindow(view: View) = Unit
        })
        setContentView(FrameLayout(context).apply { addView(guest, FrameLayout.LayoutParams(-1, -1)) })
        guest.requestFocus()
        val mode = display.mode
        val maxWidth = if (lowerDisplayLoad) 1280.0 else 1920.0
        val maxHeight = if (lowerDisplayLoad) 800.0 else 1200.0
        val scale = min(1.0, min(maxWidth / mode.physicalWidth, maxHeight / mode.physicalHeight))
        val width = (mode.physicalWidth * scale).toInt().coerceAtLeast(1)
        val height = (mode.physicalHeight * scale).toInt().coerceAtLeast(1)
        guest.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            if (guest.width > 0 && guest.height > 0) {
                x = x.coerceIn(0f, (guest.width - 1).toFloat())
                y = y.coerceIn(0f, (guest.height - 1).toFloat())
            }
        }
        guest.post {
            if (!released && guest.width > 0 && guest.height > 0) {
                x = guest.width / 2f
                y = guest.height / 2f
            }
        }
        cpu.acquire()
        if (!fedora.startGraphics(guest, width, height, guest::run, preferDisplayAudio = true) { error ->
                if (!released) ended(error)
            }) {
            guest.post { if (!released) ended("Linux is busy. Finish its current operation and try again.") }
        }
    }

    fun move(dx: Float, dy: Float) {
        if (!ready() || !dx.isFinite() || !dy.isFinite()) return
        val (left, top) = guest.fitPhoneCursor(x + dx, y + dy)
        x = left
        y = top
        guest.setPhoneCursor(x, y)
        pointer(if (dragging) MotionEvent.ACTION_MOVE else MotionEvent.ACTION_HOVER_MOVE,
            if (dragging) MotionEvent.BUTTON_PRIMARY else 0)
    }
    fun click(secondary: Boolean = false) {
        if (!ready()) return
        if (dragging) { drag(false); return }
        pointer(MotionEvent.ACTION_DOWN, if (secondary) MotionEvent.BUTTON_SECONDARY else MotionEvent.BUTTON_PRIMARY)
        pointer(MotionEvent.ACTION_UP, 0)
    }
    fun drag(active: Boolean) {
        if (!ready() || active == dragging) return
        dragging = active
        pointer(if (active) MotionEvent.ACTION_DOWN else MotionEvent.ACTION_UP,
            if (active) MotionEvent.BUTTON_PRIMARY else 0)
    }
    fun cancelDrag() {
        if (!dragging) return
        dragging = false
        if (ready()) pointer(MotionEvent.ACTION_CANCEL, 0)
    }
    fun scroll(amount: Float) {
        if (ready() && amount.isFinite() && amount != 0f) pointer(MotionEvent.ACTION_SCROLL, 0, amount)
    }
    fun type(text: String): Boolean =
        ready() && guest.onCreateInputConnection(android.view.inputmethod.EditorInfo()).commitText(text.take(16384), 1)
    fun backspace() {
        if (ready()) guest.onCreateInputConnection(android.view.inputmethod.EditorInfo()).deleteSurroundingText(1, 0)
    }
    private fun ready() = !released && ::guest.isInitialized && guest.width > 0 && guest.height > 0 &&
        guest.connectionState.value == FedoraDesktopView.ConnectionState.READY
    private fun pointer(action: Int, buttons: Int, scroll: Float = 0f) {
        val (left, top) = guest.fitPhoneCursor(x, y)
        x = left
        y = top
        val now = SystemClock.uptimeMillis()
        if (action == MotionEvent.ACTION_DOWN) down = now
        val props = MotionEvent.PointerProperties().apply { id = 0; toolType = MotionEvent.TOOL_TYPE_MOUSE }
        val coords = MotionEvent.PointerCoords().apply { this.x = this@FedoraPresentation.x; this.y = this@FedoraPresentation.y; setAxisValue(MotionEvent.AXIS_VSCROLL, scroll) }
        val event = MotionEvent.obtain(down, now, action, 1, arrayOf(props), arrayOf(coords), 0, buttons, 1f, 1f, 0, 0, InputDevice.SOURCE_MOUSE, 0)
        try {
            if (action == MotionEvent.ACTION_HOVER_MOVE) guest.onHoverEvent(event)
            else if (action == MotionEvent.ACTION_SCROLL) guest.dispatchGenericMotionEvent(event)
            else guest.dispatchTouchEvent(event)
        } finally { event.recycle() }
    }
    override fun dismiss() {
        if (!released) {
            cancelDrag()
            released = true
            if (::guest.isInitialized) { fedora.stopGraphics(guest); guest.close() }
            if (cpu.isHeld) cpu.release()
        }
        super.dismiss()
    }
}
