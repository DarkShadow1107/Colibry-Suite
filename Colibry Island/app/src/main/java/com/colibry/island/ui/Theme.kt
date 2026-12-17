package com.colibry.island.ui

import android.app.Activity
import androidx.compose.foundation.background
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import com.colibry.island.data.SettingsRepo
import com.colibry.island.data.SuiteTheme
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map

@Immutable
internal data class UiPalette(
    val Bg: Color,
    val Card: Color,
    val CardBorder: Color,
    val IconBg: Color,
    val IconTint: Color,
    val Indicator: Color,
    val Primary: Color,
    val OnPrimary: Color,
    val Text: Color,
    val Sub: Color,
    val Divider: Color,
    val Nav: Color,
    val Outline: Color,
    val InactiveTrack: Color,
    val ValueBg: Color,
    val PreviewStart: Color,
    val PreviewEnd: Color,
    val PreviewLight: Color,
    val PreviewBorder: Color,
    val isLight: Boolean,
)

private fun SuiteTheme.palette(): UiPalette {
    val base = Color(background)
    val panel = Color(card)
    val flat = this == SuiteTheme.NOTHING
    val hue = if (flat) Color.White else Color(primary)
    val accent = Color(secondary)
    return UiPalette(
        Bg = base,
        Card = lerp(panel, Color.White, .035f),
        CardBorder = lerp(panel, Color.White, .15f),
        IconBg = lerp(panel, hue, .18f),
        IconTint = lerp(hue, Color.White, .46f),
        Indicator = if (flat) Color(primary) else accent,
        Primary = accent,
        OnPrimary = base,
        Text = Color.White,
        Sub = lerp(panel, Color.White, .73f),
        Divider = lerp(panel, Color.White, .12f),
        Nav = lerp(panel, hue, .08f),
        Outline = lerp(panel, Color.White, .55f),
        InactiveTrack = lerp(panel, Color.White, .26f),
        ValueBg = lerp(panel, accent, .13f),
        PreviewStart = lerp(panel, hue, if (flat) .08f else .36f),
        PreviewEnd = lerp(panel, if (flat) hue else Color(tertiary), if (flat) .08f else .14f),
        PreviewLight = accent.copy(alpha = if (flat) 0f else .16f),
        PreviewBorder = lerp(panel, accent, .28f),
        isLight = false,
    )
}

private val LocalPalette = staticCompositionLocalOf { SuiteTheme.MIDNIGHT.palette() }

internal val Ui: UiPalette
    @Composable get() = LocalPalette.current

@Composable
internal fun Activity.AppSystemBars() {
    val light = Ui.isLight
    SideEffect {
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = light
            isAppearanceLightNavigationBars = light
        }
    }
}

/** Category colors also identify event types in the live preview. */
object Tile {
    val Blue = Color(0xFF0A84FF)
    val Green = Color(0xFF34C759)
    val Orange = Color(0xFFFF9F0A)
    val Red = Color(0xFFFF453A)
    val Purple = Color(0xFFBF5AF2)
    val Pink = Color(0xFFFF2D78)
    val Teal = Color(0xFF30B0C7)
    val Indigo = Color(0xFF5E5CE6)
    val Yellow = Color(0xFFFFB800)
    val Gray = Color(0xFF8E8E93)
    val Battery = Color(0xFF9BDBB3)
    val Connection = Color(0xFF9FCFFF)
    val Music = Color(0xFFEAAACF)
    val Time = Color(0xFFF2CA94)
    val Device = Color(0xFF99D4DB)
}

@Composable
internal fun Modifier.suiteBackdrop(): Modifier {
    val p = Ui
    if (p.Bg == Color.Black) return background(p.Bg)
    return background(remember(p) {
        Brush.linearGradient(listOf(lerp(p.Bg, p.PreviewStart, .6f), p.Bg, lerp(p.Bg, p.PreviewEnd, .45f)))
    })
}

@Composable
fun IslandTheme(content: @Composable () -> Unit) {
    val theme by remember { SettingsRepo.state.map { it.suiteTheme }.distinctUntilChanged() }
        .collectAsState(initial = SettingsRepo.current.suiteTheme)
    val palette = remember(theme) { theme.palette() }
    val scheme = remember(theme) {
        with(palette) {
            darkColorScheme(
                primary = Primary, onPrimary = OnPrimary,
                primaryContainer = ValueBg, onPrimaryContainer = Text,
                secondary = lerp(Color(theme.primary), Text, .42f), onSecondary = Bg,
                secondaryContainer = IconBg, onSecondaryContainer = Text,
                tertiary = Color(theme.tertiary), onTertiary = Bg,
                background = Bg, onBackground = Text, surface = Card, onSurface = Text,
                surfaceVariant = IconBg, onSurfaceVariant = Sub,
                surfaceContainerLowest = Bg, surfaceContainerLow = Card,
                surfaceContainer = Card, surfaceContainerHigh = Nav, surfaceContainerHighest = IconBg,
                outline = Outline, outlineVariant = CardBorder,
            )
        }
    }
    CompositionLocalProvider(LocalPalette provides palette) {
        MaterialTheme(
            colorScheme = scheme,
            typography = InterTypography,
            shapes = Shapes(
                small = RoundedCornerShape(10.dp),
                medium = RoundedCornerShape(14.dp),
                large = RoundedCornerShape(20.dp),
                extraLarge = RoundedCornerShape(22.dp),
            ),
            content = content,
        )
    }
}
