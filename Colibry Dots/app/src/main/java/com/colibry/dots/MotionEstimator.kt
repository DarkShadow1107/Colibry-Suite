package com.colibry.dots

import kotlin.math.*

internal data class Vec(val x: Float, val y: Float, val z: Float) {
    operator fun plus(v: Vec) = Vec(x + v.x, y + v.y, z + v.z)
    operator fun minus(v: Vec) = Vec(x - v.x, y - v.y, z - v.z)
    operator fun times(gain: Float) = Vec(x * gain, y * gain, z * gain)
    fun dot(v: Vec) = x * v.x + y * v.y + z * v.z
    fun cross(v: Vec) = Vec(y * v.z - z * v.y, z * v.x - x * v.z, x * v.y - y * v.x)
    val length get() = sqrt(dot(this))
    companion object { val ZERO = Vec(0f, 0f, 0f) }
}

internal data class Cue(
    val x: Float = 0f, val y: Float = 0f, val confidence: Float = 0f,
    val hint: String = "Hold your phone steady in your reading position"
) {
    val ready get() = confidence >= 1f
}

/**
 * All vectors are in Android sensor coordinates. Gravity points up at rest.
 * The passenger looks over the phone in the direction of travel. Projecting
 * onto the horizontal plane removes vertical bumps and tolerates a tilted grip.
 */
internal class MotionEstimator {
    private var last = 0L
    private var rotation = -1
    private var since = 0L
    private var samples = 0
    private var neutral = Vec.ZERO
    private var bias = Vec.ZERO
    private var filtered = Vec.ZERO
    private var previous = Vec.ZERO
    private var before = Vec.ZERO
    private var output = Cue()

    fun reset(hint: String = "Hold your phone steady for two seconds"): Cue {
        since = 0L
        samples = 0
        neutral = Vec.ZERO
        filtered = Vec.ZERO
        bias = Vec.ZERO
        previous = Vec.ZERO
        before = Vec.ZERO
        output = Cue(hint = hint)
        return output
    }

    fun sample(ns: Long, rotation: Int, gravity: Vec, linear: Vec, angularSpeed: Float = 0f): Cue {
        if (ns <= last) return output
        val dt = (ns - last) * 1e-9f
        if (this.rotation != rotation || dt > .25f) reset()
        this.rotation = rotation
        last = ns
        val g = gravity.length
        if (g !in 7.5f..12f || !linear.length.isFinite() || !angularSpeed.isFinite()) return reset()
        val up = gravity * (1f / g)
        val across = when (rotation) {
            0 -> Vec(1f, 0f, 0f)
            1 -> Vec(0f, 1f, 0f)
            2 -> Vec(-1f, 0f, 0f)
            3 -> Vec(0f, -1f, 0f)
            else -> return reset()
        }
        val horizontal = across - up * up.dot(across)
        if (horizontal.length < .65f || abs(up.z) > .94f) return reset("Hold the phone more upright")
        val right = horizontal * (1f / horizontal.length)
        val forward = up.cross(right)
        if (forward.z > -.25f) return reset("Turn your phone upright")
        if (angularSpeed > 1.15f || linear.length > 8f ||
            (samples > 0 && neutral.dot(up) < .91f)) return reset("Grip changed · hold steady to recenter")

        if (!output.ready) {
            if (linear.length > .55f || angularSpeed > .26f ||
                (samples > 0 && neutral.dot(up) < .995f)) return reset("Wait for a steady moment")
            if (samples == 0) { since = ns; neutral = up }
            samples++
            bias += (linear - bias) * (1f / samples)
            val progress = min((ns - since) / 2_000_000_000f, samples / 16f).coerceIn(0f, 1f)
            output = Cue(confidence = progress, hint = if (progress < 1f) "Hold steady for two seconds" else "")
            return output
        }

        // A three-sample median rejects isolated spikes. Never adapt bias
        // while active: a long corner is meaningful acceleration.
        val a = linear - bias
        fun median(x: Float, y: Float, z: Float) = max(min(x, y), min(max(x, y), z)).coerceIn(-4f, 4f)
        val clean = Vec(median(a.x, previous.x, before.x), median(a.y, previous.y, before.y),
            median(a.z, previous.z, before.z))
        before = previous
        previous = a
        filtered += (clean - filtered) * (1f - exp(-12.57f * dt))
        // Keep zero stable: data class equality distinguishes -0f from +0f.
        fun map(value: Float) = if (abs(value) <= .10f) 0f else
            sign(value) * tanh((abs(value) - .10f) / 1.5f)
        // The path points into the turn. Screen Y grows down, so braking moves up.
        output = Cue(map(filtered.dot(right)), map(filtered.dot(forward)), 1f, "")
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

/** Horizontal offset in dp along a quadratic road, from horizon to near edge. */
internal fun pathOffset(row: Int, pairs: Int, turn: Float): Float {
    val ahead = 1f - row.toFloat() / (pairs - 1)
    return turn.coerceIn(-1.45f, 1.45f) * (1f + 12f * ahead * ahead)
}

internal fun demoCue(elapsedSeconds: Float): Cue {
    val t = elapsedSeconds % 16f
    fun pulse(start: Float, duration: Float): Float {
        if (t !in start..start + duration) return 0f
        return sin((t - start) / duration * PI).toFloat().let { it * it }
    }
    return Cue(.87f * (pulse(4f, 4f) - pulse(0f, 4f)), .86f * (pulse(8f, 3f) - pulse(11f, 3f)), 1f, "")
}
