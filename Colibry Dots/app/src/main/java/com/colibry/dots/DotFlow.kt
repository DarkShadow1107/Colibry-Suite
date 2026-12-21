package com.colibry.dots

import kotlin.math.floor

/** One translation for the entire field. Coordinates repeat every screen. */
internal class DotFlow {
    private var x = 0f
    private var y = 0f

    fun reset() {
        x = 0f
        y = 0f
    }

    fun advance(cue: Cue, seconds: Float, gain: Float): Boolean {
        if (!cue.ready || (cue.x == 0f && cue.y == 0f)) return false
        val distance = seconds.coerceIn(0f, .064f) * .8f * gain
        x = wrap(x + cue.x * distance)
        y = wrap(y + cue.y * distance)
        return true
    }

    fun column(group: Int, groups: Int) = wrap((group + .5f) / groups + x)

    fun row(group: Int, groups: Int, dot: Int, dots: Int): Float {
        // With five groups the last column meets the first at the wrap.
        // A quarter step keeps those two columns staggered as well.
        val stagger = when {
            groups % 2 == 1 && group == groups - 1 -> .5f
            group % 2 == 0 -> .25f
            else -> .75f
        }
        return wrap((dot + stagger) / dots + y)
    }

    private fun wrap(value: Float) = value - floor(value)
}
