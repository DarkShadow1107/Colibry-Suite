package com.colibry.watch.wear

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.os.SystemClock
import android.text.format.DateFormat
import android.view.View
import com.colibry.watch.shared.FaceRenderState
import com.colibry.watch.shared.FaceRenderer
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.WatchFaceId
import java.time.ZonedDateTime
import kotlin.math.min

/** Circular, continuously animated preview of a catalogue face. */
class FacePreviewView(context: Context) : View(context) {
    private val renderer = FaceRenderer()
    private val startedAt = SystemClock.elapsedRealtime()
    private var lastFrame = 0L

    fun show(face: WatchFaceId, theme: SuiteTheme) {
        renderer.setSelection(face, theme)
        invalidate()
    }

    override fun onDraw(canvas: Canvas) {
        val size = min(width, height).toFloat()
        if (size <= 0f) return
        val cx = width / 2f
        val cy = height / 2f
        val clip = Path().apply { addCircle(cx, cy, size / 2f - 1f, Path.Direction.CW) }
        canvas.save()
        canvas.clipPath(clip)
        canvas.translate(cx - size / 2f, cy - size / 2f)
        val now = SystemClock.elapsedRealtime()
        renderer.render(
            canvas, size, size,
            FaceRenderState(
                time = ZonedDateTime.now(),
                elapsedMillis = now - startedAt,
                batteryPercent = WearStatus.batteryPercent(context),
                use24Hour = DateFormat.is24HourFormat(context),
            ),
        )
        canvas.restore()
        val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = Color.argb(60, 255, 255, 255)
            strokeWidth = resources.displayMetrics.density
        }
        canvas.drawCircle(cx, cy, size / 2f - 1f, ring)
        if (isShown) {
            val elapsed = now - lastFrame
            lastFrame = now
            postInvalidateDelayed((33L - elapsed).coerceIn(1L, 33L))
        }
    }
}
