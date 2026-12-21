package com.colibry.health.ui.screens

import android.content.Intent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.health.connect.client.PermissionController
import com.colibry.health.data.Format
import com.colibry.health.data.HealthConnectAvailability
import com.colibry.health.data.HealthConnectManager
import com.colibry.health.data.HealthRepository
import com.colibry.health.data.UserProfile
import com.colibry.health.service.Reminders
import com.colibry.health.ui.GlassCard
import com.colibry.health.ui.GoalStepper
import com.colibry.health.ui.HealthColors
import com.colibry.health.ui.HealthThemeManager
import com.colibry.health.ui.HealthThemes
import com.colibry.health.ui.MetricRow
import com.colibry.health.ui.SectionTitle
import kotlinx.coroutines.launch
import java.util.Locale

@Composable
fun ProfileScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onProfileChanged: (UserProfile) -> Unit,
    onChanged: () -> Unit,
    onOpen: (com.colibry.health.ui.HealthRoute) -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var achievements by remember { mutableStateOf<List<HealthRepository.Achievement>>(emptyList()) }
    var message by remember { mutableStateOf<String?>(null) }
    var confirmDelete by remember { mutableStateOf(false) }
    var reminders by remember { mutableStateOf(Reminders.isEnabled(context)) }

    var stepGoal by remember(profile.stepGoal) { mutableStateOf(profile.stepGoal) }
    var waterGoal by remember(profile.waterGoalMl) { mutableStateOf(profile.waterGoalMl) }
    var calorieGoal by remember(profile.calorieGoal) { mutableStateOf(profile.calorieGoal) }
    var sleepGoal by remember(profile.sleepGoalMin) { mutableStateOf(profile.sleepGoalMin) }

    LaunchedEffect(refresh) { achievements = repository.achievements() }

    var hcAvailability by remember { mutableStateOf(HealthConnectManager.availability(context)) }
    var hcGranted by remember { mutableStateOf<Set<String>>(emptySet()) }
    LaunchedEffect(Unit) {
        hcAvailability = HealthConnectManager.availability(context)
        hcGranted = HealthConnectManager.granted(context)
    }
    val hcLauncher = rememberLauncherForActivityResult(
        PermissionController.createRequestPermissionResultContract(),
    ) { granted ->
        hcGranted = granted
        val missing = HealthConnectManager.permissions - granted
        if (granted.isEmpty()) {
            message = "Health Connect: no permission was granted."
        } else {
            scope.launch {
                val added = try {
                    repository.syncHealthConnect(force = true)
                } catch (cancelled: kotlinx.coroutines.CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    null
                }
                if (added == null) {
                    message = "Health Connect unavailable. Check access and try again."
                    return@launch
                }
                message = buildString {
                    append("Health Connect synced · ")
                    append(added)
                    append(" item(s) updated")
                    if (missing.isNotEmpty()) {
                        append(" · ")
                        append(missing.size)
                        append(" permission(s) missing")
                    }
                }
                onProfileChanged(repository.profile())
                onChanged()
            }
        }
    }
    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json"),
    ) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            message = if (repository.exportData(uri)) "Backup exported." else "Export failed."
        }
    }
    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument(),
    ) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            message = if (repository.importBackup(uri)) "Backup imported." else "Import failed: not a Health backup."
            onChanged()
        }
    }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        Column(Modifier.padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    Modifier.size(64.dp).clip(CircleShape)
                        .background(HealthColors.Green.copy(alpha = 0.16f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        profile.name.trim().take(1).uppercase(Locale.getDefault()),
                        style = MaterialTheme.typography.headlineMedium,
                        color = HealthColors.Green,
                        fontWeight = FontWeight.Black,
                    )
                }
                Spacer(Modifier.width(16.dp))
                Column(Modifier.weight(1f)) {
                    Text(profile.name, style = MaterialTheme.typography.headlineMedium, color = HealthColors.TextPrimary)
                    Text(
                        "${profile.age} years · ${profile.heightCm} cm · ${profile.sex}",
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextMuted,
                    )
                    Text(
                        "BMI ${String.format(Locale.US, "%.1f", profile.bmi)} · ${profile.bmiLabel}",
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.Teal,
                    )
                }
            }

            Spacer(Modifier.height(14.dp))
            GlassCard {
                Text("Daily goals", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                GoalStepper("Steps", stepGoal, "steps", 500, 1000..50_000) { stepGoal = it }
                GoalStepper("Water", waterGoal, "ml", 250, 500..6000) { waterGoal = it }
                GoalStepper("Calories", calorieGoal, "kcal", 100, 1200..5000) { calorieGoal = it }
                GoalStepper("Sleep", sleepGoal, "min", 30, 240..720) { sleepGoal = it }
                Spacer(Modifier.height(8.dp))
                Button(
                    onClick = {
                        onProfileChanged(
                            profile.copy(
                                stepGoal = stepGoal,
                                waterGoalMl = waterGoal,
                                calorieGoal = calorieGoal,
                                sleepGoalMin = sleepGoal,
                            )
                        )
                        message = "Goals saved."
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = HealthColors.Green,
                        contentColor = HealthColors.Background,
                    ),
                ) { Text("Save goals") }
            }

            Spacer(Modifier.height(12.dp))
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Reminders", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                        Text(
                            "A daily nudge to move, drink and wind down.",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.TextMuted,
                        )
                    }
                    Switch(
                        checked = reminders,
                        onCheckedChange = { enabled ->
                            reminders = enabled
                            Reminders.setEnabled(context, enabled)
                        },
                    )
                }
            }

            Spacer(Modifier.height(12.dp))
            SectionTitle("Shortcuts")
            GlassCard(padding = 6.dp) {
                listOf(
                    Triple("Heart rate", Icons.Default.Favorite) { onOpen(com.colibry.health.ui.HealthRoute.HeartRate) },
                    Triple("Body measurements", Icons.Default.Person) { onOpen(com.colibry.health.ui.HealthRoute.Body) },
                    Triple("Cycle tracking", Icons.Default.DateRange) { onOpen(com.colibry.health.ui.HealthRoute.Cycle) },
                    Triple("Mindfulness", Icons.Default.Add) { onOpen(com.colibry.health.ui.HealthRoute.Mindfulness) },
                ).forEach { (label, icon, action) ->
                    Row(
                        Modifier.fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .padding(horizontal = 10.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        androidx.compose.material3.Icon(icon, contentDescription = null, tint = HealthColors.Green)
                        Spacer(Modifier.width(12.dp))
                        Text(label, style = MaterialTheme.typography.bodyMedium, color = HealthColors.TextPrimary, modifier = Modifier.weight(1f))
                        TextButton(onClick = action) { Text("Open") }
                    }
                }
            }

            Spacer(Modifier.height(12.dp))
            SectionTitle("Sync")
            GlassCard {
                Text("Health Connect", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Text(
                    when (hcAvailability) {
                        HealthConnectAvailability.AVAILABLE ->
                            if (hcGranted.isNotEmpty()) {
                                "Connected and synced automatically. Steps, distance, calories, heart rate, sleep and weight come from your watch or other apps."
                            } else {
                                "Allow access once and your watch data is retrieved automatically."
                            }
                        HealthConnectAvailability.UPDATE_REQUIRED ->
                            "Health Connect needs an update before it can share data."
                        HealthConnectAvailability.NOT_INSTALLED ->
                            "Health Connect is not installed on this device."
                    },
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.TextMuted,
                )
                val lastSync = remember(refresh, hcGranted) {
                    repository.lastHealthConnectSync()
                }
                Text(
                    if (lastSync > 0) "Last sync: ${Format.date(lastSync)}" else "Not synced yet",
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.TextMuted,
                )
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(
                        onClick = {
                            // Re-check at click time: the provider may have
                            // been installed or removed since composition.
                            hcAvailability = HealthConnectManager.availability(context)
                            when (hcAvailability) {
                                HealthConnectAvailability.AVAILABLE -> {
                                    val launched = runCatching {
                                        hcLauncher.launch(HealthConnectManager.permissions)
                                    }.isSuccess
                                    if (!launched) {
                                        message = "The Health Connect permission screen could not be opened."
                                    }
                                }
                                HealthConnectAvailability.UPDATE_REQUIRED,
                                HealthConnectAvailability.NOT_INSTALLED -> {
                                    val opened =
                                        runCatching { context.startActivity(HealthConnectManager.storeIntent()) }.isSuccess ||
                                            runCatching { context.startActivity(HealthConnectManager.webStoreIntent()) }.isSuccess
                                    message = if (opened) {
                                        "Install or update Health Connect, then come back."
                                    } else {
                                        "Health Connect is not available on this device."
                                    }
                                }
                            }
                        },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = HealthColors.Purple,
                            contentColor = HealthColors.TextPrimary,
                        ),
                    ) {
                        Text(
                            when {
                                hcAvailability != HealthConnectAvailability.AVAILABLE -> "Get Health Connect"
                                hcGranted.isEmpty() -> "Connect"
                                else -> "Manage access"
                            }
                        )
                    }
                    if (hcAvailability == HealthConnectAvailability.AVAILABLE) {
                        OutlinedButton(
                            onClick = {
                                runCatching { context.startActivity(HealthConnectManager.settingsIntent()) }
                            },
                        ) { Text("Settings") }
                    }
                }
            }

            Spacer(Modifier.height(12.dp))
            SectionTitle("Achievements", "${achievements.count { it.unlocked }}/${achievements.size}")
            GlassCard {
                achievements.chunked(2).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        row.forEach { achievement ->
                            Column(
                                Modifier.weight(1f).alpha(if (achievement.unlocked) 1f else 0.4f)
                                    .padding(vertical = 6.dp),
                            ) {
                                Text(achievement.icon, fontSize = 22.sp)
                                Text(
                                    achievement.title,
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    achievement.description,
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                        }
                        if (row.size == 1) Spacer(Modifier.weight(1f))
                    }
                }
            }

            Spacer(Modifier.height(12.dp))
            SectionTitle("Appearance")
            GlassCard {
                Text("Theme", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Text(
                    "Changes the glass tint and accents across the app.",
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.TextMuted,
                )
                Spacer(Modifier.height(10.dp))
                Row(
                    Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    HealthThemes.forEach { spec ->
                        val selected = HealthThemeManager.currentId(context) == spec.id
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .clickable { HealthThemeManager.select(context, spec) }
                                .padding(4.dp),
                        ) {
                            Box(
                                Modifier
                                    .size(38.dp)
                                    .clip(CircleShape)
                                    .background(
                                        Brush.linearGradient(
                                            listOf(spec.primary, spec.secondary, spec.background),
                                        ),
                                    )
                                    .border(
                                        if (selected) 2.dp else 1.dp,
                                        if (selected) HealthColors.TextPrimary else HealthColors.Border,
                                        CircleShape,
                                    ),
                            )
                            Spacer(Modifier.height(4.dp))
                            Text(
                                spec.label.substringBefore(' '),
                                style = MaterialTheme.typography.bodySmall,
                                color = if (selected) HealthColors.TextPrimary else HealthColors.TextMuted,
                            )
                        }
                    }
                }
            }

            Spacer(Modifier.height(12.dp))
            SectionTitle("Your data")
            GlassCard {
                Text(
                    "Everything stays on this phone. Export a backup before switching devices.",
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.TextMuted,
                )
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = { exportLauncher.launch("colibry-health-backup.json") }) {
                        Text("Export")
                    }
                    OutlinedButton(onClick = { importLauncher.launch(arrayOf("application/json")) }) {
                        Text("Import")
                    }
                    TextButton(onClick = { confirmDelete = true }) {
                        Text("Delete all", color = HealthColors.Red)
                    }
                }
            }

            if (message != null) {
                Spacer(Modifier.height(10.dp))
                Text(
                    message!!,
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.Teal,
                )
            }

            Spacer(Modifier.height(16.dp))
            Text(
                "Health 0.96 · Part of the Colibry suite",
                style = MaterialTheme.typography.bodySmall,
                color = HealthColors.TextMuted,
            )
            Spacer(Modifier.height(90.dp))
        }
    }

    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            containerColor = HealthColors.Surface,
            title = { Text("Delete all health data?", color = HealthColors.TextPrimary) },
            text = {
                Text(
                    "Steps, heart rate, sleep, workouts, food, water, body and cycle entries will be erased. Your profile is kept.",
                    color = HealthColors.TextSecondary,
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    confirmDelete = false
                    scope.launch {
                        repository.clearAll()
                        message = "All health data deleted."
                        onChanged()
                    }
                }) { Text("Delete", color = HealthColors.Red) }
            },
            dismissButton = {
                TextButton(onClick = { confirmDelete = false }) { Text("Cancel") }
            },
        )
    }
}
