package com.colibry.watch.shared

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import android.graphics.Typeface
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.random.Random

/** Everything a face needs for one frame. Time is supplied so previews can scrub. */
data class FaceRenderState(
    val time: ZonedDateTime = ZonedDateTime.now(),
    val elapsedMillis: Long = 0L,
    val batteryPercent: Int = -1,
    val use24Hour: Boolean = true,
    val ambient: Boolean = false,
    val reduceMotion: Boolean = false,
)

/**
 * Paints every catalogue face onto a square canvas.
 *
 * The same renderer drives the Wear OS watch face and the animated previews in
 * the phone companion, so a pushed face looks exactly like its preview. Faces
 * are designed for round screens and stay inside a 92% safe radius.
 */
class FaceRenderer(
    initialFace: WatchFaceId = WatchFaceId.TETRIS,
    initialTheme: SuiteTheme = SuiteTheme.MidnightAurora,
) {
    var face: WatchFaceId = initialFace
        private set
    var theme: SuiteTheme = initialTheme
        private set

    private val tetris = TetrisEngine(columns = 8, rows = 10, seed = 1989L)
    private val rain = TetrisEngine(columns = 7, rows = 10, seed = 27L)
    private var lastElapsed = 0L
    private var lastMinute = -1
    private var flipStartedAt = -1L
    private var flipFrom = 0
    private var flipTo = 0
    private var stars: List<Star> = emptyList()
    private var matrix: List<GlyphColumn> = emptyList()

    init {
        resetScene()
    }

    /** Switch face and/or theme. Scene state resets only when the face changes. */
    fun setSelection(face: WatchFaceId, theme: SuiteTheme) {
        val changed = face != this.face
        this.face = face
        this.theme = theme
        if (changed) resetScene()
    }

    fun render(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val delta = if (state.ambient || state.reduceMotion) 0L
        else (state.elapsedMillis - lastElapsed).coerceIn(0L, 120L)
        lastElapsed = state.elapsedMillis
        if (delta > 0) advance(delta)
        if (state.ambient) {
            drawAmbient(canvas, width, height, state)
            return
        }
        when (face) {
            WatchFaceId.TETRIS -> drawTetris(canvas, width, height, state)
            WatchFaceId.FLIP -> drawFlip(canvas, width, height, state)
            WatchFaceId.AURORA -> drawAurora(canvas, width, height, state)
            WatchFaceId.ORBIT -> drawOrbit(canvas, width, height, state)
            WatchFaceId.ANALOG -> drawAnalog(canvas, width, height, state)
            WatchFaceId.DIGITAL -> drawDigital(canvas, width, height, state)
            WatchFaceId.EQUALIZER -> drawEqualizer(canvas, width, height, state)
            WatchFaceId.STARFIELD -> drawStarfield(canvas, width, height, state)
            WatchFaceId.MATRIX -> drawMatrix(canvas, width, height, state)
            WatchFaceId.TETROMINO -> drawTetrominoRain(canvas, width, height, state)
        }
    }

    private fun resetScene() {
        tetris.reset()
        rain.reset()
        val random = Random(face.key.hashCode().toLong())
        stars = List(90) {
            Star(
                angle = random.nextFloat() * 6.283185f,
                distance = random.nextFloat().pow(1.6f),
                speed = 0.0007f + random.nextFloat() * 0.0022f,
                size = 0.6f + random.nextFloat() * 2.1f,
            )
        }
        matrix = List(19) { index ->
            GlyphColumn(
                x = index,
                position = random.nextFloat() * 2f,
                speed = 0.35f + random.nextFloat() * 1.1f,
                length = 5 + random.nextInt(7),
                seed = random.nextInt(),
            )
        }
        lastMinute = -1
        flipStartedAt = -1L
    }

    private fun advance(delta: Long) {
        tetris.update(delta)
        rain.update(delta)
        val step = delta / 16f
        stars.forEach { star ->
            star.distance += star.speed * step
            if (star.distance > 1f) star.distance = 0.02f
        }
        matrix.forEach { column ->
            column.position = (column.position + column.speed * step * 0.05f) % 1.9f
        }
    }

    // ------------------------------------------------------------------ faces

    private fun drawTetris(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        val paper = Colors.mix(theme.secondary, Color.WHITE, 0.70f)
        val ink = Colors.mix(theme.background, Color.BLACK, 0.42f)
        canvas.drawColor(paper)
        val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Colors.alpha(ink, 0.14f) }
        var y = cy - r
        while (y < cy + r) {
            var x = cx - r
            while (x < cx + r) {
                canvas.drawCircle(x, y, r * 0.006f, dot)
                x += r * 0.12f
            }
            y += r * 0.12f
        }

        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = ink
            style = Paint.Style.STROKE
            strokeWidth = r * 0.012f
        }
        canvas.drawCircle(cx, cy, r * 0.93f, line)
        text(canvas, "TETRIS", cx, cy - r * 0.70f, r * 0.13f, ink, Typeface.MONOSPACE,
            bold = true, spacing = 0.22f)
        text(canvas, timeText(state), cx, cy - r * 0.43f, r * 0.34f, ink, Typeface.MONOSPACE, bold = true)
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy - r * 0.25f, r * 0.072f, ink,
            Typeface.MONOSPACE, bold = true, spacing = 0.12f)

        val battery = if (state.batteryPercent >= 0) "${state.batteryPercent}%" else "--"
        text(canvas, "BAT $battery", cx - r * 0.45f, cy - r * 0.12f, r * 0.058f, ink, Typeface.MONOSPACE, bold = true)
        text(canvas, "LVL ${tetris.level}", cx, cy - r * 0.12f, r * 0.058f, ink, Typeface.MONOSPACE, bold = true)
        text(canvas, "LINES ${tetris.lines}", cx + r * 0.45f, cy - r * 0.12f, r * 0.058f, ink,
            Typeface.MONOSPACE, bold = true)

        val cell = r * 0.090f
        val boardW = cell * tetris.columns
        val boardH = cell * tetris.rows
        val left = cx - boardW / 2f
        val top = cy - r * 0.02f
        canvas.drawRect(left - r * 0.035f, top - r * 0.035f, left + boardW + r * 0.035f,
            top + boardH + r * 0.035f, line)
        canvas.drawRect(left - r * 0.015f, top - r * 0.015f, left + boardW + r * 0.015f,
            top + boardH + r * 0.015f, line)

        val block = Paint(Paint.ANTI_ALIAS_FLAG)
        val edge = Paint(Paint.ANTI_ALIAS_FLAG)
        fun drawBlock(x: Int, y: Int, type: Int, alpha: Float) {
            val color = blockColor(type)
            block.color = Colors.alpha(color, alpha)
            edge.color = Colors.alpha(Colors.mix(color, Color.WHITE, 0.35f), alpha)
            val bx = left + x * cell
            val by = top + y * cell
            val inset = cell * 0.09f
            canvas.drawRoundRect(RectF(bx + inset, by + inset, bx + cell - inset, by + cell - inset),
                cell * 0.14f, cell * 0.14f, block)
            canvas.drawRect(bx + inset, by + inset, bx + cell - inset, by + inset + cell * 0.13f, edge)
        }
        for (gy in 0 until tetris.rows) {
            for (gx in 0 until tetris.columns) {
                val type = tetris.cellAt(gx, gy)
                if (type != 0) drawBlock(gx, gy, type - 1, 1f)
            }
        }
        tetris.ghostCells().forEach { drawBlock(it.x, it.y, it.type, 0.16f) }
        tetris.activeCells().forEach { drawBlock(it.x, it.y, it.type, 1f) }

        if (tetris.clearingRecently()) {
            val flash = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Colors.alpha(paper, 0.7f) }
            tetris.lastClearRows.forEach { rowIndex ->
                if (rowIndex in 0 until tetris.rows) {
                    canvas.drawRect(left, top + rowIndex * cell, left + boardW, top + (rowIndex + 1) * cell, flash)
                }
            }
        }
        text(canvas, "COLIBRY", cx, cy + r * 0.88f, r * 0.052f, ink, Typeface.MONOSPACE, bold = true,
            spacing = 0.24f)
    }

    private fun drawFlip(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        val background = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(cx, cy * 0.92f, r * 1.15f,
                intArrayOf(Colors.mix(theme.backgroundCard, theme.primary, 0.10f), theme.background, Color.BLACK),
                floatArrayOf(0f, 0.62f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, width, height, background)

        // Minute track, like a mechanical bezel.
        val tick = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }
        for (index in 0 until 60) {
            val angle = (index * 6 - 90) * PI.toFloat() / 180f
            val major = index % 5 == 0
            tick.color = Colors.alpha(if (major) theme.secondary else Colors.TextMuted, if (major) 0.85f else 0.35f)
            tick.strokeWidth = r * if (major) 0.012f else 0.006f
            val inner = r * if (major) 0.82f else 0.86f
            canvas.drawLine(
                cx + cos(angle) * inner, cy + sin(angle) * inner,
                cx + cos(angle) * r * 0.91f, cy + sin(angle) * r * 0.91f, tick,
            )
        }

        val minute = state.time.minute
        if (minute != lastMinute) {
            if (lastMinute >= 0) {
                flipStartedAt = state.elapsedMillis
                flipFrom = lastMinute % 10
                flipTo = minute % 10
            }
            lastMinute = minute
        }

        val hour = if (state.use24Hour) state.time.hour else ((state.time.hour + 11) % 12) + 1
        val digits = listOf(hour / 10, hour % 10, minute / 10, minute % 10)
        val cardW = r * 0.31f
        val cardH = r * 0.46f
        val gap = r * 0.035f
        val total = cardW * 4 + gap * 3
        val startX = cx - total / 2f
        val top = cy - cardH * 0.60f
        for ((index, digit) in digits.withIndex()) {
            val x = startX + index * (cardW + gap)
            val progress = if (index == 3 && flipStartedAt >= 0 && !state.reduceMotion) {
                ((state.elapsedMillis - flipStartedAt) / 520f).coerceIn(0f, 1f)
            } else 1f
            val shown = if (index == 3 && progress < 0.5f) flipFrom else digit
            drawFlipCard(canvas, x, top, cardW, cardH, shown, index == 3, progress, r)
        }

        text(canvas, dayText(state), cx, cy + r * 0.30f, r * 0.075f, Colors.TextSecondary,
            Typeface.create("sans-serif-medium", Typeface.NORMAL), bold = true, spacing = 0.22f)
        val pillW = r * 0.94f
        val pillH = r * 0.16f
        val pillTop = cy + r * 0.36f
        val pill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Colors.alpha(Color.WHITE, 0.90f) }
        canvas.drawRoundRect(RectF(cx - pillW / 2f, pillTop, cx + pillW / 2f, pillTop + pillH),
            pillH / 2f, pillH / 2f, pill)
        text(canvas, state.time.format(DateTimeFormatter.ofPattern("EEEE", Locale.US)).uppercase(Locale.US),
            cx - r * 0.10f, pillTop + pillH * 0.68f, r * 0.070f, Color.BLACK,
            Typeface.create("sans-serif-medium", Typeface.NORMAL), bold = true, spacing = 0.08f)
        val dayBox = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = theme.primary }
        canvas.drawRoundRect(RectF(cx + r * 0.23f, pillTop + r * 0.015f, cx + r * 0.40f,
            pillTop + pillH - r * 0.015f), r * 0.03f, r * 0.03f, dayBox)
        text(canvas, state.time.dayOfMonth.toString().padStart(2, '0'), cx + r * 0.315f,
            pillTop + pillH * 0.68f, r * 0.070f, theme.onPrimary,
            Typeface.create("sans-serif-medium", Typeface.NORMAL), bold = true)

        if (state.batteryPercent >= 0) {
            text(canvas, "${state.batteryPercent}%", cx, cy - r * 0.36f, r * 0.058f, Colors.TextMuted,
                Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.08f)
        }
    }

    private fun drawFlipCard(
        canvas: Canvas, x: Float, y: Float, width: Float, height: Float, digit: Int,
        flipping: Boolean, progress: Float, r: Float,
    ) {
        val scale = if (flipping && progress < 1f) abs(cos(progress * PI.toFloat())) else 1f
        val cream = Colors.mix(0xFFEDE6D6.toInt(), theme.primary, 0.10f)
        val ink = Colors.mix(theme.background, Color.BLACK, 0.28f)
        canvas.save()
        canvas.scale(1f, scale.coerceAtLeast(0.02f), x + width / 2f, y + height / 2f)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(x, y, x, y + height,
                intArrayOf(Colors.mix(cream, Color.WHITE, 0.30f), cream, Colors.mix(cream, ink, 0.18f)),
                floatArrayOf(0f, 0.5f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawRoundRect(RectF(x, y, x + width, y + height), width * 0.12f, width * 0.12f, paint)
        val seam = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Colors.alpha(ink, 0.55f)
            strokeWidth = height * 0.018f
        }
        canvas.drawLine(x, y + height / 2f, x + width, y + height / 2f, seam)
        text(canvas, digit.toString(), x + width / 2f, y + height * 0.72f, height * 0.72f, ink,
            Typeface.create("sans-serif-condensed", Typeface.BOLD))
        canvas.restore()
    }

    private fun drawAurora(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        canvas.drawColor(theme.background)
        val phase = state.elapsedMillis / 4200f
        val colors = intArrayOf(theme.primary, theme.secondary, theme.tertiary, theme.primary)
        for (band in 0 until 4) {
            val path = Path()
            val amplitude = r * (0.22f + band * 0.05f)
            val baseY = cy + r * (-0.28f + band * 0.20f)
            path.moveTo(cx - r, baseY)
            var x = -r
            while (x <= r) {
                val wave = sin((x / r) * 2.1f + phase * (0.6f + band * 0.16f) + band * 1.9f)
                path.lineTo(cx + x, baseY + wave * amplitude)
                x += r * 0.06f
            }
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeCap = Paint.Cap.ROUND
                strokeWidth = r * (0.34f - band * 0.035f)
                shader = LinearGradient(0f, cy - r, 0f, cy + r,
                    intArrayOf(
                        Colors.alpha(colors[band], 0f),
                        Colors.alpha(colors[band], 0.55f),
                        Colors.alpha(colors[(band + 1) % colors.size], 0.30f),
                        Colors.alpha(colors[band], 0f),
                    ),
                    floatArrayOf(0f, 0.35f, 0.7f, 1f), Shader.TileMode.CLAMP)
            }
            canvas.drawPath(path, paint)
        }
        val vignette = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(cx, cy, r * 1.05f,
                intArrayOf(Color.TRANSPARENT, Colors.alpha(theme.background, 0.55f), theme.background),
                floatArrayOf(0.45f, 0.82f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawCircle(cx, cy, r, vignette)

        text(canvas, timeText(state), cx, cy + r * 0.10f, r * 0.38f, Color.WHITE,
            Typeface.create("sans-serif-light", Typeface.NORMAL))
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy + r * 0.25f, r * 0.068f,
            Colors.alpha(Color.WHITE, 0.72f), Typeface.create("sans-serif", Typeface.NORMAL),
            bold = true, spacing = 0.22f)
        text(canvas, "AURORA", cx, cy - r * 0.31f, r * 0.060f, Colors.alpha(theme.secondary, 0.85f),
            Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.34f)
    }

    private fun drawOrbit(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        val background = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(cx, cy, r,
                intArrayOf(Colors.mix(theme.backgroundCard, theme.primary, 0.16f), theme.background, Color.BLACK),
                floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, width, height, background)
        val time = state.elapsedMillis / 1000f
        val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
        val rings = listOf(
            Triple(0.44f, theme.primary, 5),
            Triple(0.63f, theme.secondary, 3),
            Triple(0.82f, theme.tertiary, 4),
        )
        rings.forEachIndexed { index, (radius, color, dots) ->
            ringPaint.color = Colors.alpha(color, 0.22f)
            ringPaint.strokeWidth = r * 0.006f
            canvas.drawCircle(cx, cy, r * radius, ringPaint)
            for (dot in 0 until dots) {
                val angle = time * (0.10f + index * 0.05f) * (if (index % 2 == 0) 1 else -1) +
                    dot * (6.283185f / dots) + index
                val x = cx + cos(angle) * r * radius
                val y = cy + sin(angle) * r * radius
                val glow = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = Colors.alpha(color, 0.20f) }
                canvas.drawCircle(x, y, r * 0.035f, glow)
                val core = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
                canvas.drawCircle(x, y, r * 0.011f, core)
            }
        }
        val secondAngle = state.time.second / 60f * 6.283185f - 1.5707964f
        ringPaint.color = Colors.alpha(theme.secondary, 0.9f)
        ringPaint.strokeWidth = r * 0.010f
        ringPaint.strokeCap = Paint.Cap.ROUND
        canvas.drawArc(RectF(cx - r * 0.92f, cy - r * 0.92f, cx + r * 0.92f, cy + r * 0.92f),
            secondAngle * 180f / PI.toFloat(), 8f, false, ringPaint)
        text(canvas, timeText(state), cx, cy + r * 0.06f, r * 0.30f, Color.WHITE,
            Typeface.create("sans-serif-light", Typeface.NORMAL))
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy + r * 0.20f, r * 0.062f,
            Colors.TextSecondary, Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.18f)
    }

    private fun drawAnalog(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        val warm = Colors.mix(theme.backgroundCard, theme.primary, 0.14f)
        val background = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(cx, cy - r * 0.2f, r * 1.1f,
                intArrayOf(Colors.mix(warm, Color.WHITE, 0.10f), warm, theme.background),
                floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, width, height, background)
        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = Colors.alpha(Color.WHITE, 0.35f)
        }
        line.strokeWidth = r * 0.008f
        canvas.drawCircle(cx, cy, r * 0.88f, line)
        val tick = Paint(Paint.ANTI_ALIAS_FLAG).apply { strokeCap = Paint.Cap.ROUND }
        for (index in 0 until 60) {
            val angle = (index * 6 - 90) * PI.toFloat() / 180f
            val major = index % 5 == 0
            tick.color = Colors.alpha(Color.WHITE, if (major) 0.75f else 0.28f)
            tick.strokeWidth = r * if (major) 0.012f else 0.005f
            val inner = r * if (major) 0.77f else 0.81f
            canvas.drawLine(cx + cos(angle) * inner, cy + sin(angle) * inner,
                cx + cos(angle) * r * 0.86f, cy + sin(angle) * r * 0.86f, tick)
        }
        val numeral = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Colors.alpha(Color.WHITE, 0.85f)
            textAlign = Paint.Align.CENTER
            textSize = r * 0.13f
            typeface = Typeface.create("serif", Typeface.NORMAL)
        }
        for ((value, angle) in listOf(12 to -90f, 3 to 0f, 6 to 90f, 9 to 180f)) {
            val rad = angle * PI.toFloat() / 180f
            val x = cx + cos(rad) * r * 0.62f
            val y = cy + sin(rad) * r * 0.62f - (numeral.ascent() + numeral.descent()) / 2f
            canvas.drawText(value.toString(), x, y, numeral)
        }
        text(canvas, "COLIBRY", cx, cy - r * 0.36f, r * 0.052f, Colors.alpha(Color.WHITE, 0.6f),
            Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.30f)

        val seconds = state.time.second + state.time.nano / 1_000_000_000f
        val minute = state.time.minute + seconds / 60f
        val hour = (state.time.hour % 12) + minute / 60f
        fun hand(angleDegrees: Float, length: Float, stroke: Float, color: Int, tail: Float) {
            val rad = (angleDegrees - 90f) * PI.toFloat() / 180f
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
                strokeWidth = stroke
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawLine(cx - cos(rad) * tail, cy - sin(rad) * tail,
                cx + cos(rad) * length, cy + sin(rad) * length, paint)
        }
        hand(hour * 30f, r * 0.42f, r * 0.030f, Color.WHITE, r * 0.08f)
        hand(minute * 6f, r * 0.62f, r * 0.020f, Color.WHITE, r * 0.10f)
        hand(seconds * 6f, r * 0.66f, r * 0.008f, theme.tertiary, r * 0.12f)
        val center = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = theme.tertiary }
        canvas.drawCircle(cx, cy, r * 0.030f, center)
        val centerInner = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = theme.background }
        canvas.drawCircle(cx, cy, r * 0.014f, centerInner)

        val window = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Colors.alpha(Color.WHITE, 0.92f) }
        canvas.drawRoundRect(RectF(cx + r * 0.42f, cy - r * 0.09f, cx + r * 0.68f, cy + r * 0.09f),
            r * 0.02f, r * 0.02f, window)
        text(canvas, state.time.dayOfMonth.toString(), cx + r * 0.55f, cy + r * 0.035f, r * 0.09f,
            Color.BLACK, Typeface.create("sans-serif-medium", Typeface.NORMAL), bold = true)
        if (state.batteryPercent >= 0) {
            text(canvas, "${state.batteryPercent}%", cx, cy + r * 0.42f, r * 0.055f,
                Colors.alpha(Color.WHITE, 0.62f), Typeface.create("sans-serif", Typeface.NORMAL),
                bold = true, spacing = 0.10f)
        }
    }

    private fun drawDigital(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        val background = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, 0f, height,
                intArrayOf(theme.background, Colors.mix(theme.backgroundCard, theme.primary, 0.22f), theme.background),
                floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, width, height, background)
        text(canvas, timeText(state), cx, cy + r * 0.10f, r * 0.54f, Color.WHITE,
            Typeface.create("sans-serif-thin", Typeface.NORMAL), spacing = -0.04f)
        val accent = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = theme.primary }
        canvas.drawRoundRect(RectF(cx - r * 0.16f, cy + r * 0.22f, cx + r * 0.16f, cy + r * 0.232f),
            r * 0.01f, r * 0.01f, accent)
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy + r * 0.32f, r * 0.064f,
            Colors.TextSecondary, Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.26f)
        if (state.batteryPercent >= 0) {
            val track = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Colors.alpha(Color.WHITE, 0.12f) }
            val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = theme.secondary }
            val left = cx - r * 0.16f
            val top = cy - r * 0.34f
            canvas.drawRoundRect(RectF(left, top, left + r * 0.32f, top + r * 0.010f), r * 0.005f, r * 0.005f, track)
            canvas.drawRoundRect(RectF(left, top, left + r * 0.32f * (state.batteryPercent / 100f),
                top + r * 0.010f), r * 0.005f, r * 0.005f, fill)
        }
    }

    private fun drawEqualizer(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        canvas.drawColor(theme.background)
        val glow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(cx, cy, r, intArrayOf(Colors.alpha(theme.primary, 0.20f), Color.TRANSPARENT),
                floatArrayOf(0f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawCircle(cx, cy, r, glow)
        val time = state.elapsedMillis / 1000f
        val bars = 56
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeWidth = r * 0.022f
            shader = SweepGradient(cx, cy, intArrayOf(theme.primary, theme.secondary, theme.tertiary, theme.primary), null)
        }
        val base = r * 0.64f
        for (index in 0 until bars) {
            val angle = index / bars.toFloat() * 360f
            val phase = index * 0.55f
            val energy = abs(sin(time * 2.4f + phase)) * 0.55f +
                abs(sin(time * 5.1f - phase * 1.7f)) * 0.30f +
                abs(cos(time * 0.9f + phase * 0.4f)) * 0.15f
            val length = r * (0.05f + energy * 0.24f)
            val rad = (angle - 90f) * PI.toFloat() / 180f
            canvas.drawLine(cx + cos(rad) * base, cy + sin(rad) * base,
                cx + cos(rad) * (base + length), cy + sin(rad) * (base + length), paint)
        }
        val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = Colors.alpha(Color.WHITE, 0.10f)
            strokeWidth = r * 0.005f
        }
        canvas.drawCircle(cx, cy, base - r * 0.05f, ring)
        text(canvas, timeText(state), cx, cy + r * 0.08f, r * 0.34f, Color.WHITE,
            Typeface.create("sans-serif-light", Typeface.NORMAL))
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy + r * 0.23f, r * 0.060f,
            Colors.TextSecondary, Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.20f)
        text(canvas, "PULSE", cx, cy - r * 0.24f, r * 0.055f, Colors.alpha(theme.secondary, 0.8f),
            Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.32f)
    }

    private fun drawStarfield(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        val background = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(cx, cy, r,
                intArrayOf(Colors.mix(theme.background, theme.primary, 0.14f), theme.background, Color.BLACK),
                floatArrayOf(0f, 0.5f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, width, height, background)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        for (star in stars) {
            val distance = star.distance.coerceAtLeast(0.02f)
            val x = cx + cos(star.angle) * distance * r
            val y = cy + sin(star.angle) * distance * r
            val trail = r * (0.02f + star.speed * 260f) * distance
            val tailX = cx + cos(star.angle) * (distance * r - trail)
            val tailY = cy + sin(star.angle) * (distance * r - trail)
            paint.color = Colors.alpha(Color.WHITE, (0.20f + distance * 0.75f).coerceAtMost(0.95f))
            paint.strokeWidth = star.size * (0.4f + distance)
            paint.strokeCap = Paint.Cap.ROUND
            if (distance > 0.06f) {
                canvas.drawLine(tailX, tailY, x, y, paint)
            } else {
                canvas.drawCircle(x, y, paint.strokeWidth * 0.5f, paint)
            }
        }
        text(canvas, timeText(state), cx, cy + r * 0.07f, r * 0.32f, Color.WHITE,
            Typeface.create("sans-serif-light", Typeface.NORMAL))
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy + r * 0.22f, r * 0.060f,
            Colors.TextSecondary, Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.20f)
    }

    private fun drawMatrix(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        canvas.drawColor(Colors.mix(theme.background, Color.BLACK, 0.45f))
        val glyphPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = Typeface.MONOSPACE
            textAlign = Paint.Align.CENTER
            textSize = r * 0.075f
        }
        val charset = "アイウエオカキクケコサシスセソタチツテト0123456789"
        val columnWidth = (2f * r) / matrix.size
        for (column in matrix) {
            val x = cx - r + (column.x + 0.5f) * columnWidth
            val headY = cy - r + (column.position % 1.9f) * r
            for (index in 0 until column.length) {
                val y = headY - index * r * 0.085f
                if (y < cy - r || y > cy + r) continue
                val fade = 1f - index / column.length.toFloat()
                val glyph = charset[(column.seed + index * 7 + (column.position * 3).toInt()).mod(charset.length)]
                glyphPaint.color = if (index == 0) {
                    Colors.alpha(Color.WHITE, 0.95f)
                } else {
                    Colors.alpha(if (index % 3 == 0) theme.secondary else theme.primary, fade * 0.75f)
                }
                canvas.drawText(glyph.toString(), x, y, glyphPaint)
            }
        }
        val boxW = r * 1.02f
        val boxH = r * 0.46f
        val box = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Colors.alpha(theme.background, 0.82f) }
        canvas.drawRoundRect(RectF(cx - boxW / 2f, cy - boxH / 2f, cx + boxW / 2f, cy + boxH / 2f),
            r * 0.05f, r * 0.05f, box)
        val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = Colors.alpha(theme.secondary, 0.55f)
            strokeWidth = r * 0.006f
        }
        canvas.drawRoundRect(RectF(cx - boxW / 2f, cy - boxH / 2f, cx + boxW / 2f, cy + boxH / 2f),
            r * 0.05f, r * 0.05f, border)
        text(canvas, timeText(state), cx, cy + r * 0.04f, r * 0.26f, Color.WHITE, Typeface.MONOSPACE, bold = true)
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy + r * 0.16f, r * 0.055f,
            Colors.alpha(theme.secondary, 0.9f), Typeface.MONOSPACE, bold = true, spacing = 0.12f)
    }

    private fun drawTetrominoRain(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        val background = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, width, height,
                intArrayOf(theme.background, Colors.mix(theme.background, theme.primary, 0.20f), theme.background),
                floatArrayOf(0f, 0.5f, 1f), Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, width, height, background)
        text(canvas, timeText(state), cx, cy - r * 0.30f, r * 0.38f, Color.WHITE,
            Typeface.create("sans-serif-light", Typeface.NORMAL))
        text(canvas, dateText(state).uppercase(Locale.US), cx, cy - r * 0.15f, r * 0.060f,
            Colors.TextSecondary, Typeface.create("sans-serif", Typeface.NORMAL), bold = true, spacing = 0.22f)

        val cell = r * 0.100f
        val visibleRows = 7
        val rowOffset = rain.rows - visibleRows
        val boardW = cell * rain.columns
        val boardH = cell * visibleRows
        val left = cx - boardW / 2f
        val top = cy + r * 0.19f
        val grid = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Colors.alpha(Color.WHITE, 0.06f)
            strokeWidth = 1f
        }
        for (x in 0..rain.columns) {
            canvas.drawLine(left + x * cell, top, left + x * cell, top + boardH, grid)
        }
        for (y in 0..visibleRows) {
            canvas.drawLine(left, top + y * cell, left + boardW, top + y * cell, grid)
        }
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        fun block(x: Int, y: Int, type: Int, alpha: Float) {
            if (y < rowOffset) return
            val row = y - rowOffset
            val color = blockColor(type)
            paint.color = Colors.alpha(color, alpha)
            val bx = left + x * cell
            val by = top + row * cell
            canvas.drawRoundRect(RectF(bx + cell * 0.08f, by + cell * 0.08f,
                bx + cell * 0.92f, by + cell * 0.92f), cell * 0.16f, cell * 0.16f, paint)
        }
        for (y in 0 until rain.rows) for (x in 0 until rain.columns) {
            val type = rain.cellAt(x, y)
            if (type != 0) block(x, y, type - 1, 0.48f)
        }
        rain.activeCells().forEach { block(it.x, it.y, it.type, 0.85f) }
    }

    private fun drawAmbient(canvas: Canvas, width: Float, height: Float, state: FaceRenderState) {
        val r = min(width, height) / 2f
        val cx = width / 2f
        val cy = height / 2f
        canvas.drawColor(Color.BLACK)
        val shift = ((state.time.minute % 5) - 2) * r * 0.018f
        val dim = Colors.alpha(Color.WHITE, 0.72f)
        when (face) {
            WatchFaceId.ANALOG -> {
                val tick = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = dim; strokeWidth = r * 0.008f }
                for (index in 0 until 12) {
                    val angle = (index * 30 - 90) * PI.toFloat() / 180f
                    canvas.drawLine(cx + cos(angle) * r * 0.64f, cy + sin(angle) * r * 0.64f,
                        cx + cos(angle) * r * 0.72f, cy + sin(angle) * r * 0.72f, tick)
                }
                val minute = state.time.minute + state.time.second / 60f
                val hour = (state.time.hour % 12) + minute / 60f
                fun hand(angle: Float, length: Float, stroke: Float) {
                    val rad = (angle - 90f) * PI.toFloat() / 180f
                    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = dim; strokeWidth = stroke; strokeCap = Paint.Cap.ROUND }
                    canvas.drawLine(cx, cy, cx + cos(rad) * length, cy + sin(rad) * length, paint)
                }
                hand(hour * 30f, r * 0.34f, r * 0.028f)
                hand(minute * 6f, r * 0.52f, r * 0.018f)
            }
            WatchFaceId.TETRIS, WatchFaceId.TETROMINO -> {
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = dim }
                val cell = r * 0.055f
                val pattern = listOf(0 to 1, 1 to 1, 2 to 1, 2 to 0, 3 to 0)
                pattern.forEach { (x, y) ->
                    canvas.drawRoundRect(RectF(cx - cell * 2 + x * cell, cy + r * 0.32f + y * cell,
                        cx - cell * 2 + (x + 1) * cell - 2f, cy + r * 0.32f + (y + 1) * cell - 2f),
                        cell * 0.18f, cell * 0.18f, paint)
                }
            }
            WatchFaceId.STARFIELD -> {
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = dim }
                listOf(-0.30f to -0.22f, 0.26f to -0.34f, 0.34f to 0.22f, -0.22f to 0.30f).forEach { (x, y) ->
                    canvas.drawCircle(cx + x * r, cy + y * r, r * 0.012f, paint)
                }
            }
            WatchFaceId.EQUALIZER, WatchFaceId.ORBIT, WatchFaceId.AURORA -> {
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    color = Colors.alpha(Color.WHITE, 0.35f)
                    strokeWidth = r * 0.006f
                }
                canvas.drawCircle(cx, cy, r * 0.60f, paint)
            }
            else -> Unit
        }
        text(canvas, timeText(state), cx + shift, cy + r * 0.05f, r * 0.26f, dim,
            Typeface.create("sans-serif-light", Typeface.NORMAL))
        text(canvas, dateText(state).uppercase(Locale.US), cx + shift, cy + r * 0.18f, r * 0.052f,
            Colors.alpha(Color.WHITE, 0.45f), Typeface.create("sans-serif", Typeface.NORMAL),
            bold = true, spacing = 0.16f)
        if (state.batteryPercent >= 0) {
            text(canvas, "${state.batteryPercent}%", cx + shift, cy - r * 0.18f, r * 0.044f,
                Colors.alpha(Color.WHITE, 0.38f), Typeface.create("sans-serif", Typeface.NORMAL), bold = true)
        }
    }

    // ---------------------------------------------------------------- helpers

    private fun blockColor(type: Int): Int {
        val palette = intArrayOf(
            theme.primary, theme.secondary, theme.tertiary,
            Colors.mix(theme.primary, theme.secondary, 0.5f),
            Colors.mix(theme.secondary, theme.tertiary, 0.5f),
            Colors.mix(theme.tertiary, theme.primary, 0.5f),
            Colors.mix(theme.primary, Color.WHITE, 0.30f),
        )
        return palette[type.mod(palette.size)]
    }

    private fun timeText(state: FaceRenderState): String {
        val hour = if (state.use24Hour) state.time.hour else ((state.time.hour + 11) % 12) + 1
        return String.format(Locale.US, "%02d:%02d", hour, state.time.minute)
    }

    private fun dateText(state: FaceRenderState): String =
        state.time.format(DateTimeFormatter.ofPattern("EEE d MMM", Locale.US))

    private fun dayText(state: FaceRenderState): String =
        state.time.format(DateTimeFormatter.ofPattern("EEEE", Locale.US))

    private fun text(
        canvas: Canvas,
        value: String,
        x: Float,
        y: Float,
        size: Float,
        color: Int,
        typeface: Typeface,
        bold: Boolean = false,
        spacing: Float = 0f,
        align: Paint.Align = Paint.Align.CENTER,
    ) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            textSize = size
            textAlign = align
            this.typeface = if (bold) Typeface.create(typeface, Typeface.BOLD) else typeface
            letterSpacing = spacing
            isSubpixelText = true
        }
        canvas.drawText(value, x, y, paint)
    }

    private class Star(
        val angle: Float,
        var distance: Float,
        val speed: Float,
        val size: Float,
    )

    private class GlyphColumn(
        val x: Int,
        var position: Float,
        val speed: Float,
        val length: Int,
        val seed: Int,
    )
}
