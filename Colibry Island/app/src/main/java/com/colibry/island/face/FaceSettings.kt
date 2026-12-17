package com.colibry.island.face

import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.AlertDialog
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import com.colibry.island.core.IslandBus
import com.colibry.island.core.tr
import com.colibry.island.data.SettingsRepo
import com.colibry.island.ui.*
import com.colibry.island.ui.screens.SettingsHint
import kotlinx.coroutines.delay
import rikka.shizuku.Shizuku

/** Permission requests are explicit user actions, never a side-effect of opening settings. */
@Composable
fun FaceSettings(enabled: Boolean, onEnabled: (Boolean) -> Unit) {
    val context=LocalContext.current
    val runtime by FaceUnlockState.availability.collectAsState()
    val service by IslandBus.serviceRunning.collectAsState()
    val revision by FaceUnlockState.revision.collectAsState()
    val settings by SettingsRepo.state.collectAsState()
    val powerSave by IslandBus.powerSave.collectAsState()
    var requestFailed by remember { mutableStateOf(false) }
    var example by remember { mutableIntStateOf(0) }
    var demo by remember { mutableStateOf(FacePhase.HIDDEN) }
    DisposableEffect(Unit) {
        val received=Shizuku.OnBinderReceivedListener { FaceUnlockState.refresh() }
        val dead=Shizuku.OnBinderDeadListener { FaceUnlockState.refresh() }
        val result=Shizuku.OnRequestPermissionResultListener { _, _ -> FaceUnlockState.refresh() }
        Shizuku.addBinderReceivedListenerSticky(received); Shizuku.addBinderDeadListener(dead)
        Shizuku.addRequestPermissionResultListener(result)
        onDispose { Shizuku.removeBinderReceivedListener(received); Shizuku.removeBinderDeadListener(dead); Shizuku.removeRequestPermissionResultListener(result) }
    }
    val access=remember(revision,runtime,service,enabled) { if(enabled) FaceUnlockState.access() else FaceAvailability.OFF }
    val status=when {
        !enabled -> tr("Off")
        !service -> tr("Turn on the island on Home")
        access == FaceAvailability.SHIZUKU_STOPPED -> tr("Install and start Shizuku")
        access == FaceAvailability.PERMISSION_NEEDED -> tr("Shizuku permission required")
        access == FaceAvailability.BACKEND_UNSUPPORTED -> tr("Requires Shizuku 13+ with the ADB backend")
        runtime == FaceAvailability.PAUSED -> tr("Paused while the screen is off")
        runtime == FaceAvailability.EVENTS_SEEN -> tr("Face events detected. Test face, PIN and fingerprint unlock")
        runtime == FaceAvailability.CONNECTION_FAILED -> tr("Shizuku connection failed. Restart Shizuku and tap Check.")
        runtime == FaceAvailability.SOURCE_UNAVAILABLE -> tr("Shizuku is connected, but the system event stream is unavailable.")
        runtime == FaceAvailability.WAITING_FOR_EVENTS -> tr("Source connected. Turn off the screen and unlock with your face to check compatibility.")
        else -> tr("Connecting to the event source…")
    }
    SectionHeader(tr("Face recognition"))
    GroupToggle(Pos.Single,Icons.Rounded.Face,tr("Face ID · face only"),
        tr("Animation for verified face unlock. Requires Shizuku"), enabled,color=Tile.Indigo) { onEnabled(it) }
    SettingsHint(status)
    if (enabled) {
        SettingsHint(tr("Set up Shizuku separately; it usually needs restarting after a reboot. Unknown unlock methods show no effect. The general Device unlock banner is suppressed in this mode."))
        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(4.dp)) {
            TextButton(onClick={
                requestFailed=false
                if (access == FaceAvailability.PERMISSION_NEEDED) {
                    runCatching { Shizuku.requestPermission(7461) }.onFailure { requestFailed=true }
                } else FaceUnlockState.reconnect()
            }) { Text(if(access == FaceAvailability.PERMISSION_NEEDED) tr("Allow access") else tr("Check")) }
        }
        if(requestFailed) SettingsHint(tr("Could not request access. Check that Shizuku is running."))
    }
    TextButton(onClick={example++},modifier=Modifier.testTag("face-preview")) { Text(tr("Preview animation")) }
    LaunchedEffect(example) {
        if(example==0) return@LaunchedEffect
        demo=FacePhase.SCANNING; delay(1_400); demo=FacePhase.SUCCESS; delay(1_200); demo=FacePhase.HIDDEN
    }
    fun closeExample() { example=0; demo=FacePhase.HIDDEN }
    if(demo!=FacePhase.HIDDEN) AlertDialog(
        onDismissRequest=::closeExample,
        title={ Text(tr("Preview animation")) },
        text={ Row(Modifier.fillMaxWidth().testTag("face-demo"),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            FaceUnlockCard(demo,settings.forPowerSave(powerSave).reduceEffects)
            Text(tr("Preview, not an actual face scan"),color=Ui.Sub,modifier=Modifier.weight(1f))
        } },
        confirmButton={ TextButton(onClick=::closeExample) { Text(tr("Close")) } },
    )
}
