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
fun TermsOfUseScreen() {
    Column(Modifier.fillMaxSize().padding(16.dp).verticalScroll(rememberScrollState())) {
        Text("Terms of Use - Desktop", style = MaterialTheme.typography.headlineSmall, color = Color.White)
        Text("Effective Aug 8, 2026 • Rev 2026.08", color = Color.White.copy(0.6f))
        Spacer(Modifier.height(12.dp))
        Section("Local Wireless Mirroring", "You control which display to connect to. Ensure you have rights to show the mirrored content on the target.")
        Section("DRM & Secure Content", "Apps marking FLAG_SECURE (e.g., Netflix) will appear black - platform restriction, not a bug.")
        Section("Latency & Quality", "No guarantee of <100ms on all networks/hardware. Adaptive downscaling is best-effort. No warranty for presentation-critical use.")
        Section("Single-App Scope", "System picker limits capture to user-chosen app on Android 14+. We do not bypass OS restrictions.")
    }
}

@Composable private fun Section(t:String,b:String){ Text(t, color=Color.White, style=MaterialTheme.typography.titleSmall); Text(b, color=Color.White.copy(0.7f)); Spacer(Modifier.height(8.dp)) }
