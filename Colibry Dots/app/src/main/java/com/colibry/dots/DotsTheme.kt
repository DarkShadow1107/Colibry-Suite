package com.colibry.dots

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.core.view.WindowCompat

private val daylight = lightColorScheme(
    primary = Color(0xFF964400), onPrimary = Color.White,
    secondaryContainer = Color(0xFFFFDFBE), onSecondaryContainer = Color(0xFF522400),
    background = Color(0xFFFFF9F4), surface = Color(0xFFFFF9F4),
    surfaceContainer = Color(0xFFF4ECE4), onSurface = Color(0xFF211B17), onSurfaceVariant = Color(0xFF615750)
)

private fun night(background: Long, card: Long, accent: Long) = darkColorScheme(
    background = Color(background), surface = Color(background), surfaceContainer = Color(card),
    primary = Color(accent), onPrimary = Color(background),
    secondaryContainer = lerp(Color(card), Color(accent), .22f), onSecondaryContainer = Color.White,
    onSurface = Color.White, onSurfaceVariant = Color(0xFFD4D0D9)
)

private fun Palette.colors(light: Boolean) = when (this) {
    Palette.SYSTEM -> if (light) daylight else night(0xFF111112, 0xFF202023, 0xFFFFB466)
    Palette.MIDNIGHT -> night(0xFF0D0E19, 0xFF1B1C2A, 0xFFC6AAFF)
    Palette.EMERALD -> night(0xFF071410, 0xFF112A22, 0xFF67E6BD)
    Palette.SOLAR -> night(0xFF1B0700, 0xFF36170A, 0xFFFFB459)
    Palette.NEON -> night(0xFF120216, 0xFF2D1033, 0xFFFF79BC)
    Palette.NOTHING -> night(0xFF000000, 0xFF191919, 0xFFFFFFFF)
}

@Composable internal fun Activity.DotsTheme(palette: Palette, content: @Composable () -> Unit) {
    val light = isSystemInDarkTheme().not() && palette == Palette.SYSTEM
    val scheme = remember(palette, light) { palette.colors(light) }
    LaunchedEffect(light) {
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = light
            isAppearanceLightNavigationBars = light
        }
    }
    val type = remember {
        val outfit = FontFamily(
            Font("Outfit-Regular.ttf", assets),
            Font("Outfit-Medium.ttf", assets, FontWeight.Medium),
            Font("Outfit-Bold.ttf", assets, FontWeight.Bold)
        )
        with(Typography()) {
            copy(headlineSmall = headlineSmall.copy(fontFamily = outfit),
                titleMedium = titleMedium.copy(fontFamily = outfit),
                bodyLarge = bodyLarge.copy(fontFamily = outfit),
                bodyMedium = bodyMedium.copy(fontFamily = outfit),
                labelLarge = labelLarge.copy(fontFamily = outfit))
        }
    }
    MaterialTheme(colorScheme = scheme, typography = type, content = content)
}
