package com.colibry.dots

import kotlin.math.*

internal data class Vec(val x: Float, val y: Float, val z: Float) {
    operator fun plus(v: Vec) = Vec(x + v.x, y + v.y, z + v.z)
    operator fun minus(v: Vec) = Vec(x - v.x, y - v.y, z - v.z)
    operator fun times(gain: Float) = Vec(x * gain, y * gain, z * gain)
    fun dot(v: Vec) = x * v.x + y * v.y + z * v.z
    val length get() = sqrt(dot(this))
    companion object { val ZERO = Vec(0f, 0f, 0f) }
}

internal data class Cue(
    val x: Float = 0f, val y: Float = 0f, val confidence: Float = 0f,
    val hint: String = "Connecting to motion sensors"
) {
    val ready get() = confidence >= 1f
}

/** Android sensor axes are fixed to natural orientation. Canvas Y increases downward. */
internal fun screenMotion(linear: Vec, rotation: Int): Vec = when (rotation) {
    0 -> Vec(linear.x, -linear.y, 0f)
    1 -> Vec(-linear.y, -linear.x, 0f)
    2 -> Vec(-linear.x, linear.y, 0f)
    3 -> Vec(linear.y, linear.x, 0f)
    else -> error("Invalid display rotation")
}

/**
 * A hand movement usually ends with an opposite acceleration. Accumulate its
 * short impulse so slowing to a stop doesn't immediately send the dots back.
 * Forget the estimate quickly at rest; a phone cannot measure constant speed.
 */
private class MotionAxis {
    private var impulse = 0f
    private var quiet = 0f

    fun reset() {
        impulse = 0f
        quiet = 0f
    }

    fun update(acceleration: Float, dt: Float): Float {
        if (abs(acceleration) <= .10f) {
            quiet += dt
            if (quiet > .08f) impulse *= exp(-16f * dt)
        } else {
            quiet = 0f
            val delta = (acceleration - sign(acceleration) * .10f) * min(dt, .064f)
            // Limit how much history can delay a real direction change.
            // Equal start and stop impulses cancel before saturation.
            impulse = (impulse + delta).coerceIn(-.42f, .42f)
        }
        if (abs(impulse) < .003f && quiet > .08f) impulse = 0f
        return if (abs(impulse) <= .012f) 0f else tanh(impulse / .28f)
    }
}

/** Cue x/y are signed flow rates, never absolute dot positions. */
internal class MotionEstimator {
    private var last = 0L
    private var rotation = -1
    private var samples = 0
    private var bias = Vec.ZERO
    private var measuringBias = true
    private val horizontal = MotionAxis()
    private val vertical = MotionAxis()
    private var previous = Vec.ZERO
    private var before = Vec.ZERO
    private var output = Cue()

    fun reset(hint: String = "Connecting to motion sensors"): Cue {
        samples = 0
        horizontal.reset()
        vertical.reset()
        bias = Vec.ZERO
        measuringBias = true
        previous = Vec.ZERO
        before = Vec.ZERO
        output = Cue(hint = hint)
        return output
    }

    fun sample(ns: Long, rotation: Int, gravity: Vec?, linear: Vec, angularSpeed: Float = 0f): Cue {
        if (ns <= last) return output
        val dt = (ns - last) * 1e-9f
        if (this.rotation != rotation || dt > .25f) reset()
        this.rotation = rotation
        last = ns
        if (rotation !in 0..3 || (gravity != null && gravity.length !in 7.5f..12f) ||
            !linear.length.isFinite() || !angularSpeed.isFinite()) return reset()
        if (angularSpeed > 2.5f || linear.length > 16f) return reset("Waiting for the phone to settle")

        // Estimate a small startup offset only when the first samples are quiet.
        // Already moving? Start with zero bias instead of waiting for a stop.
        val screen = screenMotion(linear, rotation)
        if (measuringBias) {
            if (samples >= 8 || screen.length > .22f || angularSpeed > .26f) measuringBias = false
            else bias += (screen - bias) * (1f / (samples + 1))
        }
        if (samples < 8) samples++
        // A small motion during startup can look like sensor bias. A genuine
        // zero on either axis must still stop that axis, even in this case.
        fun corrected(raw: Float, offset: Float) = if (abs(raw) <= .10f) 0f else raw - offset
        val a = Vec(corrected(screen.x, bias.x), corrected(screen.y, bias.y), 0f)
        fun median(x: Float, y: Float, z: Float) = max(min(x, y), min(max(x, y), z)).coerceIn(-4f, 4f)
        val x = median(a.x, previous.x, before.x)
        val y = median(a.y, previous.y, before.y)
        before = previous
        previous = a
        if (samples == 1) {
            output = Cue(confidence = .5f)
        } else {
            // Drop the previous axis when the phone changes direction by 90°.
            // Letting it coast during the new movement would round the corner.
            val across = abs(x) > .10f && abs(y) < abs(x) * .2f
            val along = abs(y) > .10f && abs(x) < abs(y) * .2f
            if (across) vertical.reset()
            if (along) horizontal.reset()
            val dx = horizontal.update(if (along) 0f else x, dt)
            val dy = vertical.update(if (across) 0f else y, dt)
            output = Cue(dx, dy, 1f, "")
        }
        return output
    }
}

/** Exact critically damped step for a fixed target over a bounded frame interval. */
internal class Spring {
    var position = 0f
        private set
    private var velocity = 0f
    fun move(target: Float, seconds: Float, rate: Float): Boolean {
        val t = seconds.coerceIn(0f, .064f)
        val diff = position - target
        val slope = velocity + rate * diff
        val decay = exp(-rate * t)
        position = target + (diff + slope * t) * decay
        velocity = (velocity - rate * slope * t) * decay
        if (abs(position - target) < .003f && abs(velocity) < .06f) {
            position = target
            velocity = 0f
            return false
        }
        return true
    }
}

internal fun safeWindowAlpha(maximum: Float): Float? =
    (maximum - .05f).takeIf { it.isFinite() && it > .05f }?.coerceAtMost(.75f)

internal fun demoCue(elapsedSeconds: Float): Cue {
    val t = elapsedSeconds % 16f
    fun pulse(start: Float, duration: Float): Float {
        if (t !in start..start + duration) return 0f
        return sin((t - start) / duration * PI).toFloat().let { it * it }
    }
    return Cue(.87f * (pulse(4f, 4f) - pulse(0f, 4f)), .86f * (pulse(8f, 3f) - pulse(11f, 3f)), 1f, "")
}
