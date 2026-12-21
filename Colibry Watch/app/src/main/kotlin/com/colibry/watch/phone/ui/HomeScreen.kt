package com.colibry.watch.phone.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Watch
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.colibry.watch.phone.BuildConfig
import com.colibry.watch.phone.data.WatchDevice
import com.colibry.watch.phone.data.WatchStatus
import com.colibry.watch.shared.FaceCategory
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.WatchFaceId
import kotlinx.coroutines.delay

@Composable
fun HomeScreen(
    suite: SuiteTheme,
    themeFor: (WatchFaceId) -> SuiteTheme,
    device: WatchDevice?,
    deviceCount: Int,
    status: WatchStatus?,
    pushing: Boolean,
    note: String?,
    filter: FaceCategory?,
    livePreviews: Boolean,
    reduceMotion: Boolean,
    batteryPercent: Int,
    onFilter: (FaceCategory?) -> Unit,
    onFace: (WatchFaceId) -> Unit,
    onTheme: () -> Unit,
    onSettings: () -> Unit,
    onRefresh: () -> Unit,
    onPushCurrent: () -> Unit,
    onDismissNote: () -> Unit,
) {
    LaunchedEffect(note) {
        if (note != null) {
            delay(10_000)
            onDismissNote()
        }
    }
    val ready = device?.hasApp == true
    val currentFace = status?.face ?: WatchFaceId.TETRIS
    val selectedTheme = themeFor(currentFace)
    val installedTheme = status?.theme ?: selectedTheme
    val statusColor = when {
        !ready -> if (device != null) Color(0xFFFFB020) else Color.White.copy(alpha = 0.30f)
        else -> Color(0xFF35E08A)
    }
    val connectionText = when {
        device == null -> "Pair a watch in the Wear OS app"
        !ready -> "Watch found · open Watch on it once"
        status == null -> "Connected · waiting for the watch"
        else -> "On watch: ${status.face.title} · ${status.battery}%"
    }
    val faces = if (filter == null) WatchFaceId.all else WatchFaceId.all.filter { it.category == filter }

    val header: @Composable ColumnScope.() -> Unit = {
        Spacer(Modifier.height(16.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            ColibryMark(40.dp)
            Spacer(Modifier.width(11.dp))
            Column {
                Text("COLIBRY", style = MaterialTheme.typography.labelSmall, color = Color.White.copy(alpha = 0.55f))
                Text("Watch", style = MaterialTheme.typography.titleLarge)
            }
            Spacer(Modifier.weight(1f))
            RoundIcon(Icons.Rounded.Palette, "App theme", onTheme)
            Spacer(Modifier.width(8.dp))
            RoundIcon(Icons.Rounded.Settings, "Settings", onSettings)
        }

        Spacer(Modifier.height(30.dp))
        Text("Watch Faces", style = MaterialTheme.typography.headlineLarge)
        Spacer(Modifier.height(7.dp))
        Text(
            "${WatchFaceId.all.size} faces · ${SuiteTheme.all.size} themes. Health and activity previews use sample data.",
            style = MaterialTheme.typography.bodyMedium,
            color = Color.White.copy(alpha = 0.58f),
        )
        Spacer(Modifier.height(22.dp))

        GlassCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    Modifier
                        .size(46.dp)
                        .clip(CircleShape)
                        .background(
                            Brush.linearGradient(
                                listOf(Color(suite.primary).copy(alpha = 0.42f), Color(suite.secondary).copy(alpha = 0.20f)),
                            ),
                        )
                        .border(1.dp, Color.White.copy(alpha = 0.12f), CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Rounded.Watch, contentDescription = null, tint = Color.White, modifier = Modifier.size(23.dp))
                }
                Spacer(Modifier.width(13.dp))
                Column(Modifier.weight(1f)) {
                    Text(
                        device?.name ?: "No watch connected",
                        style = MaterialTheme.typography.titleMedium,
                    )
                    Spacer(Modifier.height(3.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Dot(statusColor, 7.dp)
                        Spacer(Modifier.width(6.dp))
                        Text(
                            connectionText,
                            style = MaterialTheme.typography.bodySmall,
                            color = Color.White.copy(alpha = 0.55f),
                        )
                    }
                }
                IconButton(onClick = onRefresh) {
                    Icon(Icons.Rounded.Refresh, contentDescription = "Refresh watches", tint = Color.White.copy(alpha = 0.72f))
                }
            }
            if (deviceCount > 1) {
                Spacer(Modifier.height(8.dp))
                Text(
                    "$deviceCount watches connected · using the first one",
                    style = MaterialTheme.typography.labelSmall,
                    color = Color.White.copy(alpha = 0.42f),
                )
            }
        }

        if (note != null) {
            Spacer(Modifier.height(10.dp))
            GlassCard(padding = androidx.compose.foundation.layout.PaddingValues(horizontal = 16.dp, vertical = 12.dp)) {
                Text(note, style = MaterialTheme.typography.bodySmall, color = Color.White.copy(alpha = 0.72f))
            }
        }

        Spacer(Modifier.height(26.dp))
        SectionLabel(if (status == null) "Preview" else "Installed on your watch")
        Spacer(Modifier.height(10.dp))
        GlassCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(currentFace.title, style = MaterialTheme.typography.headlineSmall)
                    Spacer(Modifier.height(5.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        ThemeSwatches(installedTheme, 8.dp, 4.dp)
                        Spacer(Modifier.width(8.dp))
                        Text(installedTheme.name, style = MaterialTheme.typography.bodySmall, color = Color.White.copy(alpha = 0.55f))
                    }
                    Spacer(Modifier.height(10.dp))
                    Text(
                        if (status != null) "Last sync ${relativeTime(status.sentAt)}" else "Nothing synced yet",
                        style = MaterialTheme.typography.labelSmall,
                        color = Color.White.copy(alpha = 0.70f),
                    )
                }
                FacePreview(
                    face = currentFace,
                    suite = installedTheme,
                    batteryPercent = batteryPercent,
                    modifier = Modifier.size(108.dp),
                    live = livePreviews,
                    reduceMotion = reduceMotion,
                )
            }
            Spacer(Modifier.height(15.dp))
            PrimaryPill(
                text = if (!ready) "Connect a watch to send" else if (installedTheme != selectedTheme)
                    "Apply ${selectedTheme.name}" else "Send to watch",
                icon = Icons.AutoMirrored.Rounded.Send,
                enabled = ready,
                loading = pushing,
                onClick = onPushCurrent,
            )
        }

        Spacer(Modifier.height(26.dp))
        Row(
            Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            CapsuleChip("All", filter == null) { onFilter(null) }
            FaceCategory.entries.forEach { category ->
                CapsuleChip(category.label, filter == category) { onFilter(category) }
            }
        }
        Spacer(Modifier.height(14.dp))
    }

    // Drop off-screen decoders and animation timers as the catalog scrolls.
    LazyColumn(Modifier.fillMaxSize().padding(horizontal = 22.dp)) {
        item("header") { Column(content = header) }
        items(faces.chunked(2), key = { it.first().key }) { pair ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                pair.forEach { face ->
                    FaceCard(
                        face = face,
                        suite = themeFor(face),
                        batteryPercent = batteryPercent,
                        onWatch = status?.face == face && status.theme == themeFor(face),
                        live = livePreviews,
                        reduceMotion = reduceMotion,
                        modifier = Modifier.weight(1f),
                        onClick = { onFace(face) },
                    )
                }
                if (pair.size == 1) Spacer(Modifier.weight(1f))
            }
            Spacer(Modifier.height(13.dp))
        }
        item("version") { VersionLabel() }
    }
}

@Composable
private fun VersionLabel() {
    Column {
        Spacer(Modifier.height(6.dp))
        Row(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.Center,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.width(14.dp).height(1.dp).background(Color.White.copy(alpha = 0.14f)))
            Text(
                "  Watch · ${BuildConfig.VERSION_NAME}  ",
                style = MaterialTheme.typography.labelSmall,
                color = Color.White.copy(alpha = 0.65f),
            )
            Box(Modifier.width(14.dp).height(1.dp).background(Color.White.copy(alpha = 0.14f)))
        }
        Spacer(Modifier.height(52.dp))
    }
}

@Composable
private fun FaceCard(
    face: WatchFaceId,
    suite: SuiteTheme,
    batteryPercent: Int,
    onWatch: Boolean,
    live: Boolean,
    reduceMotion: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    Column(
        modifier
            .clip(RoundedCornerShape(24.dp))
            .clickable(onClick = onClick),
    ) {
        Box(
            Modifier
                .fillMaxWidth()
                .aspectRatio(1f)
                .clip(RoundedCornerShape(24.dp))
                .background(
                    Brush.verticalGradient(
                        listOf(Color.White.copy(alpha = 0.075f), Color.White.copy(alpha = 0.025f)),
                    ),
                )
                .border(1.dp, Color.White.copy(alpha = 0.09f), RoundedCornerShape(24.dp)),
            contentAlignment = Alignment.Center,
        ) {
            FacePreview(
                face = face,
                suite = suite,
                batteryPercent = batteryPercent,
                modifier = Modifier
                    .fillMaxSize()
                    .padding(11.dp),
                live = live,
                reduceMotion = reduceMotion,
            )
            if (onWatch) {
                Box(
                    Modifier
                        .align(Alignment.TopStart)
                        .padding(10.dp)
                        .clip(CircleShape)
                        .background(Color(suite.primary))
                        .padding(horizontal = 8.dp, vertical = 4.dp),
                ) {
                    Text(
                        "ON WATCH",
                        fontSize = 8.sp,
                        style = MaterialTheme.typography.labelSmall,
                        color = Color(suite.onPrimary),
                    )
                }
            }
        }
        Spacer(Modifier.height(8.dp))
        Text(face.title, style = MaterialTheme.typography.titleMedium)
        Text(
            if (face.category == FaceCategory.DATA) "Health & data · Sample"
            else "${face.category.label}${if (face.animated) " · Animated" else " · Static"}",
            style = MaterialTheme.typography.bodySmall,
            color = Color.White.copy(alpha = 0.70f),
        )
    }
}

@Composable
private fun RoundIcon(icon: ImageVector, description: String, onClick: () -> Unit) {
    Box(
        Modifier
            .size(42.dp)
            .clip(CircleShape)
            .background(Color.White.copy(alpha = 0.06f))
            .border(1.dp, Color.White.copy(alpha = 0.10f), CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, contentDescription = description, tint = Color.White.copy(alpha = 0.82f), modifier = Modifier.size(19.dp))
    }
}

private fun relativeTime(timestamp: Long): String {
    if (timestamp <= 0) return "never"
    val seconds = ((System.currentTimeMillis() - timestamp) / 1000).coerceAtLeast(0)
    return when {
        seconds < 45 -> "just now"
        seconds < 3_600 -> "${seconds / 60} min ago"
        seconds < 86_400 -> "${seconds / 3_600} h ago"
        else -> "${seconds / 86_400} d ago"
    }
}
