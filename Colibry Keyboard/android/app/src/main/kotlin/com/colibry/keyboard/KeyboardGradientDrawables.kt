package com.colibry.keyboard

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.Drawable
import androidx.core.graphics.ColorUtils
import kotlin.math.cos
import kotlin.math.sin

/**
 * Draws the keyboard backdrop with shaders cached until the view size or theme
 * changes. Key drawables use the same approach, so a press only invalidates a
 * paint and never rebuilds a shader.
 */
class KeyboardGradientBackgroundDrawable(
    private val startColor: Int,
    private val endColor: Int,
    private val highlightOne: Int,
    private val highlightTwo: Int,
    private val angleDegrees: Float,
    private val enabled: Boolean,
) : Drawable() {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var linear: LinearGradient? = null
    private var radialOne: RadialGradient? = null
    private var radialTwo: RadialGradient? = null
    private var cachedBounds = Rect()

    override fun onBoundsChange(bounds: Rect) {
        super.onBoundsChange(bounds)
        if (cachedBounds != bounds) {
            cachedBounds.set(bounds)
            linear = null
            radialOne = null
            radialTwo = null
        }
    }

    override fun draw(canvas: Canvas) {
        val bounds = bounds
        if (bounds.isEmpty) return
        if (!enabled) {
            paint.shader = null
            paint.color = startColor
            canvas.drawRect(bounds, paint)
            return
        }

        paint.shader = linear ?: createLinear(bounds).also { linear = it }
        canvas.drawRect(bounds, paint)

        val width = bounds.width().toFloat()
        val height = bounds.height().toFloat()
        paint.shader = radialOne ?: RadialGradient(
            width * 0.16f,
            height * 0.08f,
            width * 0.74f,
            intArrayOf(ColorUtils.setAlphaComponent(highlightOne, 0x36), Color.TRANSPARENT),
            floatArrayOf(0f, 1f),
            Shader.TileMode.CLAMP,
        ).also { radialOne = it }
        canvas.drawRect(bounds, paint)

        paint.shader = radialTwo ?: RadialGradient(
            width * 0.92f,
            height * 0.84f,
            width * 0.68f,
            intArrayOf(ColorUtils.setAlphaComponent(highlightTwo, 0x28), Color.TRANSPARENT),
            floatArrayOf(0f, 1f),
            Shader.TileMode.CLAMP,
        ).also { radialTwo = it }
        canvas.drawRect(bounds, paint)
        paint.shader = null
    }

    private fun createLinear(bounds: Rect): LinearGradient {
        val radians = Math.toRadians(angleDegrees.toDouble())
        val length = kotlin.math.hypot(bounds.width().toDouble(), bounds.height().toDouble()) / 2.0
        val centerX = bounds.exactCenterX()
        val centerY = bounds.exactCenterY()
        val dx = (cos(radians) * length).toFloat()
        val dy = (sin(radians) * length).toFloat()
        return LinearGradient(
            centerX - dx,
            centerY - dy,
            centerX + dx,
            centerY + dy,
            startColor,
            endColor,
            Shader.TileMode.CLAMP,
        )
    }

    override fun setAlpha(alpha: Int) {
        paint.alpha = alpha
        invalidateSelf()
    }

    override fun setColorFilter(colorFilter: ColorFilter?) {
        paint.colorFilter = colorFilter
        invalidateSelf()
    }

    @Deprecated("Deprecated in Android API")
    override fun getOpacity(): Int = PixelFormat.TRANSLUCENT
}

class KeyboardKeyBackgroundDrawable(
    private val normalStart: Int,
    private val normalEnd: Int,
    private val pressedColor: Int,
    private val borderColor: Int,
    private val accentColor: Int,
    private val radius: Float,
    private val gradientEnabled: Boolean,
    private var active: Boolean = false,
    private val inset: Float = 0f,
) : Drawable() {
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val border = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    private val highlightRect = RectF()
    private var pressed = false
    private var shader: LinearGradient? = null
    private var cachedWidth = -1
    private var cachedHeight = -1

    fun setPressedState(value: Boolean) {
        if (pressed == value) return
        pressed = value
        invalidateSelf()
    }

    fun setActiveState(value: Boolean) {
        if (active == value) return
        active = value
        invalidateSelf()
    }

    override fun onBoundsChange(bounds: Rect) {
        super.onBoundsChange(bounds)
        if (bounds.width() != cachedWidth || bounds.height() != cachedHeight) {
            cachedWidth = bounds.width()
            cachedHeight = bounds.height()
            shader = null
        }
    }

    override fun draw(canvas: Canvas) {
        rect.set(bounds)
        // Keep the visual gutter inside the touch target.
        rect.inset(inset, inset * 2)
        val fillColor = when {
            pressed -> pressedColor
            active -> accentColor
            else -> normalStart
        }
        fill.shader = if (!pressed && !active && gradientEnabled) {
            shader ?: LinearGradient(
                0f,
                0f,
                0f,
                bounds.height().toFloat().coerceAtLeast(1f),
                normalStart,
                normalEnd,
                Shader.TileMode.CLAMP,
            ).also { shader = it }
        } else {
            null
        }
        fill.color = fillColor
        canvas.drawRoundRect(rect, radius, radius, fill)

        if (!pressed && !active) {
            fill.shader = null
            fill.color = ColorUtils.setAlphaComponent(Color.WHITE, if (gradientEnabled) 0x22 else 0x12)
            highlightRect.set(rect.left + 1f, rect.top + 1f, rect.right - 1f, rect.top + 2.5f)
            canvas.drawRoundRect(
                highlightRect,
                radius,
                radius,
                fill,
            )
        }

        border.style = Paint.Style.STROKE
        border.strokeWidth = if (pressed) 2f else 1f
        border.color = if (pressed) accentColor else borderColor
        canvas.drawRoundRect(rect, radius, radius, border)
    }

    override fun setAlpha(alpha: Int) {
        fill.alpha = alpha
        border.alpha = alpha
        invalidateSelf()
    }

    override fun setColorFilter(colorFilter: ColorFilter?) {
        fill.colorFilter = colorFilter
        border.colorFilter = colorFilter
        invalidateSelf()
    }

    @Deprecated("Deprecated in Android API")
    override fun getOpacity(): Int = PixelFormat.TRANSLUCENT
}
