package com.colibry.health.ui.screens

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.LocationOn
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import com.colibry.health.data.DashboardData
import com.colibry.health.data.Format
import com.colibry.health.data.HealthRepository
import com.colibry.health.data.StepTracker
import com.colibry.health.data.UserProfile
import com.colibry.health.service.StepCounterService
import com.colibry.health.ui.ChoicePill
import com.colibry.health.ui.GlassCard
import com.colibry.health.ui.HealthColors
import com.colibry.health.ui.HealthRoute
import com.colibry.health.ui.HealthTab
import com.colibry.health.ui.MetricRing
import com.colibry.health.ui.SectionTitle
import com.colibry.health.ui.StatTile
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.LocalTime
import java.util.Locale

@Composable
fun DashboardScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onOpen: (HealthRoute) -> Unit,
    onTab: (HealthTab) -> Unit,
    onChanged: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var data by remember { mutableStateOf(DashboardData()) }
    val liveSteps by StepTracker.todaySteps.collectAsState()

    LaunchedEffect(refresh) {
        data = repository.dashboard()
    }

    val steps = maxOf(data.steps, liveSteps)
    val goal = maxOf(data.stepGoal, profile.stepGoal)
    val progress = if (goal > 0) steps.toFloat() / goal else 0f
    val hour = LocalTime.now().hour
    val greeting = when {
        hour < 5 -> "Good night"
        hour < 12 -> "Good morning"
        hour < 18 -> "Good afternoon"
        else -> "Good evening"
    }

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions(),
    ) { result ->
        if (result[Manifest.permission.ACTIVITY_RECOGNITION] == true) {
            ContextCompat.startForegroundService(
                context, Intent(context, StepCounterService::class.java),
            )
        }
    }
    LaunchedEffect(Unit) {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.ACTIVITY_RECOGNITION) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            ContextCompat.startForegroundService(
                context, Intent(context, StepCounterService::class.java),
            )
        }
    }

    LazyColumn(
        Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(
                        greeting,
                        style = MaterialTheme.typography.bodyMedium,
                        color = HealthColors.TextSecondary,
                    )
                    Text(
                        profile.name,
                        style = MaterialTheme.typography.headlineMedium,
                        color = HealthColors.TextPrimary,
                    )
                    Text(
                        Format.dayLabel(LocalDate.now()),
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextMuted,
                    )
                }
                Box(
                    Modifier.size(46.dp).clip(CircleShape)
                        .background(HealthColors.Green.copy(alpha = 0.16f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        profile.name.trim().take(1).uppercase(Locale.getDefault()),
                        style = MaterialTheme.typography.titleLarge,
                        color = HealthColors.Green,
                        fontWeight = FontWeight.Black,
                    )
                }
            }
        }

        item {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(contentAlignment = Alignment.Center) {
                        Box(
                            Modifier
                                .size(152.dp)
                                .background(
                                    Brush.radialGradient(
                                        listOf(
                                            HealthColors.Green.copy(alpha = 0.22f),
                                            Color.Transparent,
                                        ),
                                    ),
                                    CircleShape,
                                ),
                        )
                        MetricRing(
                            progress = progress,
                            color = HealthColors.Green,
                            modifier = Modifier.size(138.dp),
                            strokeWidth = 13.dp,
                            gradient = listOf(
                                HealthColors.Green,
                                HealthColors.Teal,
                                HealthColors.Green,
                            ),
                        ) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(
                                    "$steps",
                                    style = MaterialTheme.typography.headlineMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.Black,
                                )
                                Text(
                                    "of $goal steps",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                        }
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(Modifier.weight(1f)) {
                        Text(
                            "Today",
                            style = MaterialTheme.typography.titleMedium,
                            color = HealthColors.TextPrimary,
                        )
                        Text(
                            "${(progress * 100).coerceAtMost(999f).toInt()}% of your goal",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.Green,
                        )
                        Spacer(Modifier.height(8.dp))
                        Text(
                            "🔥 ${data.streak}-day goal streak",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.Orange,
                        )
                        Text(
                            "${String.format(Locale.US, "%.2f", data.distanceKm)} km · ${data.activeCalories} kcal",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.TextSecondary,
                        )
                        TextButton(onClick = { onOpen(HealthRoute.Steps) }) {
                            Text("Details", color = HealthColors.Teal)
                        }
                    }
                }
            }
        }

        item {
            if (ContextCompat.checkSelfPermission(context, Manifest.permission.ACTIVITY_RECOGNITION) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                GlassCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            Icons.Default.Warning,
                            contentDescription = null,
                            tint = HealthColors.Orange,
                        )
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(
                                "Step tracking is off",
                                style = MaterialTheme.typography.titleMedium,
                                color = HealthColors.TextPrimary,
                            )
                            Text(
                                "Allow physical activity access to count steps in the background.",
                                style = MaterialTheme.typography.bodySmall,
                                color = HealthColors.TextMuted,
                            )
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    Button(
                        onClick = {
                            permissionLauncher.launch(
                                arrayOf(
                                    Manifest.permission.ACTIVITY_RECOGNITION,
                                    Manifest.permission.POST_NOTIFICATIONS,
                                ),
                            )
                        },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = HealthColors.Green,
                            contentColor = HealthColors.Background,
                        ),
                    ) { Text("Enable step counting") }
                }
            }
        }

        item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                StatTile(
                    Icons.Default.LocationOn, "Distance",
                    String.format(Locale.US, "%.2f km", data.distanceKm),
                    HealthColors.Blue, Modifier.weight(1f),
                )
                StatTile(
                    Icons.Default.Favorite, "Active kcal",
                    "${data.activeCalories}", HealthColors.Pink, Modifier.weight(1f),
                )
                StatTile(
                    Icons.Default.PlayArrow, "Active min",
                    "${data.activeMinutes}", HealthColors.Orange, Modifier.weight(1f),
                )
            }
        }

        item { SectionTitle("Vitals") }

        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                GlassCard(Modifier.weight(1f)) {
                    Text("Heart rate", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                    Spacer(Modifier.height(6.dp))
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(
                            data.heartRate?.toString() ?: "--",
                            style = MaterialTheme.typography.headlineMedium,
                            color = HealthColors.Pink,
                            fontWeight = FontWeight.Black,
                        )
                        Text(" bpm", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                    }
                    Text(
                        data.restingHeartRate?.let { "Resting $it bpm" } ?: "Measure now",
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextSecondary,
                    )
                    TextButton(onClick = { onOpen(HealthRoute.HeartRate) }) {
                        Text("Open", color = HealthColors.Pink)
                    }
                }
                GlassCard(Modifier.weight(1f)) {
                    Text("Sleep", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                    Spacer(Modifier.height(6.dp))
                    Text(
                        Format.duration(data.sleepMinutes),
                        style = MaterialTheme.typography.titleLarge,
                        color = HealthColors.Purple,
                        fontWeight = FontWeight.Black,
                    )
                    Text(
                        if (data.sleepScore > 0) "Score ${data.sleepScore}" else "Log last night",
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextSecondary,
                    )
                    TextButton(onClick = { onTab(HealthTab.SLEEP) }) {
                        Text("Open", color = HealthColors.Purple)
                    }
                }
            }
        }

        item {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MetricRing(
                        progress = if (data.waterGoalMl > 0) data.waterMl.toFloat() / data.waterGoalMl else 0f,
                        color = HealthColors.Blue,
                        modifier = Modifier.size(64.dp),
                        strokeWidth = 7.dp,
                    ) {
                        Text(
                            "${data.waterMl / 100 / 10.0}",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.Blue,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                    Spacer(Modifier.width(14.dp))
                    Column(Modifier.weight(1f)) {
                        Text(
                            "Water",
                            style = MaterialTheme.typography.titleMedium,
                            color = HealthColors.TextPrimary,
                        )
                        Text(
                            "${data.waterMl} of ${data.waterGoalMl} ml",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.TextMuted,
                        )
                    }
                    WaterButton("+250") {
                        scope.launch {
                            repository.addWater(250)
                            data = repository.dashboard()
                        }
                    }
                }
            }
        }

        item { SectionTitle("Wellbeing") }

        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                GlassCard(Modifier.weight(1f)) {
                    Text("Weight", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                    Text(
                        data.weightKg?.let { String.format(Locale.US, "%.1f kg", it) } ?: "--",
                        style = MaterialTheme.typography.titleLarge,
                        color = HealthColors.Teal,
                        fontWeight = FontWeight.Black,
                    )
                    Text(
                        if (profile.bmi > 0) {
                            "BMI " + String.format(Locale.US, "%.1f", profile.bmi)
                        } else {
                            "Add an entry"
                        },
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextSecondary,
                    )
                    TextButton(onClick = { onOpen(HealthRoute.Body) }) {
                        Text("Open", color = HealthColors.Teal)
                    }
                }
                GlassCard(Modifier.weight(1f)) {
                    Text("Mindful", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                    Text(
                        "${data.mindfulMinutes} min",
                        style = MaterialTheme.typography.titleLarge,
                        color = HealthColors.Green,
                        fontWeight = FontWeight.Black,
                    )
                    Text(
                        "Breathe and relax",
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextSecondary,
                    )
                    TextButton(onClick = { onOpen(HealthRoute.Mindfulness) }) {
                        Text("Open", color = HealthColors.Green)
                    }
                }
            }
        }

        item {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.DateRange, contentDescription = null, tint = HealthColors.Pink)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text(
                            "Cycle tracking",
                            style = MaterialTheme.typography.titleMedium,
                            color = HealthColors.TextPrimary,
                        )
                        Text(
                            "Log periods and see predictions",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.TextMuted,
                        )
                    }
                    TextButton(onClick = { onOpen(HealthRoute.Cycle) }) {
                        Text("Open", color = HealthColors.Pink)
                    }
                }
            }
        }

        item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ChoicePill("Start workout", false, HealthColors.Orange) { onTab(HealthTab.FITNESS) }
                ChoicePill("Add food", false, HealthColors.Green) { onTab(HealthTab.NUTRITION) }
                ChoicePill("Breathe", false, HealthColors.Teal) { onOpen(HealthRoute.Mindfulness) }
            }
        }

        item { Spacer(Modifier.height(72.dp)) }
    }
}

@Composable
private fun WaterButton(label: String, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        colors = ButtonDefaults.buttonColors(
            containerColor = HealthColors.Blue.copy(alpha = 0.2f),
            contentColor = HealthColors.Blue,
        ),
        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
    ) {
        Icon(Icons.Default.Add, contentDescription = null, modifier = Modifier.size(14.dp))
        Text(label, style = MaterialTheme.typography.bodySmall)
    }
}
