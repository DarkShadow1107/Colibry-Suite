package com.colibry.ui

import android.content.Context
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight

internal enum class SuiteTheme(val title: String, val accent: Long, val dark: Long, val surface: Long, val light: Long) {
    MIDNIGHT("Midnight Aurora", 0xFFA8F4EA, 0xFF121527, 0xFF20243A, 0xFFF2F5FF),
    EMERALD("Emerald Abyss", 0xFF73E0B8, 0xFF0D1915, 0xFF1A2B23, 0xFFE9F7EF),
    SOLAR("Solar Flare", 0xFFFFB56F, 0xFF20130E, 0xFF35241A, 0xFFFFF1E2),
    CYBERPUNK("Cyberpunk Neon", 0xFFE39BFF, 0xFF190F20, 0xFF30213A, 0xFFFAEDFF),
    NOTHING("Nothing Phone", 0xFFFF3B30, 0xFF111111, 0xFF242424, 0xFFF4F4F4),
}

internal enum class IconShape(val label: String) {
    SQUIRCLE("Squircle"), CIRCLE("Circle"), ROUNDED("Rounded")
}

internal enum class ColorMode(val label: String) {
    SYSTEM("Follow device"), DARK("Dark"), LIGHT("Light")
}

@Composable
internal fun ColibryUiTheme(
    context: Context,
    theme: SuiteTheme,
    mode: ColorMode,
    content: @Composable () -> Unit,
) {
    val dark = when (mode) {
        ColorMode.SYSTEM -> isSystemInDarkTheme()
        ColorMode.DARK -> true
        ColorMode.LIGHT -> false
    }
    val accent = Color(theme.accent)
    val background = Color(if (dark) theme.dark else theme.light)
    val surface = Color(if (dark) theme.surface else 0xFFFFFFFF)
    val scheme = remember(theme, dark) {
        if (dark) darkColorScheme(
            primary = accent,
            onPrimary = Color(theme.dark),
            secondary = accent,
            background = background,
            surface = background,
            surfaceContainer = surface,
            surfaceContainerHigh = Color(theme.surface),
            onSurface = Color(0xFFF6F4FA),
            onSurfaceVariant = Color(0xFFC9CBD6),
            outline = Color(theme.accent).copy(alpha = .38f),
        ) else lightColorScheme(
            primary = Color(theme.dark),
            onPrimary = Color.White,
            secondary = accent,
            background = background,
            surface = background,
            surfaceContainer = surface,
            surfaceContainerHigh = Color(theme.light).copy(alpha = .8f),
            onSurface = Color(0xFF1D2028),
            onSurfaceVariant = Color(0xFF5C606B),
            outline = Color(theme.dark).copy(alpha = .25f),
        )
    }
    val fonts = remember(context) {
        FontFamily(
            Font("Outfit-Regular.ttf", context.assets),
            Font("Outfit-Medium.ttf", context.assets, FontWeight.Medium),
            Font("Outfit-SemiBold.ttf", context.assets, FontWeight.SemiBold),
            Font("Outfit-Bold.ttf", context.assets, FontWeight.Bold),
        )
    }
    val typography = remember(fonts) {
        with(Typography()) {
            copy(
                displaySmall = displaySmall.copy(fontFamily = fonts),
                headlineMedium = headlineMedium.copy(fontFamily = fonts),
                headlineSmall = headlineSmall.copy(fontFamily = fonts),
                titleLarge = titleLarge.copy(fontFamily = fonts),
                titleMedium = titleMedium.copy(fontFamily = fonts),
                bodyLarge = bodyLarge.copy(fontFamily = fonts),
                bodyMedium = bodyMedium.copy(fontFamily = fonts),
                labelLarge = labelLarge.copy(fontFamily = fonts),
            )
        }
    }
    MaterialTheme(colorScheme = scheme, typography = typography, content = content)
}
