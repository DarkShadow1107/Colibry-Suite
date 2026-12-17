package com.colibry.watch.phone.ui

import android.os.SystemClock
import android.text.format.DateFormat
import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import com.colibry.watch.shared.FaceRenderState
import com.colibry.watch.shared.FaceRenderer
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.WatchFaceId
import java.time.ZonedDateTime
import kotlin.math.min
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive

/**
 * Circular live preview of a catalogue face, painted by the same renderer the
 * watch uses. Grid previews can opt out of the 30 fps ticker.
 */
@Composable
fun FacePreview(
    face: WatchFaceId,
    suite: SuiteTheme,
    batteryPercent: Int,
    modifier: Modifier = Modifier,
    live: Boolean = true,
    reduceMotion: Boolean = false,
) {
    val context = LocalContext.current
    val renderer = remember(face, suite) { FaceRenderer(face, suite) }
    val use24Hour = remember(context) { DateFormat.is24HourFormat(context) }
    var elapsed by remember(face) { mutableLongStateOf(2_800L + face.ordinal * 1_300L) }
    LaunchedEffect(face, live, reduceMotion) {
        if (!live || reduceMotion || !face.animated) return@LaunchedEffect
        val start = SystemClock.elapsedRealtime() - elapsed
        while (isActive) {
            elapsed = SystemClock.elapsedRealtime() - start
            delay(33)
        }
    }
    Canvas(modifier) {
        val radius = min(size.width, size.height) / 2f
        val center = Offset(size.width / 2f, size.height / 2f)
        val clip = Path().apply {
            addOval(Rect(center.x - radius, center.y - radius, center.x + radius, center.y + radius))
        }
        clipPath(clip) {
            drawIntoCanvas { canvas ->
                canvas.save()
                canvas.translate(center.x - radius, center.y - radius)
                renderer.render(
                    canvas.nativeCanvas,
                    radius * 2f,
                    radius * 2f,
                    FaceRenderState(
                        time = ZonedDateTime.now(),
                        elapsedMillis = elapsed,
                        batteryPercent = batteryPercent,
                        use24Hour = use24Hour,
                        reduceMotion = reduceMotion,
                    ),
                )
                canvas.restore()
            }
        }
        drawCircle(
            color = androidx.compose.ui.graphics.Color.White.copy(alpha = 0.12f),
            radius = radius - 1f,
            center = center,
            style = Stroke(width = 1.4f),
        )
    }
}
