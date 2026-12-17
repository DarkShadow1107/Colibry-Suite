package com.colibry.watch.shared

import kotlin.math.abs
import kotlin.random.Random

/**
 * A small, self-playing Tetris engine used by the two game faces.
 *
 * It is deliberately free of Android types so it can run in JVM unit tests. The
 * engine steers each piece toward the placement with the best heuristic score,
 * which keeps the face moving continuously without input from the wearer.
 */
class TetrisEngine(
    val columns: Int = 10,
    val rows: Int = 18,
    seed: Long = System.nanoTime(),
) {
    data class Cell(val x: Int, val y: Int, val type: Int)

    private class Active(var type: Int, var rotation: Int, var x: Int, var y: Int)

    private var random = Random(seed)
    private var board: Array<IntArray> = Array(rows) { IntArray(columns) }
    private var active: Active? = null
    private var targetRotation = 0
    private var targetX = columns / 2
    private var dropElapsed = 0L
    private var steerElapsed = 0L
    private var clock = 0L
    private var overAt = -1L

    var score = 0
        private set
    var level = 1
        private set
    var lines = 0
        private set
    var gameOver = false
        private set
    var lastClearRows: List<Int> = emptyList()
        private set
    var lastClearAt = -1L
        private set

    init {
        spawn()
    }

    fun cellAt(x: Int, y: Int): Int =
        if (x in 0 until columns && y in 0 until rows) board[y][x] else 0

    /** Cells of the falling piece, or an empty list between pieces. */
    fun activeCells(): List<Cell> {
        val piece = active ?: return emptyList()
        return shape(piece.type, piece.rotation).map { (dx, dy) ->
            Cell(piece.x + dx, piece.y + dy, piece.type)
        }
    }

    fun ghostCells(): List<Cell> {
        val piece = active ?: return emptyList()
        var y = piece.y
        while (canPlace(piece.type, piece.rotation, piece.x, y + 1)) y++
        return shape(piece.type, piece.rotation).map { (dx, dy) ->
            Cell(piece.x + dx, y + dy, piece.type)
        }
    }

    /** True for a short window after a line clear, for the flash animation. */
    fun clearingRecently(): Boolean = lastClearAt >= 0 && clock - lastClearAt <= 220

    /** Advance the game by [elapsedMs] of wall-clock time. */
    fun update(elapsedMs: Long) {
        if (elapsedMs <= 0) return
        clock += elapsedMs
        if (gameOver) {
            if (overAt < 0) overAt = clock
            if (clock - overAt >= 1500) reset()
            return
        }
        dropElapsed += elapsedMs
        steerElapsed += elapsedMs
        if (steerElapsed >= 90) {
            steerElapsed = 0
            steer()
        }
        val gravity = gravityMs()
        while (dropElapsed >= gravity) {
            dropElapsed -= gravity
            if (gameOver) break
            stepDown()
        }
    }

    fun reset() {
        board = Array(rows) { IntArray(columns) }
        score = 0
        level = 1
        lines = 0
        gameOver = false
        overAt = -1
        dropElapsed = 0
        steerElapsed = 0
        lastClearRows = emptyList()
        lastClearAt = -1
        spawn()
    }

    private fun gravityMs(): Long = (760L - level * 42L).coerceAtLeast(150L)

    private fun stepDown() {
        val piece = active ?: return
        if (canPlace(piece.type, piece.rotation, piece.x, piece.y + 1)) {
            piece.y++
        } else {
            lock()
        }
    }

    private fun steer() {
        val piece = active ?: return
        if (piece.rotation != targetRotation) {
            val direction = if ((targetRotation - piece.rotation + 4) % 4 <= 2) 1 else -1
            val rotation = (piece.rotation + direction + 4) % 4
            for (offset in intArrayOf(0, -1, 1, -2, 2)) {
                if (canPlace(piece.type, rotation, piece.x + offset, piece.y)) {
                    piece.rotation = rotation
                    piece.x += offset
                    return
                }
            }
            return
        }
        if (piece.x < targetX && canPlace(piece.type, piece.rotation, piece.x + 1, piece.y)) {
            piece.x++
        } else if (piece.x > targetX && canPlace(piece.type, piece.rotation, piece.x - 1, piece.y)) {
            piece.x--
        }
    }

    private fun lock() {
        val piece = active ?: return
        for ((dx, dy) in shape(piece.type, piece.rotation)) {
            val x = piece.x + dx
            val y = piece.y + dy
            if (y in 0 until rows && x in 0 until columns) board[y][x] = piece.type + 1
        }
        val full = (0 until rows).filter { row -> board[row].all { it != 0 } }
        if (full.isNotEmpty()) {
            val kept = board.filterIndexed { index, _ -> index !in full }
            board = Array(full.size) { IntArray(columns) } + kept
            lines += full.size
            score += when (full.size) {
                1 -> 100
                2 -> 300
                3 -> 500
                else -> 800
            } * level
            level = 1 + lines / 10
            lastClearRows = full
            lastClearAt = clock
        }
        spawn()
    }

    private fun spawn() {
        val type = random.nextInt(SHAPES.size)
        val x = (columns - 4).coerceAtLeast(0) / 2 + 1
        if (!canPlace(type, 0, x, 0)) {
            active = null
            gameOver = true
            overAt = clock
            return
        }
        active = Active(type, 0, x, 0)
        chooseTarget()
    }

    private fun chooseTarget() {
        val piece = active ?: return
        var best = Double.NEGATIVE_INFINITY
        targetRotation = 0
        targetX = piece.x
        for (rotation in SHAPES[piece.type].indices) {
            val cells = shape(piece.type, rotation)
            val minX = cells.minOf { it.first }
            val maxX = cells.maxOf { it.first }
            for (x in -minX..(columns - 1 - maxX)) {
                if (!canPlace(piece.type, rotation, x, piece.y)) continue
                var landing = piece.y
                while (canPlace(piece.type, rotation, x, landing + 1)) landing++
                val copy = Array(rows) { board[it].copyOf() }
                for ((dx, dy) in cells) {
                    val cx = x + dx
                    val cy = landing + dy
                    if (cy in 0 until rows) copy[cy][cx] = piece.type + 1
                }
                val cleared = copy.count { row -> row.all { it != 0 } }
                val heights = IntArray(columns)
                var holes = 0
                for (column in 0 until columns) {
                    var seen = false
                    for (row in 0 until rows) {
                        if (copy[row][column] != 0) {
                            if (!seen) {
                                seen = true
                                heights[column] = rows - row
                            }
                        } else if (seen) {
                            holes++
                        }
                    }
                }
                val bumpiness = (0 until columns - 1).sumOf { abs(heights[it] - heights[it + 1]) }
                val height = heights.sum()
                val value = cleared * 120.0 - height * 0.6 - holes * 8.0 - bumpiness * 1.5
                if (value > best) {
                    best = value
                    targetRotation = rotation
                    targetX = x
                }
            }
        }
    }

    private fun canPlace(type: Int, rotation: Int, x: Int, y: Int): Boolean {
        for ((dx, dy) in shape(type, rotation)) {
            val cx = x + dx
            val cy = y + dy
            if (cx !in 0 until columns || cy >= rows) return false
            if (cy >= 0 && board[cy][cx] != 0) return false
        }
        return true
    }

    private fun shape(type: Int, rotation: Int): List<Pair<Int, Int>> =
        SHAPES[type][rotation % SHAPES[type].size]

    companion object {
        // Seven tetrominoes with their rotation states as (x, y) offsets.
        private val SHAPES: List<List<List<Pair<Int, Int>>>> = listOf(
            // I
            listOf(
                listOf(0 to 1, 1 to 1, 2 to 1, 3 to 1),
                listOf(2 to 0, 2 to 1, 2 to 2, 2 to 3),
            ),
            // O
            listOf(listOf(0 to 0, 1 to 0, 0 to 1, 1 to 1)),
            // T
            listOf(
                listOf(0 to 0, 1 to 0, 2 to 0, 1 to 1),
                listOf(1 to 0, 1 to 1, 1 to 2, 0 to 1),
                listOf(0 to 1, 1 to 1, 2 to 1, 1 to 0),
                listOf(0 to 0, 0 to 1, 0 to 2, 1 to 1),
            ),
            // S
            listOf(
                listOf(1 to 0, 2 to 0, 0 to 1, 1 to 1),
                listOf(1 to 0, 1 to 1, 2 to 1, 2 to 2),
            ),
            // Z
            listOf(
                listOf(0 to 0, 1 to 0, 1 to 1, 2 to 1),
                listOf(2 to 0, 1 to 1, 2 to 1, 1 to 2),
            ),
            // L
            listOf(
                listOf(0 to 0, 0 to 1, 1 to 1, 2 to 1),
                listOf(1 to 0, 2 to 0, 1 to 1, 1 to 2),
                listOf(0 to 0, 1 to 0, 2 to 0, 2 to 1),
                listOf(1 to 0, 1 to 1, 0 to 2, 1 to 2),
            ),
            // J
            listOf(
                listOf(2 to 0, 0 to 1, 1 to 1, 2 to 1),
                listOf(1 to 0, 1 to 1, 1 to 2, 2 to 2),
                listOf(0 to 0, 1 to 0, 2 to 0, 0 to 1),
                listOf(0 to 0, 1 to 0, 1 to 1, 1 to 2),
            ),
        )
    }
}
