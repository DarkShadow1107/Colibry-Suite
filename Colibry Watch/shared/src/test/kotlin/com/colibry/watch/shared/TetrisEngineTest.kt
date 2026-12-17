package com.colibry.watch.shared

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TetrisEngineTest {
    @Test
    fun playsContinuouslyWithoutLeavingTheBoard() {
        val engine = TetrisEngine(seed = 1989L)
        repeat(30 * 60 * 10) { // 30 simulated minutes at 100 ms steps
            engine.update(100)
            for (y in 0 until engine.rows) {
                for (x in 0 until engine.columns) {
                    val cell = engine.cellAt(x, y)
                    assertTrue("cell value $cell at $x,$y", cell in 0..7)
                }
            }
            for (cell in engine.activeCells()) {
                assertTrue(cell.x in 0 until engine.columns)
                assertTrue(cell.y in 0 until engine.rows)
            }
        }
        assertTrue("the self-player should clear lines", engine.lines > 0)
        assertTrue(engine.score > 0)
    }

    @Test
    fun ignoresNonPositiveTime() {
        val engine = TetrisEngine(seed = 3L)
        val before = engine.activeCells()
        engine.update(0)
        engine.update(-500)
        assertEquals(before, engine.activeCells())
    }

    @Test
    fun resetRestoresACleanGame() {
        val engine = TetrisEngine(seed = 7L)
        repeat(600) { engine.update(100) }
        engine.reset()
        assertEquals(0, engine.score)
        assertEquals(0, engine.lines)
        assertEquals(1, engine.level)
        assertTrue(!engine.gameOver)
        assertTrue(engine.activeCells().isNotEmpty())
    }
}
