package com.colibry.dots

import android.content.Context
import androidx.datastore.core.CorruptionException
import androidx.datastore.core.Serializer
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.dataStore
import java.io.InputStream
import java.io.OutputStream
import org.json.JSONException
import org.json.JSONObject

internal enum class Strength(val title: String, val gain: Float) {
    GENTLE("Gentler", .55f), DEFAULT("Default", 1f), STRONG("Stronger", 1.45f)
}
internal enum class Tone(val title: String) { DUAL("Two-tone"), LIGHT("Light"), DARK("Dark") }
internal enum class Palette(val title: String) {
    SYSTEM("System"), MIDNIGHT("Midnight Aurora"), EMERALD("Emerald Abyss"),
    SOLAR("Solar Flare"), NEON("Cyberpunk Neon"), NOTHING("Nothing Phone")
}

internal data class Options(
    val strength: Strength = Strength.DEFAULT,
    val tone: Tone = Tone.DUAL,
    val groups: Int = 6,
    val dots: Int = 4,
    val size: Int = 6,
    val edgeFade: Int = 18,
    val opacity: Int = 90,
    val fade: Boolean = true,
    val diagnostics: Boolean = false,
    val asked: Boolean = false,
    val palette: Palette = Palette.SYSTEM
)

private object OptionsSerializer : Serializer<Options> {
    override val defaultValue = Options()
    override suspend fun readFrom(input: InputStream): Options = try {
        val json = JSONObject(input.readBytes().decodeToString())
        Options(
            Strength.entries.find { it.name == json.optString("strength") } ?: Strength.DEFAULT,
            Tone.entries.find { it.name == json.optString("tone") } ?: Tone.DUAL,
            json.optInt("groups", 6).coerceIn(5, 6),
            json.optInt("dots", json.optInt("pairs", 4)).coerceIn(3, 6),
            json.optInt("size", 6).coerceIn(4, 10),
            json.optInt("edgeFade", json.optInt("margin", 18)).coerceIn(8, 40),
            json.optInt("opacity", 90).coerceIn(20, 100),
            json.optBoolean("fade", true), json.optBoolean("diagnostics"), json.optBoolean("asked"),
            Palette.entries.find { it.name == json.optString("palette") } ?: Palette.SYSTEM
        )
    } catch (e: JSONException) {
        throw CorruptionException("Invalid Dots settings", e)
    }

    override suspend fun writeTo(t: Options, output: OutputStream) {
        output.write(JSONObject().put("strength", t.strength.name).put("tone", t.tone.name)
            .put("groups", t.groups).put("dots", t.dots).put("size", t.size).put("edgeFade", t.edgeFade)
            .put("opacity", t.opacity).put("fade", t.fade)
            .put("diagnostics", t.diagnostics).put("asked", t.asked)
            .put("palette", t.palette.name).toString().toByteArray())
    }
}

internal val Context.settingsStore by dataStore("dots.json", OptionsSerializer,
    corruptionHandler = ReplaceFileCorruptionHandler { Options() })
