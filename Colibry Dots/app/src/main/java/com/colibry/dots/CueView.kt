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
    private val xSpring = Spring()
    private val ySpring = Spring()
    private val alphaSpring = Spring()
    private var insets = Insets.NONE
    private val positions = FloatArray(6)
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
            layoutDots()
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
            layoutDots()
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

    private fun still() = target.ready && abs(target.x) + abs(target.y) < .012f
    private fun updateIdle() {
        removeCallbacks(dim)
        idle = false
        if (options.fade && still() && demoStart == 0L && isAttachedToWindow) postDelayed(dim, 2400)
    }

    fun simulate(enabled: Boolean) {
        if (enabled == (demoStart != 0L)) return
        demoStart = if (enabled) SystemClock.elapsedRealtime() else 0L
        show(Cue(confidence = 1f, hint = ""))
        updateIdle()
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
        if (interval < if (batterySaver) 60_000_000L else 30_000_000L) {
            schedule()
            return
        }
        val dt = if (lastFrame == 0L || interval > 180_000_000L) .033f else interval * 1e-9f
        lastFrame = frameTimeNanos
        frameMs = (dt * 1000).roundToInt()
        if (demoStart != 0L) target = demoCue((SystemClock.elapsedRealtime() - demoStart) / 1000f)
        val rate = if (options.strength == Strength.GENTLE) 12f else 23f
        val movingX = xSpring.move(target.x * options.strength.gain, dt, rate)
        val movingY = ySpring.move(target.y * options.strength.gain, dt, rate)
        val alpha = when {
            !target.ready -> if (target.confidence > 0f) .18f else 0f
            idle -> .16f
            else -> 1f
        }
        val fading = alphaSpring.move(alpha, dt, if (idle) 5f else 13f)
        invalidate()
        if (movingX || movingY || fading || demoStart != 0L) schedule()
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) = layoutDots()
    private fun layoutDots() {
        val h = height - insets.top - insets.bottom
        for (i in 0 until options.pairs) {
            val fraction = if (options.pairs == 4) DEFAULT_Y[i] else .16f + .68f * i / (options.pairs - 1)
            positions[i] = insets.top + h * fraction
        }
    }

    override fun onDraw(canvas: Canvas) {
        if (alphaSpring.position <= 0f) return
        val dp = resources.displayMetrics.density
        val radius = options.size * dp * .5f
        val left = insets.left + radius + dp
        val right = width - insets.right - radius - dp
        val band = width * .125f - radius
        val top = insets.top + radius
        val bottom = height - insets.bottom - radius
        if (band <= left || width - band >= right || bottom - top < radius * options.pairs * 4f) return
        val dy = ySpring.position * dp * 16f
        val margin = options.margin * dp
        val leftBase = margin.coerceIn(left, band)
        val rightBase = (width - margin).coerceIn(width - band, right)
        core.color = if (options.tone == Tone.DARK) Color.BLACK else Color.WHITE
        rim.color = Color.BLACK
        core.alpha = (alphaSpring.position * options.opacity * 2.55f).roundToInt().coerceIn(0, 255)
        rim.alpha = core.alpha
        val dual = options.tone == Tone.DUAL
        val inner = if (dual) radius - .9f * dp else radius
        for (i in 0 until options.pairs) {
            val bend = pathOffset(i, options.pairs, xSpring.position) * dp
            val x1 = (leftBase + bend).coerceIn(left, band)
            val x2 = (rightBase + bend).coerceIn(width - band, right)
            val y = (positions[i] + dy).coerceIn(top, bottom)
            if (dual) {
                canvas.drawCircle(x1, y, radius, rim)
                canvas.drawCircle(x2, y, radius, rim)
            }
            canvas.drawCircle(x1, y, inner, core)
            canvas.drawCircle(x2, y, inner, core)
        }
    }

    companion object { private val DEFAULT_Y = floatArrayOf(.16f, .38f, .62f, .84f) }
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
