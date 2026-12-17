package com.colibry.health.ui.screens

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Looper
import android.os.SystemClock
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.LocationOn
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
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
import com.colibry.health.data.ExerciseType
import com.colibry.health.data.Format
import com.colibry.health.data.HealthRepository
import com.colibry.health.data.UserProfile
import com.colibry.health.data.WorkoutEntry
import com.colibry.health.ui.ChoicePill
import com.colibry.health.ui.EmptyHint
import com.colibry.health.ui.GlassCard
import com.colibry.health.ui.HealthColors
import com.colibry.health.ui.MetricRow
import com.colibry.health.ui.ScreenHeader
import com.colibry.health.ui.SectionTitle
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.Locale
import kotlin.math.roundToInt

@Composable
fun FitnessScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onChanged: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var history by remember { mutableStateOf<List<WorkoutEntry>>(emptyList()) }
    var version by remember { mutableStateOf(0) }
    LaunchedEffect(refresh, version) { history = repository.workouts() }

    var tracking by remember { mutableStateOf(false) }
    var paused by remember { mutableStateOf(false) }
    var type by remember { mutableStateOf(ExerciseType.WALKING) }
    var accumulatedMs by remember { mutableStateOf(0L) }
    var segmentStart by remember { mutableStateOf(0L) }
    var elapsedMs by remember { mutableStateOf(0L) }
    var distance by remember { mutableStateOf(0.0) }
    var lastLocation by remember { mutableStateOf<Location?>(null) }
    val points = remember { mutableListOf<String>() }
    var bpmSum by remember { mutableStateOf(0L) }
    var bpmCount by remember { mutableStateOf(0) }
    var maxBpm by remember { mutableStateOf(0) }
    var liveBpm by remember { mutableStateOf(0) }

    LaunchedEffect(tracking, paused) {
        while (tracking) {
            elapsedMs = accumulatedMs + if (!paused) SystemClock.elapsedRealtime() - segmentStart else 0L
            delay(500)
        }
    }

    fun start() {
        tracking = true
        paused = false
        accumulatedMs = 0L
        segmentStart = SystemClock.elapsedRealtime()
        elapsedMs = 0L
        distance = 0.0
        lastLocation = null
        points.clear()
        bpmSum = 0L
        bpmCount = 0
        maxBpm = 0
        liveBpm = 0
    }

    fun togglePause() {
        if (paused) {
            segmentStart = SystemClock.elapsedRealtime()
            paused = false
        } else {
            accumulatedMs += SystemClock.elapsedRealtime() - segmentStart
            paused = true
        }
    }

    fun finish() {
        val total = accumulatedMs + if (!paused) SystemClock.elapsedRealtime() - segmentStart else 0L
        tracking = false
        paused = false
        val end = System.currentTimeMillis()
        val hours = total / 3_600_000f
        val calories = (type.met * (profile.weightKg.takeIf { it > 0f } ?: 70f) * hours).roundToInt()
        val average = if (bpmCount > 0) (bpmSum / bpmCount).toInt() else 0
        scope.launch {
            repository.addWorkout(
                type.label, end - total, end, distance, calories, average, maxBpm,
                points.joinToString(";"),
            )
            version++
            onChanged()
        }
    }

    var locationGranted by remember {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED,
        )
    }
    val locationLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted -> locationGranted = granted }

    DisposableEffect(tracking, paused, locationGranted) {
        if (!tracking || paused || !locationGranted) return@DisposableEffect onDispose {}
        val manager = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (location.accuracy > 60f) return
                val previous = lastLocation
                if (previous != null) {
                    val result = FloatArray(1)
                    Location.distanceBetween(
                        previous.latitude, previous.longitude,
                        location.latitude, location.longitude, result,
                    )
                    val delta = result[0].toDouble()
                    if (delta in 1.0..250.0) distance += delta
                }
                lastLocation = location
                points.add("${location.latitude},${location.longitude}")
            }

            override fun onProviderEnabled(provider: String) = Unit
            override fun onProviderDisabled(provider: String) = Unit
            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit
        }
        try {
            manager.requestLocationUpdates(
                LocationManager.GPS_PROVIDER, 1000L, 3f, listener, Looper.getMainLooper(),
            )
        } catch (_: Exception) {
        }
        onDispose { runCatching { manager.removeUpdates(listener) } }
    }

    val sensorManager = remember { context.getSystemService(Context.SENSOR_SERVICE) as SensorManager }
    DisposableEffect(tracking) {
        val sensor = sensorManager.getDefaultSensor(Sensor.TYPE_HEART_RATE)
        if (!tracking || sensor == null ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.BODY_SENSORS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return@DisposableEffect onDispose {}
        }
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                if (event.sensor.type != Sensor.TYPE_HEART_RATE) return
                val bpm = event.values[0].toInt()
                if (bpm in 30..250) {
                    liveBpm = bpm
                    bpmSum += bpm
                    bpmCount++
                    if (bpm > maxBpm) maxBpm = bpm
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
        }
        sensorManager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
        onDispose { sensorManager.unregisterListener(listener) }
    }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ScreenHeader("Fitness", "Workouts and training")
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                if (!tracking) {
                    Text("Start a workout", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                    Spacer(Modifier.height(10.dp))
                    ExerciseType.entries.chunked(3).forEach { row ->
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 3.dp)) {
                            row.forEach { option ->
                                ChoicePill(option.label, type == option, HealthColors.Orange) { type = option }
                            }
                        }
                    }
                    Spacer(Modifier.height(12.dp))
                    Button(
                        onClick = { start() },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = HealthColors.Orange,
                            contentColor = HealthColors.Background,
                        ),
                    ) {
                        Icon(Icons.Default.PlayArrow, contentDescription = null)
                        Spacer(Modifier.width(6.dp))
                        Text("Start ${type.label.lowercase(Locale.getDefault())}")
                    }
                } else {
                    Text(
                        type.label,
                        style = MaterialTheme.typography.labelSmall,
                        color = HealthColors.Orange,
                    )
                    Text(
                        Format.elapsed(elapsedMs),
                        style = MaterialTheme.typography.displaySmall,
                        color = HealthColors.TextPrimary,
                        fontWeight = FontWeight.Black,
                    )
                    Spacer(Modifier.height(6.dp))
                    MetricRow(Icons.Default.LocationOn, "Distance", Format.km(distance), HealthColors.Blue)
                    MetricRow(
                        Icons.Default.Favorite, "Heart rate",
                        if (liveBpm > 0) "$liveBpm bpm" else "--", HealthColors.Pink,
                    )
                    Spacer(Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedButton(onClick = { togglePause() }) {
                            Text(if (paused) "Resume" else "Pause")
                        }
                        Button(
                            onClick = { finish() },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = HealthColors.Red,
                                contentColor = HealthColors.TextPrimary,
                            ),
                        ) { Text("Finish") }
                    }
                    if (!locationGranted) {
                        TextButton(onClick = {
                            locationLauncher.launch(Manifest.permission.ACCESS_FINE_LOCATION)
                        }) { Text("Enable GPS distance") }
                    }
                }
            }

            if (!tracking && history.isNotEmpty()) {
                Spacer(Modifier.height(12.dp))
                GlassCard {
                    val totalDistance = history.sumOf { it.distanceM }
                    Text("This week", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                    Spacer(Modifier.height(6.dp))
                    MetricRow(Icons.Default.PlayArrow, "Workouts", "${history.size}", HealthColors.Orange)
                    MetricRow(Icons.Default.LocationOn, "Distance", Format.km(totalDistance), HealthColors.Blue)
                    MetricRow(
                        Icons.Default.Favorite, "Calories",
                        "${history.sumOf { it.calories }} kcal", HealthColors.Pink,
                    )
                }
            }

            Spacer(Modifier.height(12.dp))
            SectionTitle("History")
            GlassCard(padding = 6.dp) {
                if (history.isEmpty()) {
                    EmptyHint("No workouts yet. Start one above.")
                } else {
                    history.forEach { workout ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    "${workout.type} · ${Format.duration(workout.durationMinutes)}",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    "${Format.date(workout.start)} · ${Format.km(workout.distanceM)} · ${workout.calories} kcal" +
                                        if (workout.avgBpm > 0) " · ${workout.avgBpm} bpm" else "",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                            IconButton(onClick = {
                                scope.launch {
                                    repository.deleteWorkout(workout.id)
                                    version++
                                    onChanged()
                                }
                            }) {
                                Icon(Icons.Default.Delete, contentDescription = "Delete", tint = HealthColors.TextMuted)
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(80.dp))
        }
    }
}
