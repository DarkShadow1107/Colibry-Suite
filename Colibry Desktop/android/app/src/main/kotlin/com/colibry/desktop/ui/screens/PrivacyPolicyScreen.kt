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
fun PrivacyPolicyScreen() {
    Column(Modifier.fillMaxSize().padding(16.dp).verticalScroll(rememberScrollState())) {
        Text("Privacy Policy - Desktop", style = MaterialTheme.typography.headlineSmall, color = Color.White)
        Text("Effective Aug 8, 2026 • Rev 2026.08", color = Color.White.copy(0.6f))
        Spacer(Modifier.height(12.dp))
        Text("Overview: Desktop uses the display connection provided by Android. No Colibry cloud upload.", color = Color.White.copy(0.8f))
        Spacer(Modifier.height(8.dp))
        Bullet("Local data", "Target list, selected resolution, pause state - kept in memory only. No persistent caching of screen content.")
        Bullet("Permissions", "MediaProjection (screen), RECORD_AUDIO (audio capture), NEARBY_WIFI_DEVICES (Cast discovery), POST_NOTIFICATIONS (foreground).")
        Bullet("Network", "Google Cast Framework contacts local Cast devices via mDNS; Miracast via Wifi P2P. No analytics. Receiver is default media receiver unless custom.")
        Bullet("Your choices", "Deny permissions to limit features, Stop to release projection, uninstall to clear data. No backup of mirrored pixels.")
    }
}

@Composable private fun Bullet(t:String,b:String){ Text(t, color=Color.White); Text(b, color=Color.White.copy(0.7f)); Spacer(Modifier.height(6.dp)) }
