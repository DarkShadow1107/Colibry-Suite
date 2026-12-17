package com.colibry.desktop.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val ZenithDark = darkColorScheme(
    primary = Color(0xFF00E5FF),
    secondary = Color(0xFF8A2BE2),
    background = Color(0xFF0F071D),
    surface = Color(0xFF1A1033),
    onPrimary = Color.Black,
    onBackground = Color.White,
    onSurface = Color.White
)

@Composable
fun ColibryDesktopTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = ZenithDark, content = content)
}
