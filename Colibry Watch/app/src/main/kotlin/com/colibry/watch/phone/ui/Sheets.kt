package com.colibry.watch.phone.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.colibry.watch.phone.data.WatchDevice
import com.colibry.watch.phone.BuildConfig
import com.colibry.watch.phone.data.WatchStatus
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.FaceCategory
import com.colibry.watch.shared.WatchFaceId

private val sheetShape = RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FaceSheet(
    face: WatchFaceId,
    suite: SuiteTheme,
    device: WatchDevice?,
    status: WatchStatus?,
    note: String?,
    batteryPercent: Int,
    pushing: Boolean,
    livePreviews: Boolean,
    reduceMotion: Boolean,
    onDismiss: () -> Unit,
    onSend: () -> Unit,
    onSave: () -> Unit,
    onTheme: (SuiteTheme) -> Unit,
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val ready = device?.hasApp == true
    val ambient = remember(face) { mutableStateOf(false) }
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = Color(LocalSuiteTheme.current.backgroundCard),
        contentColor = Color.White,
        shape = sheetShape,
        dragHandle = { SheetGrabber() },
    ) {
        Column(
            Modifier
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 24.dp)
                .padding(bottom = 30.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            FacePreview(
                face = face,
                suite = suite,
                batteryPercent = batteryPercent,
                modifier = Modifier.size(224.dp),
                live = livePreviews,
                reduceMotion = reduceMotion,
                ambient = ambient.value,
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                CapsuleChip("Active", selected = !ambient.value) { ambient.value = false }
                CapsuleChip("Always on", selected = ambient.value) { ambient.value = true }
            }
            Spacer(Modifier.height(18.dp))
            Text(face.title, style = MaterialTheme.typography.headlineMedium, textAlign = TextAlign.Center)
            Spacer(Modifier.height(6.dp))
            Text(
                face.tagline,
                style = MaterialTheme.typography.bodyMedium,
                color = Color.White.copy(alpha = 0.55f),
                textAlign = TextAlign.Center,
            )
            if (face.category == FaceCategory.DATA) {
                Spacer(Modifier.height(8.dp))
                Text(
                    "Sample readings. Your watch supplies live data when available." +
                        if (face.hasVo2Slot) " In the watch face editor, choose a VO₂ max complication from a compatible health app." else "",
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.White.copy(alpha = 0.78f),
                    textAlign = TextAlign.Center,
                )
            }
            Spacer(Modifier.height(12.dp))
            if (ambient.value) Text("Dim clock and date only. Motion stops when the display sleeps.",
                style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center)
            Spacer(Modifier.height(22.dp))
            SectionLabel("Face theme · ${suite.name}", Modifier.fillMaxWidth())
            Spacer(Modifier.height(10.dp))
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                SuiteTheme.all.forEach { theme ->
                    ThemeDot(theme, selected = theme.id == suite.id, modifier = Modifier.weight(1f)) { onTheme(theme) }
                }
            }
            Spacer(Modifier.height(22.dp))
            PrimaryPill(
                text = if (ready) "Send to ${device.name}" else "Watch not ready",
                icon = Icons.AutoMirrored.Rounded.Send,
                enabled = ready,
                loading = pushing,
                onClick = onSend,
            )
            Spacer(Modifier.height(10.dp))
            Text(
                note ?: if (status?.face == face && status.theme == suite) "This style is installed." else
                    "On watch: ${status?.face?.title ?: "nothing yet"}",
                style = MaterialTheme.typography.bodySmall,
                color = Color.White.copy(alpha = 0.78f),
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(4.dp))
            TextButton(onClick = onSave) {
                Text(
                    "Save face APK for sideloading",
                    color = Color.White.copy(alpha = 0.60f),
                    style = MaterialTheme.typography.bodySmall,
                )
            }
        }
    }
}

@Composable
private fun ThemeDot(theme: SuiteTheme, selected: Boolean, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(
        modifier
            .clip(RoundedCornerShape(16.dp))
            .background(if (selected) Color.White.copy(alpha = 0.10f) else Color.Transparent)
            .border(
                1.dp,
                if (selected) Color(theme.secondary).copy(alpha = 0.65f) else Color.White.copy(alpha = 0.08f),
                RoundedCornerShape(16.dp),
            )
            .clickable(onClick = onClick)
            .padding(vertical = 9.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            Modifier
                .size(30.dp)
                .clip(CircleShape)
                .background(
                    Brush.sweepGradient(
                        listOf(Color(theme.primary), Color(theme.secondary), Color(theme.tertiary), Color(theme.primary)),
                    ),
                ),
        )
        Spacer(Modifier.height(5.dp))
        Text(
            theme.name.substringBefore(' '),
            style = MaterialTheme.typography.labelSmall,
            color = Color.White.copy(alpha = if (selected) 1f else 0.70f),
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ThemeSheet(
    suite: SuiteTheme,
    onSelect: (SuiteTheme) -> Unit,
    onDismiss: () -> Unit,
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = Color(suite.backgroundCard),
        contentColor = Color.White,
        shape = sheetShape,
        dragHandle = { SheetGrabber() },
    ) {
        Column(Modifier.padding(horizontal = 24.dp).padding(bottom = 32.dp)) {
            SectionLabel("Appearance")
            Spacer(Modifier.height(8.dp))
            Text("App theme", style = MaterialTheme.typography.headlineMedium)
            Text("Each watch face keeps its own colors.", style = MaterialTheme.typography.bodyMedium)
            Spacer(Modifier.height(16.dp))
            SuiteTheme.all.forEach { theme ->
                val selected = theme.id == suite.id
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (selected) Color.White.copy(alpha = 0.08f) else Color.Transparent)
                        .clickable { onSelect(theme) }
                        .padding(horizontal = 12.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        Modifier
                            .size(38.dp)
                            .clip(CircleShape)
                            .background(
                                Brush.sweepGradient(
                                    listOf(Color(theme.primary), Color(theme.secondary), Color(theme.tertiary), Color(theme.primary)),
                                ),
                            ),
                    )
                    Spacer(Modifier.width(14.dp))
                    Column(Modifier.weight(1f)) {
                        Text(theme.name, style = MaterialTheme.typography.titleMedium)
                        Text(
                            "dark glass · three accents",
                            style = MaterialTheme.typography.bodySmall,
                            color = Color.White.copy(alpha = 0.70f),
                        )
                    }
                    if (selected) Icon(Icons.Rounded.Check, null, tint = Color(theme.secondary))
                }
            }
            Spacer(Modifier.height(8.dp))
            Text(
                "The watch renders the same theme when you send a face.",
                style = MaterialTheme.typography.bodySmall,
                color = Color.White.copy(alpha = 0.70f),
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsSheet(
    suite: SuiteTheme,
    autoPush: Boolean,
    livePreviews: Boolean,
    reduceMotion: Boolean,
    onAutoPush: (Boolean) -> Unit,
    onLivePreviews: (Boolean) -> Unit,
    onReduceMotion: (Boolean) -> Unit,
    onDismiss: () -> Unit,
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = Color(suite.backgroundCard),
        contentColor = Color.White,
        shape = sheetShape,
        dragHandle = { SheetGrabber() },
    ) {
        Column(Modifier.padding(horizontal = 24.dp).padding(bottom = 32.dp)) {
            SectionLabel("Preferences")
            Spacer(Modifier.height(8.dp))
            Text("Settings", style = MaterialTheme.typography.headlineMedium)
            Spacer(Modifier.height(18.dp))
            SettingRow(
                title = "Auto-send after choosing",
                detail = "Send a face when you open it or choose its colors.",
                checked = autoPush,
                accent = suite,
                onChange = onAutoPush,
            )
            SettingRow(
                title = "Live previews",
                detail = "Animate the faces on this screen.",
                checked = livePreviews,
                accent = suite,
                onChange = onLivePreviews,
            )
            SettingRow(
                title = "Reduce motion",
                detail = "Freeze animations and keep faces static.",
                checked = reduceMotion,
                accent = suite,
                onChange = onReduceMotion,
            )
            Spacer(Modifier.height(14.dp))
            HorizontalDivider(color = Color.White.copy(alpha = 0.08f))
            Spacer(Modifier.height(18.dp))
            Text("COLIBRY WATCH · ${BuildConfig.VERSION_NAME}", style = MaterialTheme.typography.labelSmall,
                color = Color.White.copy(alpha = 0.70f))
            Spacer(Modifier.height(6.dp))
            Text(
                "Phone companion and Wear OS watch face. Install the wear APK on the watch, open it once, then send faces from here.",
                style = MaterialTheme.typography.bodySmall,
                color = Color.White.copy(alpha = 0.70f),
            )
        }
    }
}

@Composable
private fun SettingRow(
    title: String,
    detail: String,
    checked: Boolean,
    accent: SuiteTheme,
    onChange: (Boolean) -> Unit,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .padding(vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.titleMedium)
            Text(
                detail,
                style = MaterialTheme.typography.bodySmall,
                color = Color.White.copy(alpha = 0.70f),
            )
        }
        Spacer(Modifier.width(12.dp))
        Switch(
            checked = checked,
            onCheckedChange = onChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = Color(accent.secondary),
                checkedTrackColor = Color(accent.secondary).copy(alpha = 0.30f),
                uncheckedThumbColor = Color.White.copy(alpha = 0.60f),
                uncheckedTrackColor = Color.White.copy(alpha = 0.12f),
            ),
        )
    }
}
