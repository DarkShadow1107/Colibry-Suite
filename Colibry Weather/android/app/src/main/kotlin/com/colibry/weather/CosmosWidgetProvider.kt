package com.colibry.weather

import android.graphics.Bitmap
import android.graphics.Color
import android.widget.RemoteViews
import java.time.Duration
import java.time.Instant
import java.util.Locale
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

data class MoonPhaseInfo(val age: Double, val illumination: Int, val name: String, val nextEvent: String)

object MoonPhaseCalculator {
    private const val CYCLE = 29.530588853
    private const val SYNODIC_ANCHOR = "2000-01-06T18:14:00Z"

    fun now(): MoonPhaseInfo {
        val anchor = Instant.parse(SYNODIC_ANCHOR)
        val days = Duration.between(anchor, Instant.now()).toMillis() / 86_400_000.0
        val age = ((days % CYCLE) + CYCLE) % CYCLE
        val fraction = age / CYCLE
        val illumination = (((1.0 - cos(fraction * 2.0 * Math.PI)) / 2.0) * 100.0).roundToInt()
        val name = when {
            age < 1.85 -> "New Moon"
            age < 5.54 -> "Waxing Crescent"
            age < 9.23 -> "First Quarter"
            age < 12.92 -> "Waxing Gibbous"
            age < 16.61 -> "Full Moon"
            age < 20.30 -> "Waning Gibbous"
            age < 23.99 -> "Last Quarter"
            age < 27.68 -> "Waning Crescent"
            else -> "New Moon"
        }
        val fullDistance = if (age < CYCLE / 2.0) CYCLE / 2.0 - age else CYCLE - age + CYCLE / 2.0
        val newDistance = CYCLE - age
        val nextEvent = if (fullDistance < newDistance) {
            "Full moon in ${formatDays(fullDistance)}"
        } else {
            "New moon in ${formatDays(newDistance)}"
        }
        return MoonPhaseInfo(age, illumination, name, nextEvent)
    }

    private fun formatDays(days: Double): String = when {
        days < 1.0 -> "<1 day"
        else -> "${days.roundToInt()} days"
    }
}

object MoonBitmapRenderer {
    private val cache = LinkedHashMap<String, Bitmap>()

    @Synchronized
    fun render(info: MoonPhaseInfo, size: Int = 112): Bitmap {
        val key = "${(info.age * 50.0).roundToInt()}-$size"
        cache[key]?.let { return it }

        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val center = size / 2f
        val radius = size * 0.39f

        val pixels = IntArray(size * size)
        val phase = info.age / 29.530588853
        val sunX = sin(phase * 2.0 * Math.PI)
        val sunZ = -cos(phase * 2.0 * Math.PI)
        for (y in 0 until size) {
            for (x in 0 until size) {
                val nx = (x - center) / radius
                val ny = (y - center) / radius
                val distance = nx * nx + ny * ny
                if (distance > 1.0) {
                    val glow = max(0.0, 1.22 - sqrt(distance)) / 0.22
                    if (glow > 0.0) {
                        pixels[y * size + x] = Color.argb((glow * 42.0).roundToInt(), 110, 205, 255)
                    }
                    continue
                }
                val nz = sqrt(max(0.0, 1.0 - distance))
                val light = nx * sunX + nz * sunZ
                val edgeShade = 0.78 + nz * 0.22
                val craterNoise = sin(nx * 19.0 + ny * 7.0) * sin(nx * 8.0 - ny * 17.0)
                val crater = if (craterNoise > 0.87) -28.0 else 0.0
                val base = if (light > 0.0) 124.0 + light * 84.0 else 25.0 + max(0.0, light + 0.35) * 30.0
                val tone = min(238.0, max(12.0, base * edgeShade + crater)).roundToInt()
                val alpha = if (light > -0.12) 255 else 235
                pixels[y * size + x] = Color.argb(alpha, tone, tone, min(255, tone + 5))
            }
        }
        bitmap.setPixels(pixels, 0, size, 0, 0, size, size)
        if (cache.size >= 20) cache.remove(cache.keys.first())
        cache[key] = bitmap
        return bitmap
    }
}

abstract class BaseCosmosWidgetProvider : BaseWeatherWidgetProvider() {
    override val styleTextIds: IntArray = intArrayOf()
    override val conditionViewId: Int? = null
    override val secondaryTextIds: IntArray = intArrayOf(R.id.widget_moon_illumination)

    protected fun bindMoon(views: RemoteViews, snapshot: WidgetSnapshot?): MoonPhaseInfo {
        val phase = MoonPhaseCalculator.now()
        views.setImageViewBitmap(R.id.widget_moon_image, MoonBitmapRenderer.render(phase))
        views.setTextViewText(R.id.widget_moon_phase, phase.name)
        views.setTextViewText(R.id.widget_moon_illumination, "${phase.illumination}% illuminated")
        views.setTextViewText(R.id.widget_moon_next, phase.nextEvent)
        val place = snapshot?.city ?: "Your sky"
        views.setTextViewText(R.id.widget_location, place)
        return phase
    }
}

class MoonPhaseWidgetProvider : BaseCosmosWidgetProvider() {
    override val layout = R.layout.widget_moon

    override fun bind(context: android.content.Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        bindMoon(views, snapshot)
    }
}

class CosmosWidgetProvider : BaseCosmosWidgetProvider() {
    override val layout = R.layout.widget_cosmos
    override val secondaryTextIds: IntArray = intArrayOf(
        R.id.widget_moon_illumination,
        R.id.widget_cosmos_cycle,
        R.id.widget_cosmos_status,
    )

    override fun bind(context: android.content.Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        val phase = bindMoon(views, snapshot)
        views.setTextViewText(R.id.widget_cosmos_cycle, String.format(Locale.US, "Lunar cycle • day %.1f of 29.5", phase.age))
        views.setTextViewText(R.id.widget_cosmos_status, "Moon phase calculated offline")
    }
}
