package com.colibry.island.data

import kotlinx.serialization.Serializable

/** Match the five named palettes in packages/zenith_ui. Persist the enum name. */
@Serializable
enum class SuiteTheme(
    val label: String,
    val background: Long,
    val card: Long,
    val primary: Long,
    val secondary: Long,
    val tertiary: Long,
) {
    MIDNIGHT("Midnight Aurora", 0xFF0F071D, 0xFF160D25, 0xFF8A2BE2, 0xFF00FFE0, 0xFFFF2E93),
    EMERALD("Emerald Abyss", 0xFF041812, 0xFF08261E, 0xFF00A86B, 0xFF00FF88, 0xFF80FF00),
    SOLAR("Solar Flare", 0xFF1B0700, 0xFF260D04, 0xFFD43F00, 0xFFFFA500, 0xFFFFCC00),
    NEON("Cyberpunk Neon", 0xFF120216, 0xFF1E0424, 0xFFFF007F, 0xFF00FFE0, 0xFFFFFF00),
    NOTHING("Nothing Phone", 0xFF000000, 0xFF0A0A0A, 0xFFFF0000, 0xFFFFFFFF, 0xFFFF3333),
}

/** A preset writes the same color controls as the editor, so every detail
 * remains editable. Keep geometry, effects, per-edge widths and timing intact. */
internal fun IslandSettings.withSuiteTheme(theme: SuiteTheme, matchIsland: Boolean): IslandSettings {
    if (!matchIsland) return copy(suiteTheme = theme)
    return copy(
        suiteTheme = theme,
        color = theme.background,
        expandedColorEnabled = true, expandedColor = theme.card,
        outline = true, outlineColor = theme.primary, outlineFromArt = false,
        expandedOutlineColor = theme.primary,
        accentMode = AccentMode.CUSTOM, accentColor = theme.secondary,
        actionColorEnabled = true, actionColor = theme.secondary,
        glowCustomColor = true, glowColor = theme.primary,
        textColorEnabled = false,
    )
}
