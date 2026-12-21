package com.colibry.watch.phone.ui

import android.text.format.DateFormat
import androidx.activity.compose.LocalActivity
import androidx.activity.ComponentActivity
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.repeatOnLifecycle
import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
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
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.shared.WatchFaceId
import java.time.ZonedDateTime
import kotlin.math.min
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.withContext

/** Decode the shared dial layers off the UI thread. */
@Composable
fun FacePreview(
    face: WatchFaceId,
    suite: SuiteTheme,
    batteryPercent: Int,
    modifier: Modifier = Modifier,
    live: Boolean = true,
    reduceMotion: Boolean = false,
    ambient: Boolean = false,
) {
    val context = LocalContext.current
    val lifecycle = (LocalActivity.current as? ComponentActivity)?.lifecycle
    val renderer by produceState<FaceRenderer?>(null, face, suite, ambient) {
        value = null
        value = withContext(Dispatchers.IO) { FaceRenderer(context.assets, WatchConfig(face, suite), ambient) }
    }
    val use24Hour = DateFormat.is24HourFormat(context)
    var time by remember { mutableStateOf(ZonedDateTime.now()) }
    LaunchedEffect(face, live, reduceMotion, ambient, lifecycle) {
        val interval = when {
            ambient || !live || reduceMotion || !face.animated -> 60_000L
            face == WatchFaceId.TETRIS || face == WatchFaceId.TETROMINO -> 160L
            face == WatchFaceId.ANALOG -> 1_000L
            else -> 50L
        }
        lifecycle?.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            while (isActive) {
                time = ZonedDateTime.now()
                delay(interval - System.currentTimeMillis() % interval)
            }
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
                renderer?.render(
                    canvas.nativeCanvas,
                    radius * 2f,
                    FaceRenderState(
                        time = time,
                        batteryPercent = batteryPercent,
                        use24Hour = use24Hour,
                        reduceMotion = reduceMotion || !live,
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
