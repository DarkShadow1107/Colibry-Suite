package com.colibry.watch.shared

import android.content.res.AssetManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.PI
import kotlin.math.sin
import org.json.JSONArray
import org.json.JSONObject

data class FaceRenderState(
    val time: ZonedDateTime = ZonedDateTime.now(),
    val batteryPercent: Int,
    val use24Hour: Boolean,
    val reduceMotion: Boolean = false,
)

/** Preview the same images, geometry and clock-driven layers exported to WFF. */
class FaceRenderer(assets: AssetManager, config: WatchConfig, private val ambient: Boolean = false) {
    private val date = DateTimeFormatter.ofPattern("EEE · d MMM", Locale.getDefault())
    private val bitmapPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val layers: List<Layer>

    init {
        val scene = if (ambient) assets.open("ambient.json").bufferedReader().use {
            JSONObject(it.readText()).getJSONArray(config.face.key)
        } else assets.open("dials/${config.face.key}.json").bufferedReader().use {
            JSONArray(it.readText())
        }
        layers = List(scene.length()) { index ->
            val part = scene.getJSONObject(index)
            val name = part.optString("name")
            val directory = "dials/${config.assetKey}/drawable-nodpi"
            val path = when (part.getString("kind")) {
                "image" -> "$directory/$name.webp"
                "hand" -> "watchfaces/$name.png"
                else -> null
            }
            val animation = if (part.getString("kind") == "cascade") {
                assets.open("$directory/cascade.gif").use { Cascade(it.readBytes()) }
            } else null
            Layer(part, path?.let { assets.open(it).use { stream -> BitmapFactory.decodeStream(stream) } }, animation)
        }
    }

    // Movie also supports API 26/27. Decode into a tiny software surface before
    // drawing on Compose's hardware canvas, using the exact GIF shipped in WFF.
    @Suppress("DEPRECATION")
    private class Cascade(bytes: ByteArray) {
        private val movie = requireNotNull(android.graphics.Movie.decodeByteArray(bytes, 0, bytes.size))
        private val bitmap = Bitmap.createBitmap(movie.width(), movie.height(), Bitmap.Config.ARGB_8888)
        private val canvas = Canvas(bitmap)
        private val duration = movie.duration().coerceAtLeast(1)

        fun frame(state: FaceRenderState): Bitmap {
            val offset = if (state.reduceMotion) duration / 3 else (state.time.toInstant().toEpochMilli() % duration).toInt()
            movie.setTime(offset)
            movie.draw(canvas, 0f, 0f)
            return bitmap
        }
    }

    private class Layer(part: JSONObject, val bitmap: Bitmap?, val animation: Cascade?) {
        val kind = part.getString("kind")
        val name = part.optString("name")
        val x = part.optInt("x").toFloat()
        val y = part.optInt("y").toFloat()
        val speed = part.optInt("speed")
        val motion = part.optString("motion")
        val width = part.getInt("w").toFloat()
        val bounds = if (kind == "hand") {
            RectF(-width / 2, -part.getInt("length").toFloat(), width / 2, part.getInt("tail").toFloat())
        } else RectF(x, y, x + width, y + part.optInt("h"))
        val paint = if (bitmap == null && animation == null) Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            textSize = part.getInt("size").toFloat()
            color = Color.parseColor(part.getString("color"))
            typeface = when (part.getString("weight")) {
                "bold" -> Typeface.DEFAULT_BOLD
                "light" -> Typeface.create("sans-serif-light", Typeface.NORMAL)
                else -> Typeface.DEFAULT
            }
        } else null
    }

    fun render(canvas: Canvas, size: Float, state: FaceRenderState) {
        val time = state.time
        if (ambient) canvas.drawColor(Color.BLACK)
        val seconds = if (ambient || state.reduceMotion) 2f else time.second + time.nano / 1_000_000_000f
        val flip = (.08f + 2.8f * seconds).coerceAtMost(1f)
        val hour = if (state.use24Hour) time.hour else (time.hour + 11) % 12 + 1
        val hh = hour.toString().padStart(2, '0')
        val mm = time.minute.toString().padStart(2, '0')
        canvas.save()
        canvas.scale(size / 450f, size / 450f)
        for (layer in layers) {
            canvas.save()
            if (layer.kind == "hand") {
                val angle = when (layer.name) {
                    "hour_hand" -> (time.hour % 12) * 30f + time.minute / 2f
                    "minute_hand" -> time.minute * 6f + time.second / 10f
                    else -> time.second * 6f
                }
                canvas.translate(225f, 225f)
                canvas.rotate(angle)
            }
            when (layer.motion) {
                "rotate" -> canvas.rotate(layer.speed * seconds, 225f, 225f)
                "wave" -> canvas.translate(0f, 28f * sin(layer.speed * seconds * .314159f))
                "pulse" -> {
                    val scale = 1f + layer.speed * .055f * sin(seconds * PI.toFloat())
                    canvas.scale(scale, scale, 225f, 225f)
                }
                "rain" -> canvas.translate(0f, 50 * (seconds % 4))
                "progress" -> canvas.scale(.64f, 1f, layer.x, layer.y)
                "flip" -> canvas.scale(1f, flip, layer.bounds.centerX(), layer.bounds.centerY())
            }
            val bitmap = layer.animation?.frame(state) ?: layer.bitmap
            if (bitmap != null) {
                canvas.drawBitmap(bitmap, null, layer.bounds, bitmapPaint)
            } else {
                val text = when (layer.kind) {
                    "hours" -> hh
                    "seconds" -> time.second.toString().padStart(2, '0')
                    "minutes" -> {
                        canvas.scale(1f, flip, layer.x, layer.y)
                        mm
                    }
                    "time" -> "$hh:$mm"
                    "day" -> time.dayOfMonth.toString()
                    "date" -> date.format(time)
                    "battery" -> if (state.batteryPercent < 0) "—" else "${state.batteryPercent}%"
                    "zone" -> DateTimeFormatter.ofPattern("z").format(time)
                    // Demo readings only; installed packages use Wear OS data sources.
                    "heart" -> "72"
                    "steps" -> "6420"
                    "goal" -> "10000"
                    "progress" -> "64%"
                    "alerts" -> "3"
                    "vo2" -> "44.2"
                    else -> ""
                }
                val paint = requireNotNull(layer.paint)
                canvas.drawText(text, layer.x, layer.y - (paint.ascent() + paint.descent()) / 2, paint)
            }
            canvas.restore()
        }
        canvas.restore()
    }
}
