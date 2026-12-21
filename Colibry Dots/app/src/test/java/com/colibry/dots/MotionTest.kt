package com.colibry.dots

import org.junit.Assert.*
import org.junit.Test
import kotlin.math.*

class MotionTest {
    private val estimator = MotionEstimator()
    private var time = 0L
    private val up = Vec(0f, 9.81f, 0f)
    private fun sample(a: Vec = Vec.ZERO, g: Vec = up, rotation: Int = 0, speed: Float = 0f): Cue {
        time += 20_000_000L
        return estimator.sample(time, rotation, g, a, speed)
    }

    @Test fun signsAndBoundsInEveryRotation() {
        val right = listOf(Vec(1f, 0f, 0f), Vec(0f, 1f, 0f), Vec(-1f, 0f, 0f), Vec(0f, -1f, 0f))
        for (r in 0..3) {
            val g = right[(r + 1) % 4] * 9.81f
            fun advance(a: Vec): Cue {
                repeat(40) { sample(a, g, r) }
                return sample(a, g, r)
            }
            assertFalse(sample(Vec.ZERO, g, r).ready)
            repeat(101) { sample(Vec.ZERO, g, r) }
            assertTrue(advance(Vec.ZERO).ready)
            assertTrue(advance(right[r] * 2f).x > .7f)
            assertTrue(advance(right[r] * -2f).x < -.7f)
            assertTrue(advance(Vec(0f, 0f, -2f)).y > .7f)
            assertTrue(advance(Vec(0f, 0f, 2f)).y < -.7f)
            assertEquals(0f, advance(Vec.ZERO).y, 0f)
        }
    }

    @Test fun biasNoiseAndPotholes() {
        val bias = Vec(.18f, .03f, .05f)
        repeat(110) { sample(bias) }
        repeat(300) {
            val result = sample(bias + Vec(sin(it.toFloat()) * .06f, if (it == 50) 6f else 0f, 0f))
            assertTrue(result.ready)
            assertEquals(0f, result.x, 0f)
            assertEquals(0f, result.y, 0f)
        }
        sample(Vec(7f, 0f, 0f))
        assertEquals(0f, sample(bias).x, 0f)
        repeat(500) { sample(Vec(3f, 0f, 0f)) }
        assertTrue(sample(Vec(3f, 0f, 0f)).x in .8f..1f)
    }

    @Test fun resetsAndBadSamples() {
        repeat(110) { sample() }
        val before = sample()
        assertEquals(before, estimator.sample(time - 1, 0, Vec.ZERO, Vec.ZERO))
        time += 300_000_000
        assertFalse(sample().ready)
        repeat(110) { sample() }
        assertFalse(sample(speed = 2f).ready)
        assertFalse(sample(g = Vec.ZERO).ready)
        assertFalse(sample(g = Vec(0f, 0f, 9.81f)).ready)
        assertFalse(sample(Vec(Float.NaN, 0f, 0f)).ready)
        repeat(110) { sample() }
        assertTrue(sample().ready)
        assertFalse(sample(Vec(18f, 0f, 0f)).ready)
    }

    @Test fun quietBiasDriftAndSlowTiltDoNotAnimate() {
        repeat(110) { sample() }
        val rest = sample()
        assertTrue(rest.ready)
        repeat(1500) {
            val angle = .18f * sin(it * .003f)
            val g = Vec(0f, 9.81f * cos(angle), 9.81f * sin(angle))
            val drift = .06f * sin(it * .01f)
            val noise = .025f * sin(it * 2.4f)
            assertEquals(rest, sample(Vec(drift + noise, 0f, noise - drift), g))
        }
    }

    @Test fun unevenTimingMaintainsSignAndRecoversAfterSensorLoss() {
        repeat(110) { sample() }
        val acceleration = Vec(-1.6f, 0f, 1.8f)
        repeat(60) {
            time += if (it % 2 == 0) 10_000_000L else 40_000_000L
            val result = estimator.sample(time, 0, up, acceleration)
            assertTrue(result.ready)
            assertTrue(result.x in -1f..0f && result.y in -1f..0f)
        }
        assertTrue(sample(acceleration).x < -.6f)
        assertFalse(estimator.reset("Sensor lost").ready)
        repeat(100) { assertFalse(sample().ready) }
        assertTrue(sample().ready)
        assertFalse(sample(g = Vec(Float.POSITIVE_INFINITY, 0f, 0f)).ready)
        assertFalse(sample(rotation = -1).ready)
    }

    @Test fun settleAndDemo() {
        val spring = Spring()
        repeat(60) {
            spring.move(1f, .033f, 23f)
            assertTrue(spring.position in 0f..1f)
        }
        assertFalse(spring.move(1f, .033f, 23f))
        repeat(100) { spring.move(0f, .033f, 12f) }
        assertEquals(0f, spring.position, 0f)
        repeat(1600) {
            val cue = demoCue(it * .01f)
            assertTrue(cue.ready && abs(cue.x) <= 1f && abs(cue.y) <= 1f)
        }
        assertEquals(0f, demoCue(15f).x, 0f)
        assertEquals(0f, demoCue(15f).y, 0f)
    }

    @Test fun curvesLeadIntoTheTurnAndStraighten() {
        for (pairs in 3..6) {
            val left = (0 until pairs).map { pathOffset(it, pairs, demoCue(2f).x) }
            val right = (0 until pairs).map { pathOffset(it, pairs, demoCue(6f).x) }
            assertTrue(left.zipWithNext().all { (a, b) -> a < b && b < 0f })
            assertTrue(left[1] - left[0] > left.last() - left[pairs - 2])
            for (row in left.indices) {
                assertEquals(-left[row], right[row], .001f)
                assertEquals(0f, pathOffset(row, pairs, demoCue(15f).x), 0f)
                assertTrue(abs(pathOffset(row, pairs, 5f)) <= 19f)
            }
        }
    }

    @Test fun permissionAndLifetime() {
        assertNull(safeWindowAlpha(Float.NaN))
        assertNull(safeWindowAlpha(.05f))
        assertTrue(safeWindowAlpha(.55f)!! < .55f)
        repeat(100) {
            val ride = RideCycle()
            assertEquals(Decision.RUN, ride.evaluate(true, false, false))
            assertEquals(Decision.LOCK, ride.evaluate(true, true, false))
            assertEquals(Decision.COOL, ride.evaluate(true, false, true))
            assertEquals(Decision.RUN, ride.evaluate(true, false, false))
            ride.manual = true
            assertEquals(Decision.PAUSE, ride.evaluate(true, true, false))
            assertEquals(Decision.PAUSE, ride.evaluate(true, false, false))
            ride.manual = false
            assertEquals(Decision.RUN, ride.evaluate(true, false, false))
            assertEquals(Decision.REVOKED, ride.evaluate(false, false, false))
        }
    }
}
