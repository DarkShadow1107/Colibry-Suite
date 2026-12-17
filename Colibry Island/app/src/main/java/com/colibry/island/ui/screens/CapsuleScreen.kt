package com.colibry.island.ui.screens

import com.colibry.island.island.PreviewScene
import androidx.compose.runtime.saveable.rememberSaveable

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.height
import androidx.compose.material.icons.rounded.Height
import androidx.compose.material.icons.rounded.RoundedCorner
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.FontDownload
import androidx.compose.material.icons.rounded.FormatBold
import androidx.compose.material.icons.rounded.TextIncrease
import androidx.compose.material.icons.rounded.WidthNormal
import androidx.compose.material3.Icon
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.platform.LocalContext
import com.colibry.island.data.IslandFont
import com.colibry.island.island.IslandType
import com.colibry.island.island.island
import com.colibry.island.ui.posOf
import java.io.File
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Animation
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Opacity
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.BatterySaver
import androidx.compose.material.icons.rounded.BlurCircular
import androidx.compose.material.icons.rounded.BlurOn
import androidx.compose.material.icons.rounded.BubbleChart
import androidx.compose.material.icons.rounded.Contactless
import androidx.compose.material.icons.rounded.Flare
import androidx.compose.material.icons.rounded.FormatColorFill
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.LineWeight
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.material.icons.rounded.OpenWith
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.Waves
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.colibry.island.core.Tints
import com.colibry.island.core.tr
import com.colibry.island.core.trf
import com.colibry.island.data.Elasticity
import com.colibry.island.data.ExpandStyle
import com.colibry.island.data.FxRate
import com.colibry.island.data.IslandSettings
import com.colibry.island.data.NewFeature
import com.colibry.island.data.SettingsRepo
import com.colibry.island.ui.ChoiceDialog
import com.colibry.island.ui.Group
import com.colibry.island.ui.GroupItem
import com.colibry.island.ui.GroupSlider
import com.colibry.island.ui.GroupToggle
import com.colibry.island.ui.Page
import com.colibry.island.ui.Pos
import com.colibry.island.ui.SettingsDisclosure
import com.colibry.island.ui.Screen
import com.colibry.island.ui.SectionHeader
import com.colibry.island.ui.SettingsTabs
import com.colibry.island.ui.Tile
import com.colibry.island.ui.Ui
import com.colibry.island.ui.readableAccent

/**
 * «Оформление»: где стоит остров и как он выглядит — положение и размер, цвет и стекло, анимации и эффекты.
 * Что остров показывает и как себя ведёт — во вкладке «Функции».
 */
@Composable
fun CapsuleScreen(open: (Screen) -> Unit) {
    val s by SettingsRepo.state.collectAsState()
    Page(tr("Appearance"), action = { SettingsSearchAction(open) }) {
        IslandPreview()
        GroupItem(Pos.Single, Icons.Rounded.Palette, tr("Themes"), s.suiteTheme.label,
            color = Ui.Primary, onClick = { open(Screen.THEMES) }) { Arrow() }

        SectionHeader(tr("Position and size"))
        Group {
            GroupItem(Pos.First, Icons.Rounded.OpenWith, tr("Position and size"),
                trf("Capsule {0}×{1} dp — fit it to the camera", com.colibry.island.ui.formatDp(s.widthDp), com.colibry.island.ui.formatDp(s.heightDp)),
                color = Tile.Indigo, newFeatures = NewFeature.placement, onClick = { open(Screen.SIZE) }) { Arrow() }
            GroupItem(Pos.Last, Icons.Rounded.SwapHoriz, tr("Size and shape"),
                trf("With activity, expanded island and notifications: width {0}%, text {1}%", s.expandedWidthPercent, s.contentScale,
                ),
                color = Tile.Purple, onClick = { open(Screen.LOOK) }) { Arrow() }
        }

        SectionHeader(tr("Color and material"))
        Group {
            GroupItem(Pos.First, Icons.Rounded.FormatColorFill, tr("Color and border"),
                tr("Capsule and cards: fill, border, glass and controls"),
                color = Tile.Orange, onClick = { open(Screen.COLORS) }) { Arrow() }
            GroupItem(Pos.Last, Icons.Rounded.LibraryMusic, tr("Player"),
                tr("Style, artwork and song information in the capsule"),
                color = Tile.Pink, newFeatures = setOf(NewFeature.PLAYER_GRADIENT), onClick = { open(Screen.PLAYER_LOOK) }) { Arrow() }
        }

        SectionHeader(tr("Font"))
        GroupItem(Pos.Single, Icons.Rounded.FontDownload, tr("Island font"),
            "${fontTitle(s)} · ${weightTitle(s.fontWeightShift)}", color = Tile.Pink, onClick = { open(Screen.FONT) }) { Arrow() }

        SectionHeader(tr("Animations"))
        Group {
            GroupItem(Pos.First, Icons.Rounded.Animation, tr("Island expansion"),
                "${s.expandStyle.title} · ${s.durationPercent}%",
                color = Tile.Blue, newFeatures = NewFeature.expansion, onClick = { open(Screen.ANIM) }) { Arrow() }
            GroupItem(Pos.Last, Icons.Rounded.AutoAwesome, tr("Effects"), effectsSummary(s),
                color = Tile.Purple, onClick = { open(Screen.EFFECTS) }) { Arrow() }
        }
    }
}

/** Пункт «Упругость» с выбором — прямо в «Оформлении», рядом с «Раскрытием острова». */
@Composable
private fun ElasticityItem(pos: Pos, s: IslandSettings, color: Color) {
    var dialog by remember { mutableStateOf(false) }
    GroupItem(pos, Icons.Rounded.Waves, tr("Elasticity"), s.elasticity.title, color = color, onClick = { dialog = true })
    if (dialog) {
        ChoiceDialog(tr("Animation elasticity"), Elasticity.entries, s.elasticity, { it.title },
            { v -> SettingsRepo.update { copy(elasticity = v) } }) { dialog = false }
    }
}

/** «Размер с активностью»: насколько капсула с навигатором, фонариком или музыкой толще и шире спокойной. */
@Composable
fun LookScreen(onBack: () -> Unit) {
    val s by SettingsRepo.state.collectAsState()
    var card by rememberSaveable { mutableStateOf(false) }
    var scene by rememberSaveable { mutableStateOf(PreviewScene.MUSIC) }
    Page(tr("Size and shape"), onBack, preview = {
        SettingsPreview(card, scene, onScene = { scene = it }, onCardChange = { card = it })
    }) {
        if (!card) {
            SectionHeader(tr("Active capsule"))
            SettingsHint(tr("Extra size while an activity is present. Set the base size and position in Position and size."))
            Group {
                GroupSlider(Pos.First, Icons.Rounded.LineWeight, tr("Extra height"), s.activeExtra.toFloat(), 0f..14f, "+${s.activeExtra} dp", color = Tile.Purple) {
                    v -> SettingsRepo.update { copy(activeExtra = v.toInt()) }
                }
                GroupSlider(Pos.Last, Icons.Rounded.SwapHoriz, tr("Extra width"), s.activeWidth.toFloat(), 0f..200f, "+${s.activeWidth} dp", color = Tile.Blue) {
                    v -> SettingsRepo.update { copy(activeWidth = (v / 5).toInt() * 5) }
                }
            }
        } else {
            SectionHeader(tr("Expanded cards and notifications"))
            Group {
                GroupSlider(Pos.First, Icons.Rounded.WidthNormal, tr("Card width"), s.expandedWidthPercent.toFloat(), 60f..100f, "${s.expandedWidthPercent}%", color = Tile.Blue) {
                    v -> SettingsRepo.update { copy(expandedWidthPercent = (v / 5).toInt() * 5) }
                }
                GroupSlider(Pos.Middle, Icons.Rounded.TextIncrease, tr("Text and icon size"), s.contentScale.toFloat(), 70f..130f, "${s.contentScale}%", color = Tile.Pink) {
                    v -> SettingsRepo.update { copy(contentScale = (v / 5).toInt() * 5) }
                }
                GroupSlider(Pos.Last, Icons.Rounded.Height, tr("Maximum height"), s.expandedMaxHeight.toFloat(), 180f..480f, "${s.expandedMaxHeight} dp", color = Tile.Blue) {
                    v -> SettingsRepo.update { copy(expandedMaxHeight = (v / 30).roundToInt() * 30) }
                }
            }
            SettingsHint(tr("Limits long cards, which scroll inside. Short cards are not stretched."))
        }
        SectionHeader(tr("Rounded corners"))
        val radius = if (card) s.expandedCornerRadius else s.cornerRadius
        SettingsTabs(listOf(true, false), radius < 0, { if (it) tr("Automatic") else tr("Custom radius") }) { auto ->
            SettingsRepo.update { if (card) copy(expandedCornerRadius = if (auto) -1 else 32) else copy(cornerRadius = if (auto) -1 else height / 2) }
        }
        if (radius >= 0) GroupSlider(Pos.Single, Icons.Rounded.RoundedCorner, tr("Corner radius"), radius.toFloat(), if (card) 0f..60f else 0f..45f, "$radius dp", color = Tile.Purple) {
            v -> SettingsRepo.update { if (card) copy(expandedCornerRadius = v.roundToInt()) else copy(cornerRadius = v.roundToInt()) }
        }
        if (s.notch) {
            GroupSlider(Pos.Single, Icons.Rounded.RoundedCorner, tr("Notch top corners"), s.notchTopRadius.toFloat(), 0f..30f, "${s.notchTopRadius} dp", color = Tile.Teal) {
                v -> SettingsRepo.update { copy(notchTopRadius = v.roundToInt()) }
            }
        }
    }
}

/** «Раскрытие острова»: как остров раскрывается, насколько пружинит и сколько видно события. */
@Composable
fun AnimScreen(onBack: () -> Unit) {
    val s by SettingsRepo.state.collectAsState()
    val workInProgress = tr("Work in progress")
    var styleDialog by remember { mutableStateOf(false) }
    var previewOpen by remember { mutableStateOf(false) }
    LaunchedEffect(s.expandStyle, s.durationPercent, s.elasticity, s.liquidExpand, s.reduceEffects) {
        previewOpen = false
        kotlinx.coroutines.delay(500)
        previewOpen = true
    }

    Page(tr("Island expansion"), onBack, action = {
        Text(tr("Reset"), color = Ui.Sub, fontSize = 16.sp, modifier = Modifier.clickable { SettingsRepo.resetAnimations() })
    }, preview = {
        SettingsPreview(previewOpen, onExpand = { previewOpen = !previewOpen }, previewPlacement = true)
    }) {
        SectionHeader(tr("Placement"))
        GroupToggle(Pos.Single, Icons.Rounded.Height, tr("Cards below the status bar"),
            tr("Move wide cards below the cutout in portrait"),
            s.expandBelowStatusBar, color = Tile.Blue) { SettingsRepo.update { copy(expandBelowStatusBar = it) } }
        SectionHeader(tr("Motion"))
        Group {
            GroupItem(Pos.First, Icons.Rounded.Animation, tr("Expansion style"), s.expandStyle.title, color = Tile.Purple,
                badge = workInProgress.takeIf { s.expandStyle == ExpandStyle.SOFT }, newFeatures = NewFeature.expansion,
                onClick = { styleDialog = true })
            GroupSlider(
                Pos.Middle, Icons.Rounded.Speed, tr("Duration"),
                value = s.durationPercent.toFloat(), range = 0f..100f, label = "${s.durationPercent}%", color = Tile.Indigo,
            ) { v -> SettingsRepo.update { copy(durationPercent = v.toInt()) } }
            ElasticityItem(Pos.Middle, s, Tile.Teal)
            GroupToggle(Pos.Middle, Icons.Rounded.BubbleChart, tr("Liquid expansion"),
                tr("Content grows with the island"), s.liquidExpand, color = Tile.Indigo) {
                v -> SettingsRepo.update { copy(liquidExpand = v) }
            }
            GroupToggle(Pos.Last, Icons.Rounded.BlurOn, tr("Reduce effects"),
                tr("Can help on less powerful devices"),
                s.reduceEffects, color = Tile.Gray) { v -> SettingsRepo.update { copy(reduceEffects = v) } }
        }
    }

    if (styleDialog) {
        ChoiceDialog(tr("Expansion style"), ExpandStyle.entries, s.expandStyle, { it.title },
            { v -> SettingsRepo.update { copy(expandStyle = v) } },
            optionFeature = { style ->
                when (style) {
                    ExpandStyle.SOFT -> NewFeature.SOFT_EXPANSION
                    ExpandStyle.HYPEROS -> NewFeature.HYPEROS_EXPANSION
                    else -> null
                }
            },
            optionBadge = { style -> workInProgress.takeIf { style == ExpandStyle.SOFT } },
        ) { styleDialog = false }
    }
}

/** Что включено в «Эффектах» — подпись пункта. */
private fun effectsSummary(s: IslandSettings): String {
    if (s.reduceEffects) return tr("Off: Reduce effects is on")
    val on = listOfNotNull(
        tr("blur").takeIf { s.fxBlur },
        tr("equalizer").takeIf { s.fxEqualizer },
        tr("glow").takeIf { s.fxGlow },
        tr("payment waves").takeIf { s.fxPay },
        tr("shake").takeIf { s.fxShake },
    )
    return if (on.isEmpty()) tr("All off") else on.joinToString(", ").replaceFirstChar { it.uppercase() }
}

/** «Эффекты»: каждый живой эффект острова включается и выключается отдельно. */
@Composable
fun EffectsScreen(onBack: () -> Unit) {
    val s by SettingsRepo.state.collectAsState()
    var rateDialog by remember { mutableStateOf(false) }
    Page(tr("Effects"), onBack, action = {
        Text(tr("Reset"), color = Ui.Sub, fontSize = 16.sp, modifier = Modifier.clickable { SettingsRepo.resetEffects() })
    }, preview = { SettingsPreview(scene = PreviewScene.MUSIC) }) {
        if (s.reduceEffects) {
            Text(
                tr("Reduce effects is on in Island expansion — while it's on, there are no effects"),
                color = readableAccent(Tints.Orange), fontSize = 14.sp, modifier = Modifier.padding(horizontal = 8.dp),
            )
        }

        SectionHeader(tr("Motion"))
        Group {
            GroupToggle(Pos.First, Icons.Rounded.BlurCircular, tr("Blur on change"),
                tr("The island's content flows with a blur, like on iPhone (Android 12+)"),
                s.fxBlur, color = Tile.Blue) { v -> SettingsRepo.update { copy(fxBlur = v) } }
            GroupToggle(Pos.Middle, Icons.Rounded.GraphicEq, tr("Live equalizer"),
                tr("The music and call bars dance. Off — they stand still, which saves power"),
                s.fxEqualizer, color = Tile.Pink) { v -> SettingsRepo.update { copy(fxEqualizer = v) } }
            // Раскрытие и смена содержимого всегда идут с частотой экрана — это только для того, что движется постоянно
            GroupItem(Pos.Middle, Icons.Rounded.Speed, tr("Equalizer frame rate"),
                trf("{0}. Also the glowing dot of the flashlight and navigation", s.fxRate.title,
                ),
                color = Tile.Indigo, onClick = { rateDialog = true })
            GroupToggle(Pos.Last, Icons.Rounded.NotificationsActive, tr("Shake"),
                tr("The capsule shakes when the ring mode changes, and a ringing timer's bell swings"),
                s.fxShake, color = Tile.Orange) { v -> SettingsRepo.update { copy(fxShake = v) } }
        }

        ArtworkGlowSettings(s)

        SectionHeader(tr("System effects"))
        Group {
            GroupToggle(Pos.First, Icons.Rounded.Contactless, tr("Payment waves"),
                tr("NFC waves and a flash on successful payment"),
                s.fxPay, color = Tile.Teal) { v -> SettingsRepo.update { copy(fxPay = v) } }
            GroupToggle(Pos.Last, Icons.Rounded.BatterySaver, tr("Battery saving"),
                tr("Disables live effects in Android's battery saver mode"),
                s.batterySaver, color = Tile.Green) { v -> SettingsRepo.update { copy(batterySaver = v) } }
        }
    }

    if (rateDialog) {
        ChoiceDialog(tr("Equalizer frame rate"), FxRate.entries, s.fxRate, { it.title },
            { v -> SettingsRepo.update { copy(fxRate = v) } }) { rateDialog = false }
    }
}

private enum class GlowColorMode {
    ARTWORK, AMBIENT, CUSTOM;

    val title: String get() = when (this) {
        ARTWORK -> tr("Artwork color")
        AMBIENT -> tr("Ambient glow")
        CUSTOM -> tr("Custom color")
    }
}

@Composable
private fun ArtworkGlowSettings(s: IslandSettings) {
    var showDetails by rememberSaveable { mutableStateOf(false) }
    var pickColorMode by rememberSaveable { mutableStateOf(false) }
    val chevron by animateFloatAsState(
        if (showDetails) 180f else 0f, if (s.reduceEffects) snap() else tween(220), label = "glow details",
    )
    val colorTitle = tr("Glow color")
    val colorMode = when {
        s.glowCustomColor -> GlowColorMode.CUSTOM
        s.glowAmbient -> GlowColorMode.AMBIENT
        else -> GlowColorMode.ARTWORK
    }
    SectionHeader(tr("Glow"))
    Group {
        GroupToggle(if (s.fxGlow) Pos.First else Pos.Single, Icons.Rounded.Flare,
            tr("Artwork glow"), tr("A halo around the island during playback"),
            s.fxGlow, color = Tile.Purple) { value -> SettingsRepo.update { copy(fxGlow = value) } }
        SettingsDisclosure(s.fxGlow, s.reduceEffects) {
            GroupItem(Pos.Middle, Icons.Rounded.Palette, colorTitle, colorMode.title, color = Tile.Purple,
                onClick = { pickColorMode = true }) { Arrow() }
            SettingsDisclosure(colorMode == GlowColorMode.CUSTOM, s.reduceEffects) {
                Swatches(listOf(0xFFBF5AF2, 0xFF0A84FF, 0xFF30D158, 0xFFFF9F0A, 0xFFFF375F, 0xFFFFFFFF), s.glowColor) { value ->
                    SettingsRepo.update { copy(glowColor = value) }
                }
            }
            GroupSlider(Pos.Middle, Icons.Rounded.Opacity, tr("Intensity"), s.glowStrength.toFloat(), 0f..100f,
                "${s.glowStrength}%", color = Tile.Purple) { SettingsRepo.update { copy(glowStrength = it.toInt()) } }
            GroupItem(if (showDetails) Pos.Middle else Pos.Last, Icons.Rounded.AutoAwesome,
                tr("Advanced settings"), color = Tile.Indigo, onClick = { showDetails = !showDetails }) {
                Icon(Icons.Rounded.ExpandMore,
                    contentDescription = if (showDetails) tr("Collapse") else tr("Expand"),
                    tint = Ui.Sub, modifier = Modifier.graphicsLayer { rotationZ = chevron })
            }
            SettingsDisclosure(showDetails, s.reduceEffects) {
                GroupSlider(Pos.Middle, Icons.Rounded.WidthNormal, tr("Spread"), s.glowSpread.toFloat(), 0f..32f,
                    "${s.glowSpread} dp", color = Tile.Purple) { SettingsRepo.update { copy(glowSpread = it.toInt()) } }
                GroupSlider(Pos.Middle, Icons.Rounded.BlurOn, tr("Softness"), s.glowSoftness.toFloat(), 0f..100f,
                    "${s.glowSoftness}%", color = Tile.Purple) { SettingsRepo.update { copy(glowSoftness = it.toInt()) } }
                GroupToggle(Pos.Middle, Icons.Rounded.Waves, tr("Pulse"),
                    null, s.glowPulse, color = Tile.Purple) { SettingsRepo.update { copy(glowPulse = it) } }
                GroupToggle(Pos.Last, Icons.Rounded.Flare, tr("Brightness balance"),
                    tr("Dims bright glow and border colors"),
                    s.glowBalance, color = Tile.Purple) { SettingsRepo.update { copy(glowBalance = it) } }
            }
        }
    }
    if (pickColorMode && s.fxGlow) ChoiceDialog(colorTitle, GlowColorMode.entries, colorMode, { it.title }, { mode ->
        SettingsRepo.update { copy(glowCustomColor = mode == GlowColorMode.CUSTOM, glowAmbient = mode == GlowColorMode.AMBIENT) }
    }) { pickColorMode = false }
}

/** Название шрифта острова для подписи: у своего — имя файла. */
private fun fontTitle(s: IslandSettings): String =
    if (s.islandFont == IslandFont.CUSTOM && s.customFontName.isNotEmpty()) s.customFontName else s.islandFont.title

/** Толщина текста острова: −1 тоньше, 0 обычная, 1 и 2 — жирнее. */
private fun weightTitle(shift: Int): String = when (shift) {
    -1 -> tr("Lighter")
    1 -> tr("Bolder")
    2 -> tr("Boldest")
    else -> tr("Regular weight")
}

/**
 * «Шрифт острова»: Inter (как на iPhone), шрифт телефона или свой файл .ttf/.otf, и толщина текста.
 * Свой шрифт копируется в личную папку приложения; если файл не читается как шрифт, остаётся прежний.
 */
@Composable
fun FontScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val s by SettingsRepo.state.collectAsState()
    LaunchedEffect(s) { IslandType.apply(context, s) }
    val scope = rememberCoroutineScope()
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val picked = withContext(Dispatchers.IO) { copyFont(context, uri) }
            if (picked == null) {
                Toast.makeText(context, tr("This file can't be read as a font"), Toast.LENGTH_LONG).show()
            } else {
                val old = SettingsRepo.current.customFontFile
                SettingsRepo.update { copy(islandFont = IslandFont.CUSTOM, customFontName = picked.first, customFontFile = picked.second) }
                // Прежний свой шрифт больше не нужен
                if (old.isNotEmpty() && old != picked.second) withContext(Dispatchers.IO) { File(IslandType.fontsDir(context), old).delete() }
            }
        }
    }

    Page(tr("Island font"), onBack, preview = { SettingsPreview(card = true, scene = PreviewScene.MESSAGE) }) {
        SectionHeader(tr("Font"))
        Group {
            IslandFont.entries.forEachIndexed { i, f ->
                val chosen = s.islandFont == f
                GroupItem(
                    posOf(i, IslandFont.entries.size), Icons.Rounded.FontDownload,
                    if (f == IslandFont.CUSTOM && s.customFontName.isNotEmpty()) "${f.title}: ${s.customFontName}" else f.title,
                    when (f) {
                        IslandFont.INTER -> tr("Close to the iPhone font")
                        IslandFont.SYSTEM -> tr("The one chosen in your phone's settings")
                        IslandFont.CUSTOM -> tr("A .ttf or .otf file from your phone")
                    },
                    color = if (chosen) Tile.Pink else Tile.Gray,
                    onClick = {
                        when {
                            f != IslandFont.CUSTOM -> SettingsRepo.update { copy(islandFont = f) }
                            // Свой шрифт уже выбирали — нажатие ещё раз даёт выбрать другой файл
                            s.customFontFile.isEmpty() || chosen -> picker.launch(arrayOf("font/*", "application/*"))
                            else -> SettingsRepo.update { copy(islandFont = f) }
                        }
                    },
                ) { if (chosen) Icon(Icons.Rounded.Check, null, tint = Ui.Primary) }
            }
        }
        SectionHeader(tr("Weight"))
        Group {
            listOf(-1, 0, 1, 2).forEachIndexed { i, w ->
                GroupItem(posOf(i, 4), Icons.Rounded.FormatBold, weightTitle(w),
                    color = if (s.fontWeightShift == w) Tile.Indigo else Tile.Gray,
                    onClick = { SettingsRepo.update { copy(fontWeightShift = w) } },
                ) { if (s.fontWeightShift == w) Icon(Icons.Rounded.Check, null, tint = Ui.Primary) }
            }
        }
    }
}

/**
 * Копия выбранного файла шрифта в личной папке: (название для настроек, имя файла) или null, если это не шрифт.
 * Больше 30 МБ не копируем — шрифтов такого размера не бывает.
 */
private fun copyFont(context: Context, uri: Uri): Pair<String, String>? {
    val name = runCatching {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) c.getString(0) else null
        }
    }.getOrNull()?.substringBeforeLast('.')?.take(40)?.ifBlank { null } ?: tr("Custom font")
    val dir = IslandType.fontsDir(context).apply { mkdirs() }
    val file = File(dir, "font_${System.currentTimeMillis()}")
    val ok = runCatching {
        context.contentResolver.openInputStream(uri)?.use { input ->
            file.outputStream().use { out ->
                val buf = ByteArray(64 * 1024)
                var total = 0L
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    total += n
                    if (total > 30L * 1024 * 1024) return@runCatching false
                    out.write(buf, 0, n)
                }
            }
            true
        } ?: false
    }.getOrDefault(false)
    if (!ok || !IslandType.isFont(file)) {
        file.delete()
        return null
    }
    return name to file.name
}
