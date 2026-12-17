package com.colibry.watch.shared

import android.graphics.Color

/**
 * The five Colibry suite themes, mirrored from DESIGN_LANGUAGE.md so the phone
 * companion and the watch face agree on every colour.
 */
data class SuiteTheme(
    val id: String,
    val name: String,
    val background: Int,
    val backgroundCard: Int,
    val primary: Int,
    val secondary: Int,
    val tertiary: Int,
) {
    val onPrimary: Int get() = Colors.contrastOn(primary)
    val onSecondary: Int get() = Colors.contrastOn(secondary)

    companion object {
        val MidnightAurora = SuiteTheme(
            "midnight", "Midnight Aurora",
            0xFF0F071D.toInt(), 0xFF160D25.toInt(), 0xFF8A2BE2.toInt(), 0xFF00FFE0.toInt(), 0xFFFF2E93.toInt(),
        )
        val EmeraldAbyss = SuiteTheme(
            "emerald", "Emerald Abyss",
            0xFF041812.toInt(), 0xFF08261E.toInt(), 0xFF00A86B.toInt(), 0xFF00FF88.toInt(), 0xFF80FF00.toInt(),
        )
        val SolarFlare = SuiteTheme(
            "solar", "Solar Flare",
            0xFF1B0700.toInt(), 0xFF260D04.toInt(), 0xFFD43F00.toInt(), 0xFFFFA500.toInt(), 0xFFFFCC00.toInt(),
        )
        val CyberpunkNeon = SuiteTheme(
            "cyberpunk", "Cyberpunk Neon",
            0xFF120216.toInt(), 0xFF1E0424.toInt(), 0xFFFF007F.toInt(), 0xFF00FFE0.toInt(), 0xFFFFFF00.toInt(),
        )
        val NothingPhone = SuiteTheme(
            "nothing", "Nothing Phone",
            0xFF000000.toInt(), 0xFF0A0A0A.toInt(), 0xFFFF0000.toInt(), 0xFFFFFFFF.toInt(), 0xFFFF3333.toInt(),
        )

        val all: List<SuiteTheme> = listOf(
            MidnightAurora, EmeraldAbyss, SolarFlare, CyberpunkNeon, NothingPhone,
        )

        fun byId(id: String?): SuiteTheme = all.firstOrNull { it.id == id } ?: MidnightAurora
    }
}

/** Shared glass and text tokens from the suite design language. */
object Colors {
    const val Background = 0xFF07050E.toInt()
    const val BackgroundCard = 0xFF100D1F.toInt()
    const val GlassWhite = 0x10FFFFFF
    const val GlassWhiteSelected = 0x1EFFFFFF
    const val GlassBorder = 0x1AFFFFFF
    const val GlassBorderFocused = 0x40FFFFFF
    const val TextPrimary = 0xFFFFFFFF.toInt()
    const val TextSecondary = 0xB3FFFFFF.toInt()
    const val TextMuted = 0x66FFFFFF.toInt()

    /** Black or white, whichever reads better on [background]. */
    fun contrastOn(background: Int): Int {
        val luminance = (0.2126 * Color.red(background) + 0.7152 * Color.green(background) +
            0.0722 * Color.blue(background)) / 255.0
        return if (luminance > 0.58) Color.BLACK else Color.WHITE
    }

    fun mix(from: Int, to: Int, amount: Float): Int {
        val t = amount.coerceIn(0f, 1f)
        return Color.argb(
            (Color.alpha(from) + (Color.alpha(to) - Color.alpha(from)) * t).toInt(),
            (Color.red(from) + (Color.red(to) - Color.red(from)) * t).toInt(),
            (Color.green(from) + (Color.green(to) - Color.green(from)) * t).toInt(),
            (Color.blue(from) + (Color.blue(to) - Color.blue(from)) * t).toInt(),
        )
    }

    fun alpha(color: Int, alpha: Float): Int =
        (color and 0x00FFFFFF) or ((alpha.coerceIn(0f, 1f) * 255).toInt() shl 24)
}
