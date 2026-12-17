package com.colibry.island.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import com.colibry.island.core.tr
import com.colibry.island.data.BriefClockStyle
import com.colibry.island.data.ContactShortcut
import com.colibry.island.data.ExtrasRepo
import com.colibry.island.ui.*

@Composable
fun ExtrasScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val s by ExtrasRepo.state.collectAsState()
    var pickApps by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var clockStyle by remember { mutableStateOf(false) }
    val stepPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        ExtrasRepo.update { copy(steps = granted) }
    }
    val contact = rememberLauncherForActivityResult(ActivityResultContracts.PickContact()) { uri ->
        if (uri != null && uri.scheme == "content" && uri.authority == "com.android.contacts") {
            val name = runCatching {
                context.contentResolver.query(uri, arrayOf("display_name"), null, null, null)?.use { c ->
                    if (c.moveToFirst()) c.getString(0) else null
                }
            }.getOrNull() ?: tr("Contact")
            ExtrasRepo.update { copy(contacts = (contacts.filter { it.uri != uri.toString() } + ContactShortcut(name, uri.toString())).takeLast(6)) }
        }
    }
    Page(tr("Extra controls"), onBack) {
        GroupToggle(Pos.Single, Icons.Rounded.Dashboard, tr("Brief"),
            tr("Clock and steps in the expanded island"),
            s.briefEnabled, color = Tile.Purple) { ExtrasRepo.update { copy(briefEnabled = it) } }
        if (s.briefEnabled) {
            GroupItem(Pos.Single, Icons.Rounded.Schedule, tr("Clock style"), s.briefClockStyle.title,
                color = Tile.Purple, onClick = { clockStyle = true })
            SettingsHint(tr("Steps and shortcuts stay hidden until you unlock your phone."))
        }
        GroupToggle(Pos.Single, Icons.Rounded.Tune, tr("Controls"),
            tr("Volume, brightness and call history in the expanded idle island"), s.controls, color = Tile.Indigo) {
            ExtrasRepo.update { copy(controls = it) }
        }
        if (!s.briefEnabled) GroupToggle(Pos.Single, Icons.Rounded.Schedule, tr("Analog clock"),
            tr("Clock face in the expanded idle island"), s.analogClock, color = Tile.Purple) { ExtrasRepo.update { copy(analogClock = it) } }
        GroupToggle(Pos.Single, Icons.Rounded.DirectionsWalk, tr("Step counter"),
            tr("Daily steps since enabling; requires a step sensor"), s.steps, color = Tile.Green) { enabled ->
            val sensor = context.getSystemService(android.hardware.SensorManager::class.java)?.getDefaultSensor(android.hardware.Sensor.TYPE_STEP_COUNTER)
            if (enabled && sensor == null) error = tr("This device has no step sensor")
            else if (enabled && android.os.Build.VERSION.SDK_INT >= 29) stepPermission.launch(android.Manifest.permission.ACTIVITY_RECOGNITION)
            else ExtrasRepo.update { copy(steps = enabled) }
        }
        SectionHeader(tr("Shortcuts"))
        Group {
            GroupItem(Pos.First, Icons.Rounded.Apps, tr("Choose apps"), tr("Up to six apps"),
                color = Tile.Purple, onClick = { pickApps = true })
            s.apps.forEach { pkg ->
                val visual = com.colibry.island.island.rememberAppShortcut(pkg)
                SelectedShortcutRow(visual.label, visual.icon, null) { ExtrasRepo.update { copy(apps = this.apps - pkg) } }
            }
            GroupItem(Pos.Middle, Icons.Rounded.PersonAdd, tr("Add contact"), tr("Opens the contact card; up to six"), color = Tile.Green, onClick = { runCatching { contact.launch(null) }.onFailure { error = tr("Could not open contacts") } })
            s.contacts.forEach { c ->
                SelectedShortcutRow(c.name, null, c.name) { ExtrasRepo.update { copy(contacts = contacts - c) } }
            }
            GroupItem(Pos.Last, Icons.Rounded.Info, tr("Your shortcuts"),
                tr("Apps and contacts appear in the expanded idle island. Contacts are hidden on the lock screen."))
        }
        error?.let { Text(it, color = Ui.Sub) }
    }
    if (clockStyle) ChoiceDialog(tr("Clock style"), BriefClockStyle.entries.toList(), s.briefClockStyle,
        { it.title }, { style -> ExtrasRepo.update { copy(briefClockStyle = style) } }) { clockStyle = false }
    if (pickApps) AppPicker(
        tr("Choose up to six apps"), s.apps.toSet(),
        onDismiss = { pickApps = false },
        onApply = { selected ->
            ExtrasRepo.update { copy(apps = selected.toList()) }
            pickApps = false
        },
        limit = 6,
    )
}
