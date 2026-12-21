package com.colibry.watch.phone.ui

import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.colibry.watch.phone.R
import com.colibry.watch.shared.SuiteTheme

/** Apple-leaning layout with the Colibry glass palette. */
val Outfit = FontFamily(
    Font(R.font.outfit_light, FontWeight.Light),
    Font(R.font.outfit_regular, FontWeight.Normal),
    Font(R.font.outfit_medium, FontWeight.Medium),
    Font(R.font.outfit_semibold, FontWeight.SemiBold),
    Font(R.font.outfit_bold, FontWeight.Bold),
    Font(R.font.outfit_black, FontWeight.Black),
)

val LocalSuiteTheme = staticCompositionLocalOf { SuiteTheme.MidnightAurora }

val SuiteTypography = Typography(
    displayLarge = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Light, fontSize = 68.sp, letterSpacing = (-2.4).sp),
    displayMedium = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Light, fontSize = 52.sp, letterSpacing = (-1.6).sp),
    headlineLarge = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.SemiBold, fontSize = 32.sp, letterSpacing = (-0.8).sp),
    headlineMedium = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.SemiBold, fontSize = 26.sp, letterSpacing = (-0.6).sp),
    headlineSmall = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Medium, fontSize = 20.sp, letterSpacing = (-0.3).sp),
    titleLarge = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.SemiBold, fontSize = 18.sp, letterSpacing = (-0.2).sp),
    titleMedium = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Medium, fontSize = 16.sp),
    bodyLarge = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Normal, fontSize = 16.sp, lineHeight = 23.sp),
    bodyMedium = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Normal, fontSize = 14.sp, lineHeight = 20.sp),
    bodySmall = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Normal, fontSize = 12.sp, lineHeight = 17.sp),
    labelLarge = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.SemiBold, fontSize = 15.sp, letterSpacing = 0.2.sp),
    labelMedium = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.Medium, fontSize = 12.sp, letterSpacing = 0.4.sp),
    labelSmall = TextStyle(fontFamily = Outfit, fontWeight = FontWeight.SemiBold, fontSize = 10.sp, letterSpacing = 1.5.sp),
)

@Composable
fun ColibryWatchTheme(
    suite: SuiteTheme,
    content: @Composable () -> Unit,
) {
    val dark = darkColorScheme(
        primary = Color(suite.primary),
        onPrimary = Color(suite.onPrimary),
        secondary = Color(suite.secondary),
        onSecondary = Color(suite.onSecondary),
        tertiary = Color(suite.tertiary),
        background = Color(suite.background),
        onBackground = Color.White,
        surface = Color(suite.backgroundCard),
        onSurface = Color.White,
        surfaceVariant = Color.White.copy(alpha = 0.07f),
        onSurfaceVariant = Color.White.copy(alpha = 0.70f),
        outline = Color.White.copy(alpha = 0.16f),
        error = Color(0xFFFF5A7A),
    )
    CompositionLocalProvider(LocalSuiteTheme provides suite, LocalContentColor provides dark.onBackground) {
        MaterialTheme(colorScheme = dark, typography = SuiteTypography, content = content)
    }
}
