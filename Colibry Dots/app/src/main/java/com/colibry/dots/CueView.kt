package com.colibry.dots

import android.content.Context
import android.graphics.*
import android.hardware.input.InputManager
import android.os.SystemClock
import android.view.*
import android.view.WindowManager.LayoutParams
import kotlin.math.*

/** Only this non-interactive canvas is placed outside the activity. */
internal class CueView(context: Context) :
    View(context), Choreographer.FrameCallback {
    private val core = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rim = Paint(Paint.ANTI_ALIAS_FLAG)
    private val clock = Choreographer.getInstance()
    private val flow = DotFlow()
    private val alphaSpring = Spring()
    private var insets = Insets.NONE
    private var lastFrame = 0L
    private var queued = false
    private var target = Cue()
    private var demoStart = 0L
    private var idle = false
    private val dim = Runnable { idle = true; schedule() }
    var frameMs = 0
        private set
    var batterySaver = false
    var options = Options()
        set(value) {
            if (field == value) return
            field = value
            updateIdle()
            schedule()
        }

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        isFocusable = false
        isClickable = false
        setOnApplyWindowInsetsListener { _, window ->
            insets = window.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout() or
                WindowInsets.Type.ime() or WindowInsets.Type.mandatorySystemGestures())
            invalidate()
            window
        }
    }

    fun show(cue: Cue) {
        if (target == cue) return
        val wasStill = still()
        target = cue
        if (wasStill != still() || !cue.ready) updateIdle()
        if (cue.ready || cue.confidence > 0f || alphaSpring.position > 0f) schedule()
    }

    private fun still() = target.ready && target.x == 0f && target.y == 0f
    private fun updateIdle() {
        removeCallbacks(dim)
        idle = false
        if (options.fade && still() && demoStart == 0L && isAttachedToWindow) postDelayed(dim, 2400)
    }

    fun simulate(enabled: Boolean) {
        if (enabled == (demoStart != 0L)) return
        demoStart = if (enabled) SystemClock.elapsedRealtime() else 0L
        flow.reset()
        show(Cue(confidence = 1f, hint = ""))
        updateIdle()
        schedule()
    }

    fun showStill() {
        flow.reset()
        show(Cue(confidence = 1f, hint = ""))
        schedule()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        requestApplyInsets()
        updateIdle()
        schedule()
    }

    override fun onDetachedFromWindow() {
        clock.removeFrameCallback(this)
        removeCallbacks(dim)
        queued = false
        lastFrame = 0L
        super.onDetachedFromWindow()
    }

    private fun schedule() {
        if (queued || !isAttachedToWindow) return
        queued = true
        clock.postFrameCallback(this)
    }

    override fun doFrame(frameTimeNanos: Long) {
        queued = false
        if (!isAttachedToWindow) return
        val interval = frameTimeNanos - lastFrame
        if (interval < if (batterySaver) 30_000_000L else 15_000_000L) {
            schedule()
            return
        }
        val dt = if (lastFrame == 0L || interval > 100_000_000L) .016f else interval * 1e-9f
        lastFrame = frameTimeNanos
        frameMs = (dt * 1000).roundToInt()
        if (demoStart != 0L) target = demoCue((SystemClock.elapsedRealtime() - demoStart) / 1000f)
        val moving = flow.advance(target, dt, options.strength.gain)
        val alpha = when {
            !target.ready -> if (target.confidence > 0f) .18f else 0f
            idle -> .16f
            else -> 1f
        }
        val fading = alphaSpring.move(alpha, dt, if (idle) 5f else 13f)
        invalidate()
        // A constant sensor value still means continuous travel. At rest leave
        // the dots where they stopped and wake on the next reading or fade.
        if (moving || fading || demoStart != 0L) schedule()
    }

    override fun onDraw(canvas: Canvas) {
        if (alphaSpring.position <= 0f) return
        val dp = resources.displayMetrics.density
        val radius = options.size * dp * .5f
        val left = insets.left.toFloat()
        val top = insets.top.toFloat()
        val w = width - insets.right - left
        val h = height - insets.bottom - top
        if (w < radius * 2 * options.groups || h < radius * 2 * options.dots) return
        val fadeWidth = min(options.edgeFade * dp, min(w / options.groups, h / options.dots) * .45f)
        core.color = if (options.tone == Tone.DARK) Color.BLACK else Color.WHITE
        rim.color = Color.BLACK
        val alpha = alphaSpring.position * options.opacity * 2.55f
        val dual = options.tone == Tone.DUAL
        val inner = if (dual) radius - .9f * dp else radius
        val restore = canvas.save()
        canvas.clipRect(left, top, left + w, top + h)
        for (group in 0 until options.groups) {
            val x = flow.column(group, options.groups) * w
            val side = min(x, w - x)
            for (dot in 0 until options.dots) {
                val y = flow.row(group, options.groups, dot, options.dots) * h
                val edge = min(side, min(y, h - y))
                core.alpha = (alpha * min(1f, edge / fadeWidth)).roundToInt().coerceIn(0, 255)
                if (dual) {
                    rim.alpha = core.alpha
                    canvas.drawCircle(left + x, top + y, radius, rim)
                }
                canvas.drawCircle(left + x, top + y, inner, core)
            }
        }
        canvas.restoreToCount(restore)
    }
}

internal class CueWindow(context: Context) : AutoCloseable {
    private val display = context.getSystemService(android.hardware.display.DisplayManager::class.java)
        .getDisplay(Display.DEFAULT_DISPLAY)
    private val windowContext = context.createWindowContext(display, LayoutParams.TYPE_APPLICATION_OVERLAY, null)
    private val manager = windowContext.getSystemService(WindowManager::class.java)
    val view = CueView(windowContext)
    private var added = false
    private val input = windowContext.getSystemService(InputManager::class.java)
    private var appliedAlpha = 0f

    fun safeForTouch() = added && view.parent != null &&
        appliedAlpha <= (safeWindowAlpha(input.maximumObscuringOpacityForTouch) ?: 0f)

    fun attach() {
        if (added) return
        appliedAlpha = checkNotNull(safeWindowAlpha(input.maximumObscuringOpacityForTouch))
        val params = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT,
            LayoutParams.TYPE_APPLICATION_OVERLAY,
            LayoutParams.FLAG_NOT_FOCUSABLE or LayoutParams.FLAG_NOT_TOUCHABLE or
                LayoutParams.FLAG_NOT_TOUCH_MODAL or LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT).apply {
            alpha = appliedAlpha
            setFitInsetsTypes(0)
            title = "Dots passenger cues"
        }
        manager.addView(view, params)
        added = true
    }

    override fun close() {
        if (added) {
            added = false
            manager.removeViewImmediate(view)
        }
    }
}
