package com.colibry.desktop.ui.screens

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

@Composable
fun HelpFeedbackScreen() {
    Column(modifier = Modifier.fillMaxSize().padding(16.dp).verticalScroll(rememberScrollState())) {
        Text("Desktop - Help & Feedback", style = MaterialTheme.typography.headlineSmall, color = Color.White)
        Spacer(Modifier.height(16.dp))
        Section("Getting Started", listOf(
            "Connect an external display" to "Connect a compatible USB-C display or supported wireless display in Android settings. Select an available display in Desktop, choose Mirror screen and confirm Android's system picker. Chromecast discovery alone does not provide a display connection.",
            "Single-App Cast" to "Choosing Single App in the Android 14 picker mirrors only that app. Your phone remains free for other tasks. Works for any installed app.",
            "Stop Mirroring" to "Tap Stop or swipe away the ongoing notification. VirtualDisplay and MediaProjection are released."
        ))
        Section("Features & Tips", listOf(
            "Auto Resolution & Aspect" to "ResolutionProbe reads getRealMetrics() + Display.Mode. Aspect 16:9 / 21:9 is shown per target. Capture is scaled to native mode.",
            "Adaptive <100ms / >300ms" to "Latency EWMA downshifts Native -> 720p -> 480p above 300ms and upshifts when stable <80ms for 10s. Monitor in status card.",
            "Audio Mirroring" to "AudioPlaybackCapture captures USAGE_MEDIA/GAME. Mixed to AAC for Cast; direct-routed for Wireless Display.",
            "Chromecast vs Wireless Display" to "Chromecast uses Cast SDK sender -> Custom Receiver; Wireless Display uses MediaRouter + Presentation. Both appear in one list."
        ))
        Section("Troubleshooting", listOf(
            "No target found" to "Ensure TV has Cast / Wireless Display enabled and same Wi-Fi. For Miracast: Settings > Connected devices > Cast > Enable wireless display.",
            "Black screen on Netflix" to "FLAG_SECURE DRM apps cannot be captured - expected platform limit.",
            "High latency / stutter" to "Adaptive will downscale. Move closer to router, use 5GHz, close heavy apps. Try 720p manually.",
            "Cast not pairing" to "Check Play Services updated, NEARBY_WIFI_DEVICES granted, Chromecast on same subnet."
        ))
        Section("Contact Us", listOf(
        "Send Feedback" to "mailto:support@zenith.app?subject=[Desktop] Feedback",
            "Report a Bug" to "Include target model, resolution, steps, and latency shown.",
            "Request Feature" to "Custom receiver URL, bitrate control, etc - mail us."
        ))
    }
}

@Composable
private fun Section(title: String, items: List<Pair<String,String>>) {
    Text(title, style = MaterialTheme.typography.titleMedium, color = Color(0xFF00E5FF))
    Spacer(Modifier.height(8.dp))
    items.forEach { (t,b) ->
        Text(t, color = Color.White, style = MaterialTheme.typography.titleSmall)
        Text(b, color = Color.White.copy(0.7f), style = MaterialTheme.typography.bodySmall)
        Spacer(Modifier.height(8.dp))
    }
    Spacer(Modifier.height(12.dp))
}
