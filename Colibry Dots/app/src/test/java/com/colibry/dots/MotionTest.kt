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
        // Sensor vectors for movement toward the display's right and top.
        val right = listOf(Vec(1f, 0f, 0f), Vec(0f, -1f, 0f), Vec(-1f, 0f, 0f), Vec(0f, 1f, 0f))
        val top = listOf(Vec(0f, 1f, 0f), Vec(1f, 0f, 0f), Vec(0f, -1f, 0f), Vec(-1f, 0f, 0f))
        for (r in 0..3) {
            val g = top[r] * 9.81f
            fun advance(a: Vec): Cue {
                repeat(40) { sample(a, g, r) }
                return sample(a, g, r)
            }
            assertFalse(sample(Vec.ZERO, g, r).ready)
            assertTrue(advance(Vec.ZERO).ready)
            assertTrue(advance(right[r] * 2f).x > .7f)
            assertTrue(advance(right[r] * -2f).x < -.7f)
            assertEquals(0f, advance(Vec.ZERO).x, 0f)
            assertTrue(advance(top[r] * 2f).y < -.7f)
            assertTrue(advance(top[r] * -2f).y > .7f)
            assertEquals(0f, advance(Vec.ZERO).y, 0f)
            assertEquals(Cue(0f, 0f, 1f, ""), advance(Vec(0f, 0f, 2f)))
        }
    }

    @Test fun startsDuringMotionWithoutQuietOrUprightGate() {
        val left = Vec(-2f, 0f, 0f)
        assertFalse(estimator.sample(20_000_000L, 0, null, left).ready)
        val moving = estimator.sample(40_000_000L, 0, null, left)
        assertTrue(moving.ready && moving.x < 0f && moving.y == 0f)
        val flat = Vec(0f, 0f, 9.81f)
        assertTrue(estimator.sample(60_000_000L, 0, flat, left).x < 0f)
        assertFalse(estimator.sample(80_000_000L, 1, flat, left).ready)
        val rotated = estimator.sample(100_000_000L, 1, flat, left)
        assertTrue(rotated.x == 0f && rotated.y > 0f)
    }

    @Test fun movingThenStoppingDoesNotReplayTheMovementBackwards() {
        repeat(10) { sample() }
        repeat(8) {
            val cue = sample(Vec(-2f, .2f, .3f))
            assertTrue(cue.x <= 0f)
            assertEquals(0f, cue.y, 0f)
        }
        repeat(8) {
            val cue = sample(Vec(2f, -.2f, -.3f))
            assertTrue(cue.x <= 0f)
            assertEquals(0f, cue.y, 0f)
        }
        repeat(20) { assertEquals(0f, sample().x, 0f) }
    }

    @Test fun changingAxesTurnsASquareCorner() {
        repeat(10) { sample() }
        repeat(8) { sample(Vec(2f, 0f, 0f)) }
        assertTrue(sample(Vec(2f, 0f, 0f)).x > 0f)
        repeat(8) {
            val cue = sample(Vec(.1f, 2f, 0f))
            assertTrue(cue.x == 0f || cue.y == 0f)
        }
        assertTrue(sample(Vec(0f, 2f, 0f)).y < 0f)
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
        assertFalse(sample(speed = 3f).ready)
        assertFalse(sample(g = Vec.ZERO).ready)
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
        val acceleration = Vec(-1.6f, 1.8f, 0f)
        repeat(60) {
            time += if (it % 2 == 0) 10_000_000L else 40_000_000L
            val result = estimator.sample(time, 0, up, acceleration)
            assertTrue(result.ready)
            assertTrue(result.x in -1f..0f && result.y in -1f..0f)
        }
        assertTrue(sample(acceleration).x < -.6f)
        assertFalse(estimator.reset("Sensor lost").ready)
        assertFalse(sample().ready)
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

    @Test fun staggerSurvivesEveryWrapAndTravelIsStraight() {
        for (groups in 5..6) for (dots in 3..6) {
            val field = DotFlow()
            val initialX = List(groups) { field.column(it, groups) }
            val initialY = List(groups) { group -> List(dots) { field.row(group, groups, it, dots) } }
            for (group in 0 until groups) {
                val next = (group + 1) % groups
                assertTrue(initialY[group].none { y -> initialY[next].any { abs(y - it) < .001f } })
            }
            for (sign in listOf(1f, -1f)) {
                val crossings = mutableListOf<Int>()
                repeat(100) { frame ->
                    val before = List(groups) { field.column(it, groups) }
                    assertTrue(field.advance(Cue(sign, 0f, 1f), .0125f, 1f))
                    for (group in 0 until groups) {
                        val x = field.column(group, groups)
                        val expected = initialX[group] + sign * .01f * (frame + 1)
                        assertEquals(0f, Math.IEEEremainder((x - expected).toDouble(), 1.0).toFloat(), .0001f)
                        if (abs(x - before[group]) > .5f) crossings.add(group)
                        for (dot in 0 until dots)
                            assertEquals(initialY[group][dot], field.row(group, groups, dot, dots), 0f)
                    }
                }
                val order = (0 until groups).toList()
                assertEquals(if (sign > 0) order.reversed() else order, crossings)
                field.reset()
            }
        }
    }

    @Test fun verticalFlowIsFrameRateIndependentAndStopsInPlace() {
        val field = DotFlow()
        val slow = DotFlow()
        val up = Cue(0f, -1f, 1f)
        val x = field.column(0, 6)
        val y = field.row(0, 6, 0, 4)
        repeat(60) { field.advance(up, 1f / 60f, 1f) }
        repeat(30) { slow.advance(up, 1f / 30f, 1f) }
        val end = field.row(0, 6, 0, 4)
        assertEquals(y + .2f, end, .0001f)
        assertEquals(end, slow.row(0, 6, 0, 4), .0001f)
        assertEquals(x, field.column(0, 6), 0f)
        assertFalse(field.advance(Cue(confidence = 1f), .02f, 1f))
        assertFalse(field.advance(Cue(1f, 1f, 0f), .02f, 1f))
        assertEquals(end, field.row(0, 6, 0, 4), 0f)
        repeat(60) { field.advance(Cue(0f, 1f, 1f), 1f / 60f, 1f) }
        assertEquals(y, field.row(0, 6, 0, 4), .0001f)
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
