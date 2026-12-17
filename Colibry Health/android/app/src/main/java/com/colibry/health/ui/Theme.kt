package com.colibry.health.ui

import android.content.Context
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

/**
 * One Health theme. Backgrounds and the two accent colors change;
 * semantic data colors (heart pink, sleep violet, water blue...) stay put so
 * charts remain readable in every theme.
 */
data class HealthThemeSpec(
    val id: String,
    val label: String,
    val background: Color,
    val backgroundAlt: Color,
    val surface: Color,
    val surfaceAlt: Color,
    val primary: Color,
    val secondary: Color,
)

val HealthThemes: List<HealthThemeSpec> = listOf(
    HealthThemeSpec(
        "midnight", "Midnight Aurora",
        Color(0xFF0B1022), Color(0xFF101733), Color(0xFF171329), Color(0xFF202449),
        Color(0xFF00E5A0), Color(0xFF00FFE0),
    ),
    HealthThemeSpec(
        "emerald", "Emerald Abyss",
        Color(0xFF041812), Color(0xFF08231A), Color(0xFF0B2B1F), Color(0xFF123A2A),
        Color(0xFF00A86B), Color(0xFF00FF88),
    ),
    HealthThemeSpec(
        "solar", "Solar Flare",
        Color(0xFF1B0700), Color(0xFF2A0F02), Color(0xFF2A1307), Color(0xFF3D1E0C),
        Color(0xFFD43F00), Color(0xFFFFA500),
    ),
    HealthThemeSpec(
        "neon", "Cyberpunk Neon",
        Color(0xFF120216), Color(0xFF1D0524), Color(0xFF22082B), Color(0xFF30103B),
        Color(0xFFFF007F), Color(0xFF00FFE0),
    ),
    HealthThemeSpec(
        "nothing", "Nothing Phone",
        Color(0xFF000000), Color(0xFF0B0B0B), Color(0xFF111111), Color(0xFF1A1A1A),
        Color(0xFFFF0000), Color(0xFFFFFFFF),
    ),
)

/**
 * The Health palette. Themeable entries are snapshot state, so
 * switching a theme recomposes every screen that reads them.
 */
object HealthColors {
    var Background by mutableStateOf(HealthThemes[0].background)
    var BackgroundAlt by mutableStateOf(HealthThemes[0].backgroundAlt)
    var Surface by mutableStateOf(HealthThemes[0].surface)
    var SurfaceAlt by mutableStateOf(HealthThemes[0].surfaceAlt)
    var Green by mutableStateOf(HealthThemes[0].primary)
    var Teal by mutableStateOf(HealthThemes[0].secondary)

    // Semantic colors: the same in every theme.
    val Pink = Color(0xFFFF2E93)
    val Purple = Color(0xFF8A2BE2)
    val Orange = Color(0xFFFFA500)
    val Blue = Color(0xFF4D9FFF)
    val Red = Color(0xFFFF5252)
    val Yellow = Color(0xFFFFCC00)
    val TextPrimary = Color(0xFFF4F6FF)
    val TextSecondary = Color(0xFFBBC9DC)
    val TextMuted = Color(0xFF7A8599)
    val Border = Color(0x33FFFFFF)
    val Glass = Color(0x14FFFFFF)
    val Track = Color(0x22FFFFFF)
}

fun applyHealthTheme(theme: HealthThemeSpec) {
    HealthColors.Background = theme.background
    HealthColors.BackgroundAlt = theme.backgroundAlt
    HealthColors.Surface = theme.surface
    HealthColors.SurfaceAlt = theme.surfaceAlt
    HealthColors.Green = theme.primary
    HealthColors.Teal = theme.secondary
}

/** Persists the chosen theme in a small app-private preference file. */
object HealthThemeManager {
    private const val PREFS = "health_appearance"
    private const val KEY_THEME = "theme_id"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun currentId(context: Context): String =
        prefs(context).getString(KEY_THEME, null) ?: HealthThemes[0].id

    fun restore(context: Context) {
        val id = currentId(context)
        applyHealthTheme(HealthThemes.firstOrNull { it.id == id } ?: HealthThemes[0])
    }

    fun select(context: Context, theme: HealthThemeSpec) {
        applyHealthTheme(theme)
        prefs(context).edit().putString(KEY_THEME, theme.id).apply()
    }
}

private val AppTypography = Typography(
    displaySmall = TextStyle(fontSize = 34.sp, fontWeight = FontWeight.Black),
    headlineMedium = TextStyle(fontSize = 26.sp, fontWeight = FontWeight.Bold),
    titleLarge = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.Bold),
    titleMedium = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold),
    bodyLarge = TextStyle(fontSize = 15.sp),
    bodyMedium = TextStyle(fontSize = 13.sp),
    bodySmall = TextStyle(fontSize = 11.sp),
    labelSmall = TextStyle(fontSize = 10.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 1.1.sp),
)

@Composable
fun ColibryHealthTheme(content: @Composable () -> Unit) {
    // Built inside the composable so a theme switch updates every Material
    // component as well as the custom glass surfaces.
    val scheme = darkColorScheme(
        primary = HealthColors.Green,
        onPrimary = Color(0xFF04241A),
        primaryContainer = HealthColors.Green.copy(alpha = 0.18f),
        onPrimaryContainer = HealthColors.Teal,
        secondary = HealthColors.Teal,
        onSecondary = Color(0xFF00312C),
        secondaryContainer = HealthColors.Teal.copy(alpha = 0.16f),
        onSecondaryContainer = HealthColors.Teal,
        tertiary = HealthColors.Pink,
        onTertiary = Color(0xFF3A001C),
        background = HealthColors.Background,
        onBackground = HealthColors.TextPrimary,
        surface = HealthColors.Surface,
        onSurface = HealthColors.TextPrimary,
        surfaceVariant = HealthColors.SurfaceAlt,
        onSurfaceVariant = HealthColors.TextSecondary,
        outline = HealthColors.Border,
        error = HealthColors.Red,
        onError = Color(0xFF2B0000),
    )
    MaterialTheme(colorScheme = scheme, typography = AppTypography, content = content)
}
