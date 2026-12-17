package com.colibry.health.ui.screens

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import com.colibry.health.data.Format
import com.colibry.health.data.HealthRepository
import com.colibry.health.data.HeartRateSample
import com.colibry.health.data.SleepEntry
import com.colibry.health.data.StepTracker
import com.colibry.health.data.UserProfile
import com.colibry.health.ui.BarChart
import com.colibry.health.ui.EmptyHint
import com.colibry.health.ui.GlassCard
import com.colibry.health.ui.HealthColors
import com.colibry.health.ui.MetricRing
import com.colibry.health.ui.MetricRow
import com.colibry.health.ui.NumberField
import com.colibry.health.ui.ScreenHeader
import com.colibry.health.ui.SectionTitle
import com.colibry.health.ui.Sparkline
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.Duration
import java.time.LocalDate
import java.time.LocalTime
import java.util.Locale
import kotlin.math.roundToInt

// ------------------------------------------------------------------- steps

@Composable
fun StepsScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onBack: () -> Unit,
) {
    val liveSteps by StepTracker.todaySteps.collectAsState()
    var history by remember { mutableStateOf<List<Pair<String, Int>>>(emptyList()) }

    LaunchedEffect(refresh) { history = repository.stepsHistory(30) }

    val today = if (liveSteps > 0) liveSteps else history.lastOrNull()?.second ?: 0
    val recent = history.takeLast(14)
    val values = recent.map { it.second.toFloat() }
    val labels = recent.map { it.first.takeLast(2) }
    val total = history.sumOf { it.second }

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()),
    ) {
        ScreenHeader("Steps", "Daily walking activity", onBack)
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MetricRing(
                        progress = if (profile.stepGoal > 0) today.toFloat() / profile.stepGoal else 0f,
                        color = HealthColors.Green,
                        modifier = Modifier.size(132.dp),
                        strokeWidth = 13.dp,
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(
                                "$today",
                                style = MaterialTheme.typography.headlineMedium,
                                color = HealthColors.TextPrimary,
                                fontWeight = FontWeight.Black,
                            )
                            Text("steps today", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                        }
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(Modifier.weight(1f)) {
                        MetricRow(Icons.Default.PlayArrow, "Goal", "${profile.stepGoal}", HealthColors.Green)
                        MetricRow(
                            Icons.Default.Favorite, "Distance",
                            String.format(Locale.US, "%.2f km", today * 0.78 / 1000), HealthColors.Blue,
                        )
                        MetricRow(
                            Icons.Default.Add, "All time", "$total", HealthColors.Orange,
                        )
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Last 14 days", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(10.dp))
                BarChart(values, HealthColors.Green, labels = labels, goal = profile.stepGoal.toFloat())
            }
            Spacer(Modifier.height(12.dp))
            SectionTitle("History", "${history.size} days")
            GlassCard(padding = 6.dp) {
                if (history.isEmpty()) {
                    EmptyHint("Walk with your phone to record your first day.")
                } else {
                    history.reversed().forEach { (day, count) ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(day, style = MaterialTheme.typography.bodyMedium, color = HealthColors.TextSecondary)
                            Spacer(Modifier.weight(1f))
                            Text(
                                "$count",
                                style = MaterialTheme.typography.bodyMedium,
                                color = if (count >= profile.stepGoal) HealthColors.Green else HealthColors.TextPrimary,
                                fontWeight = FontWeight.SemiBold,
                            )
                        }
                    }
                }
            }
            Spacer(Modifier.height(80.dp))
        }
    }
}

// -------------------------------------------------------------- heart rate

@Composable
fun HeartRateScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onBack: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val sensorManager = remember { context.getSystemService(Context.SENSOR_SERVICE) as SensorManager }
    val sensor = remember { sensorManager.getDefaultSensor(Sensor.TYPE_HEART_RATE) }
    var measuring by remember { mutableStateOf(false) }
    var live by remember { mutableStateOf(0) }
    val readings = remember { mutableStateListOf<Int>() }
    var version by remember { mutableStateOf(0) }
    var history by remember { mutableStateOf<List<HeartRateSample>>(emptyList()) }
    var manual by remember { mutableStateOf("") }

    LaunchedEffect(refresh, version) { history = repository.heartRateHistory() }
    LaunchedEffect(measuring) {
        if (measuring) {
            delay(30_000)
            measuring = false
        }
    }

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted -> if (granted) measuring = true }

    DisposableEffect(measuring, sensor) {
        if (!measuring || sensor == null) return@DisposableEffect onDispose {}
        readings.clear()
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                if (event.sensor.type != Sensor.TYPE_HEART_RATE) return
                val bpm = event.values[0].toInt()
                if (bpm in 30..250) {
                    live = bpm
                    readings.add(bpm)
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
        }
        sensorManager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
        onDispose { sensorManager.unregisterListener(listener) }
    }

    val latest = history.firstOrNull()?.bpm
    val resting = history.minOfOrNull { it.bpm }?.takeIf { it in 35..120 }
    val average = if (readings.isEmpty()) 0 else readings.average().roundToInt()
    val maxHr = (220 - profile.age).coerceAtLeast(120)

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ScreenHeader("Heart rate", "Beats per minute", onBack)
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MetricRing(
                        progress = (live.takeIf { it > 0 } ?: latest ?: 0) / maxHr.toFloat(),
                        color = HealthColors.Pink,
                        modifier = Modifier.size(132.dp),
                        strokeWidth = 13.dp,
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(
                                if (measuring) "$live" else "${latest ?: "--"}",
                                style = MaterialTheme.typography.headlineMedium,
                                color = HealthColors.TextPrimary,
                                fontWeight = FontWeight.Black,
                            )
                            Text("bpm", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                        }
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(Modifier.weight(1f)) {
                        MetricRow(Icons.Default.Favorite, "Resting", resting?.toString() ?: "--", HealthColors.Pink)
                        MetricRow(Icons.Default.Add, "Max HR", "$maxHr", HealthColors.Orange)
                        MetricRow(Icons.Default.PlayArrow, "Readings", "${history.size}", HealthColors.Teal)
                    }
                }
                Spacer(Modifier.height(10.dp))
                if (sensor == null) {
                    Text(
                        "This phone has no heart-rate sensor. Add readings manually below or import them from Health Connect.",
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextMuted,
                    )
                } else {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(
                            onClick = {
                                if (measuring) {
                                    measuring = false
                                } else if (ContextCompat.checkSelfPermission(
                                        context, Manifest.permission.BODY_SENSORS,
                                    ) == PackageManager.PERMISSION_GRANTED
                                ) {
                                    measuring = true
                                } else {
                                    permissionLauncher.launch(Manifest.permission.BODY_SENSORS)
                                }
                            },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = HealthColors.Pink,
                                contentColor = HealthColors.Background,
                            ),
                        ) {
                            Text(if (measuring) "Stop" else "Measure")
                        }
                        if (average > 0) {
                            OutlinedButton(
                                onClick = {
                                    scope.launch {
                                        repository.addHeartRate(average, "sensor")
                                        measuring = false
                                        version++
                                    }
                                },
                            ) { Text("Save $average bpm") }
                        }
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Add a reading", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    NumberField(manual, { manual = it }, "BPM", Modifier.weight(1f))
                    Spacer(Modifier.width(10.dp))
                    Button(
                        onClick = {
                            val value = manual.toIntOrNull() ?: return@Button
                            scope.launch {
                                repository.addHeartRate(value)
                                manual = ""
                                version++
                            }
                        },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = HealthColors.Pink,
                            contentColor = HealthColors.Background,
                        ),
                    ) { Text("Add") }
                }
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Zones", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(6.dp))
                val zones = listOf(
                    "Rest" to (0.5f to 0.6f),
                    "Fat burn" to (0.6f to 0.7f),
                    "Cardio" to (0.7f to 0.8f),
                    "Peak" to (0.8f to 1.0f),
                )
                zones.forEach { (label, range) ->
                    MetricRow(
                        Icons.Default.Favorite, label,
                        "${(maxHr * range.first).toInt()}–${(maxHr * range.second).toInt()} bpm",
                        HealthColors.Pink,
                    )
                }
            }
            Spacer(Modifier.height(12.dp))
            SectionTitle("History")
            GlassCard(padding = 6.dp) {
                if (history.isEmpty()) {
                    EmptyHint("No heart-rate readings yet.")
                } else {
                    history.forEach { sample ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    "${sample.bpm} bpm",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    "${Format.date(sample.at)} · ${sample.source}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                            IconButton(
                                onClick = {
                                    scope.launch {
                                        repository.deleteHeartRate(sample.id)
                                        version++
                                    }
                                },
                            ) { Icon(Icons.Default.Delete, contentDescription = "Delete", tint = HealthColors.TextMuted) }
                        }
                    }
                }
            }
            Spacer(Modifier.height(80.dp))
        }
    }
}

// ------------------------------------------------------------------- sleep

@Composable
fun SleepScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onChanged: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var history by remember { mutableStateOf<List<SleepEntry>>(emptyList()) }
    var version by remember { mutableStateOf(0) }
    var showAdd by remember { mutableStateOf(false) }
    var bedTime by remember { mutableStateOf("23:00") }
    var wakeTime by remember { mutableStateOf("07:00") }

    LaunchedEffect(refresh, version) { history = repository.sleepHistory() }
    val latest = history.firstOrNull()
    val values = history.take(14).reversed().map { it.totalMinutes.toFloat() }
    val average = if (history.isEmpty()) 0 else history.take(14).map { it.totalMinutes }.average().roundToInt()

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ScreenHeader("Sleep", "Rest and recovery")
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MetricRing(
                        progress = if (profile.sleepGoalMin > 0) {
                            (latest?.totalMinutes ?: 0) / profile.sleepGoalMin.toFloat()
                        } else 0f,
                        color = HealthColors.Purple,
                        modifier = Modifier.size(132.dp),
                        strokeWidth = 13.dp,
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(
                                latest?.score?.toString() ?: "--",
                                style = MaterialTheme.typography.headlineMedium,
                                color = HealthColors.TextPrimary,
                                fontWeight = FontWeight.Black,
                            )
                            Text("sleep score", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                        }
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(Modifier.weight(1f)) {
                        MetricRow(
                            Icons.Default.DateRange, "Last night",
                            latest?.let { Format.duration(it.totalMinutes) } ?: "--", HealthColors.Purple,
                        )
                        MetricRow(Icons.Default.Favorite, "Deep", latest?.let { Format.duration(it.deepMinutes) } ?: "--", HealthColors.Blue)
                        MetricRow(Icons.Default.PlayArrow, "REM", latest?.let { Format.duration(it.remMinutes) } ?: "--", HealthColors.Teal)
                        MetricRow(Icons.Default.Add, "14-day avg", Format.duration(average), HealthColors.Orange)
                    }
                }
                Spacer(Modifier.height(10.dp))
                Button(
                    onClick = { showAdd = true },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = HealthColors.Purple,
                        contentColor = HealthColors.TextPrimary,
                    ),
                ) { Text("Log sleep") }
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Sleep trend", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(10.dp))
                if (values.isEmpty()) EmptyHint("Log a night to see your trend.") else Sparkline(values, HealthColors.Purple)
            }
            Spacer(Modifier.height(12.dp))
            SectionTitle("History")
            GlassCard(padding = 6.dp) {
                if (history.isEmpty()) {
                    EmptyHint("No sleep entries yet.")
                } else {
                    history.forEach { entry ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    Format.duration(entry.totalMinutes),
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    "${Format.date(entry.start)} → ${Format.clock(entry.end)} · score ${entry.score}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                            IconButton(
                                onClick = {
                                    scope.launch {
                                        repository.deleteSleep(entry.id)
                                        version++
                                        onChanged()
                                    }
                                },
                            ) { Icon(Icons.Default.Delete, contentDescription = "Delete", tint = HealthColors.TextMuted) }
                        }
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Sleep tips", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Text(
                    "Keep a consistent schedule · avoid screens an hour before bed · keep the room cool and dark",
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.TextSecondary,
                )
            }
            Spacer(Modifier.height(80.dp))
        }
    }

    if (showAdd) {
        AlertDialog(
            onDismissRequest = { showAdd = false },
            containerColor = HealthColors.Surface,
            title = { Text("Log sleep", color = HealthColors.TextPrimary) },
            text = {
                Column {
                    Text(
                        "Times are for last night (bedtime can be yesterday).",
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextMuted,
                    )
                    Spacer(Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedTextField(
                            value = bedTime,
                            onValueChange = { bedTime = it.take(5) },
                            label = { Text("Bedtime") },
                            singleLine = true,
                            colors = dialogFieldColors(),
                            modifier = Modifier.weight(1f),
                        )
                        OutlinedTextField(
                            value = wakeTime,
                            onValueChange = { wakeTime = it.take(5) },
                            label = { Text("Wake up") },
                            singleLine = true,
                            colors = dialogFieldColors(),
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val bed = Format.parseTime(bedTime)
                        val wake = Format.parseTime(wakeTime)
                        if (bed == null || wake == null) return@TextButton
                        var start = LocalDate.now().atTime(bed)
                        val end = LocalDate.now().atTime(wake)
                        if (!start.isBefore(end)) start = start.minusDays(1)
                        val minutes = Duration.between(start, end).toMinutes().toInt()
                        if (minutes !in 30..1080) return@TextButton
                        showAdd = false
                        scope.launch {
                            val deep = (minutes * 0.22f).roundToInt()
                            val rem = (minutes * 0.22f).roundToInt()
                            val awake = (minutes * 0.04f).roundToInt()
                            repository.addSleep(
                                start.atZone(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli(),
                                end.atZone(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli(),
                                deep, (minutes - deep - rem - awake).coerceAtLeast(0), rem, awake,
                            )
                            version++
                            onChanged()
                        }
                    },
                ) { Text("Save") }
            },
            dismissButton = {
                TextButton(onClick = { showAdd = false }) { Text("Cancel") }
            },
        )
    }
}

@Composable
private fun dialogFieldColors() = OutlinedTextFieldDefaults.colors(
    focusedTextColor = HealthColors.TextPrimary,
    unfocusedTextColor = HealthColors.TextPrimary,
    focusedBorderColor = HealthColors.Green,
    unfocusedBorderColor = HealthColors.Border,
    focusedLabelColor = HealthColors.Green,
    unfocusedLabelColor = HealthColors.TextMuted,
    cursorColor = HealthColors.Green,
)
