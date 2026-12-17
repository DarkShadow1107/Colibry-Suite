package com.colibry.health.ui.screens

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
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
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.colibry.health.data.BodyEntry
import com.colibry.health.data.CycleEntry
import com.colibry.health.data.Format
import com.colibry.health.data.HealthRepository
import com.colibry.health.data.MindfulnessEntry
import com.colibry.health.data.UserProfile
import com.colibry.health.ui.ChoicePill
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
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale

// -------------------------------------------------------------------- body

@Composable
fun BodyScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onBack: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var entries by remember { mutableStateOf<List<BodyEntry>>(emptyList()) }
    var version by remember { mutableStateOf(0) }
    var weight by remember { mutableStateOf("") }
    var fat by remember { mutableStateOf("") }
    var waist by remember { mutableStateOf("") }

    LaunchedEffect(refresh, version) { entries = repository.bodyHistory() }

    val latest = entries.lastOrNull()
    val currentWeight = latest?.weight ?: profile.weightKg
    val bmi = if (profile.heightCm > 0 && currentWeight > 0) {
        currentWeight / ((profile.heightCm / 100f) * (profile.heightCm / 100f))
    } else 0f

    val bmiLabel = when {
        bmi <= 0f -> "Add your height"
        bmi < 18.5f -> "Underweight"
        bmi < 25f -> "Healthy"
        bmi < 30f -> "Overweight"
        else -> "Obese"
    }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ScreenHeader("Body", "Weight and composition", onBack)
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MetricRing(
                        progress = (bmi / 40f).coerceIn(0f, 1f),
                        color = HealthColors.Teal,
                        modifier = Modifier.size(120.dp),
                        strokeWidth = 12.dp,
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(
                                if (bmi > 0) String.format(Locale.US, "%.1f", bmi) else "--",
                                style = MaterialTheme.typography.headlineMedium,
                                color = HealthColors.TextPrimary,
                                fontWeight = FontWeight.Black,
                            )
                            Text("BMI", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                        }
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(Modifier.weight(1f)) {
                        MetricRow(Icons.Default.Favorite, "Weight", String.format(Locale.US, "%.1f kg", currentWeight), HealthColors.Teal)
                        MetricRow(Icons.Default.Add, "Status", bmiLabel, HealthColors.Green)
                        MetricRow(Icons.Default.DateRange, "Entries", "${entries.size}", HealthColors.Purple)
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Weight trend", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(10.dp))
                if (entries.isEmpty()) {
                    EmptyHint("Add your weight to start the trend.")
                } else {
                    Sparkline(entries.map { it.weight }, HealthColors.Teal)
                }
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Add a measurement", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    NumberField(weight, { weight = it }, "Weight kg", Modifier.weight(1f), decimal = true)
                    NumberField(fat, { fat = it }, "Body fat %", Modifier.weight(1f), decimal = true)
                    NumberField(waist, { waist = it }, "Waist cm", Modifier.weight(1f), decimal = true)
                }
                Spacer(Modifier.height(10.dp))
                Button(
                    onClick = {
                        val value = weight.toFloatOrNull() ?: return@Button
                        scope.launch {
                            repository.addBody(value, fat.toFloatOrNull() ?: 0f, waist.toFloatOrNull() ?: 0f)
                            weight = ""
                            fat = ""
                            waist = ""
                            version++
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = HealthColors.Teal,
                        contentColor = HealthColors.Background,
                    ),
                ) { Text("Save measurement") }
            }
            Spacer(Modifier.height(12.dp))
            SectionTitle("History")
            GlassCard(padding = 6.dp) {
                if (entries.isEmpty()) {
                    EmptyHint("No measurements yet.")
                } else {
                    entries.reversed().forEach { entry ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    String.format(Locale.US, "%.1f kg", entry.weight),
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    "${Format.date(entry.at)}" +
                                        (if (entry.bodyFat > 0f) " · ${entry.bodyFat.toInt()}% fat" else "") +
                                        (if (entry.waist > 0f) " · ${entry.waist.toInt()} cm waist" else ""),
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(80.dp))
        }
    }
}

// ------------------------------------------------------------------- cycle

@Composable
fun CycleScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onBack: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var entries by remember { mutableStateOf<List<CycleEntry>>(emptyList()) }
    var version by remember { mutableStateOf(0) }
    var flow by remember { mutableStateOf(2) }
    val symptoms = remember { mutableStateListOf<String>() }

    LaunchedEffect(refresh, version) { entries = repository.cycleHistory() }

    val starts = entries.map { it.start }.sortedDescending()
    val averageCycle = if (starts.size >= 2) {
        starts.zipWithNext { a, b -> ((a - b) / 86_400_000L).toInt() }
            .filter { it in 18..60 }
            .take(6)
            .average()
            .takeIf { !it.isNaN() }
            ?.toInt() ?: 28
    } else 28
    val lastStart = starts.firstOrNull()
    val nextStart = lastStart?.plus(averageCycle * 86_400_000L)
    val fertileStart = nextStart?.minus(16 * 86_400_000L)
    val fertileEnd = nextStart?.minus(12 * 86_400_000L)

    fun date(epoch: Long?): String =
        epoch?.let {
            Instant.ofEpochMilli(it).atZone(ZoneId.systemDefault()).toLocalDate().toString()
        } ?: "--"

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ScreenHeader("Cycle", "Period and fertility tracking", onBack)
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                Text("Prediction", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(6.dp))
                MetricRow(Icons.Default.DateRange, "Average cycle", "$averageCycle days", HealthColors.Pink)
                MetricRow(Icons.Default.Favorite, "Next period", date(nextStart), HealthColors.Purple)
                MetricRow(
                    Icons.Default.Add, "Fertile window",
                    if (fertileStart != null) "${date(fertileStart)} → ${date(fertileEnd)}" else "--",
                    HealthColors.Green,
                )
                Text(
                    "Estimates only - not contraception.",
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.TextMuted,
                )
            }
            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Log a period", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(8.dp))
                Text("Flow", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 4.dp)) {
                    listOf(1 to "Light", 2 to "Medium", 3 to "Heavy").forEach { (value, label) ->
                        ChoicePill(label, flow == value, HealthColors.Pink) { flow = value }
                    }
                }
                Text("Symptoms", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 4.dp)) {
                    listOf("Cramps", "Headache", "Mood", "Fatigue").forEach { label ->
                        ChoicePill(label, symptoms.contains(label), HealthColors.Purple) {
                            if (!symptoms.remove(label)) symptoms.add(label)
                        }
                    }
                }
                Spacer(Modifier.height(8.dp))
                Button(
                    onClick = {
                        scope.launch {
                            repository.addCycle(
                                System.currentTimeMillis(),
                                null,
                                flow,
                                symptoms.joinToString(","),
                            )
                            version++
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = HealthColors.Pink,
                        contentColor = HealthColors.Background,
                    ),
                ) { Text("Period started today") }
            }
            Spacer(Modifier.height(12.dp))
            SectionTitle("History")
            GlassCard(padding = 6.dp) {
                if (entries.isEmpty()) {
                    EmptyHint("No periods logged yet.")
                } else {
                    entries.forEach { entry ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    date(entry.start),
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    "Flow ${entry.flow}" +
                                        if (entry.symptoms.isNotBlank()) " · ${entry.symptoms}" else "",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                            IconButton(onClick = {
                                scope.launch {
                                    repository.deleteCycle(entry.id)
                                    version++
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

// ------------------------------------------------------------- mindfulness

private data class BreathPhase(val label: String, val seconds: Int)
private data class BreathPattern(val name: String, val phases: List<BreathPhase>)

private val breathPatterns = listOf(
    BreathPattern("Box", listOf(BreathPhase("Inhale", 4), BreathPhase("Hold", 4), BreathPhase("Exhale", 4), BreathPhase("Hold", 4))),
    BreathPattern("Relax", listOf(BreathPhase("Inhale", 4), BreathPhase("Hold", 7), BreathPhase("Exhale", 8))),
    BreathPattern("Calm", listOf(BreathPhase("Inhale", 4), BreathPhase("Exhale", 6))),
)

@Composable
fun MindfulnessScreen(
    repository: HealthRepository,
    refresh: Int,
    onBack: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var history by remember { mutableStateOf<List<MindfulnessEntry>>(emptyList()) }
    var version by remember { mutableStateOf(0) }
    var running by remember { mutableStateOf(false) }
    var patternIndex by remember { mutableStateOf(0) }
    var phaseIndex by remember { mutableStateOf(0) }
    var remaining by remember { mutableStateOf(0) }
    var elapsedSeconds by remember { mutableStateOf(0) }

    LaunchedEffect(refresh, version) { history = repository.mindfulnessHistory() }

    LaunchedEffect(running, patternIndex) {
        if (!running) return@LaunchedEffect
        while (true) {
            val phases = breathPatterns[patternIndex].phases
            val phase = phases[phaseIndex]
            remaining = phase.seconds
            repeat(phase.seconds) {
                delay(1000)
                remaining--
                elapsedSeconds++
            }
            phaseIndex = (phaseIndex + 1) % phases.size
        }
    }

    val phase = breathPatterns[patternIndex].phases[phaseIndex]
    val target = when {
        !running -> 0.8f
        phase.label == "Inhale" -> 1f
        phase.label == "Exhale" -> 0.62f
        else -> 0.82f
    }
    val scale by animateFloatAsState(
        targetValue = target,
        animationSpec = tween(durationMillis = (phase.seconds * 1000).coerceAtLeast(300)),
        label = "breath",
    )

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ScreenHeader("Mindfulness", "Breathe and reset", onBack)
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    breathPatterns.forEachIndexed { index, pattern ->
                        ChoicePill(pattern.name, patternIndex == index, HealthColors.Teal) {
                            running = false
                            patternIndex = index
                            phaseIndex = 0
                            remaining = 0
                        }
                    }
                }
                Spacer(Modifier.height(16.dp))
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                    MetricRing(
                        progress = if (phase.seconds > 0) remaining / phase.seconds.toFloat() else 0f,
                        color = HealthColors.Teal,
                        modifier = Modifier.size(230.dp),
                        strokeWidth = 10.dp,
                    ) {
                        Box(
                            Modifier
                                .size((120 * scale).dp)
                                .clip(CircleShape)
                                .background(HealthColors.Teal.copy(alpha = 0.16f)),
                            contentAlignment = Alignment.Center,
                        ) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(
                                    if (running) phase.label else "Ready",
                                    style = MaterialTheme.typography.titleMedium,
                                    color = HealthColors.Teal,
                                )
                                if (running) {
                                    Text(
                                        "$remaining",
                                        style = MaterialTheme.typography.headlineMedium,
                                        color = HealthColors.TextPrimary,
                                        fontWeight = FontWeight.Black,
                                    )
                                }
                            }
                        }
                    }
                }
                Spacer(Modifier.height(16.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(
                        onClick = {
                            if (running) {
                                running = false
                                if (elapsedSeconds >= 20) {
                                    val minutes = (elapsedSeconds / 60).coerceAtLeast(1)
                                    scope.launch {
                                        repository.addMindfulness(minutes, breathPatterns[patternIndex].name)
                                        version++
                                    }
                                }
                                elapsedSeconds = 0
                                phaseIndex = 0
                            } else {
                                elapsedSeconds = 0
                                phaseIndex = 0
                                running = true
                            }
                        },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = HealthColors.Teal,
                            contentColor = HealthColors.Background,
                        ),
                    ) { Text(if (running) "Finish" else "Start") }
                    Text(
                        Format.duration(elapsedSeconds / 60),
                        style = MaterialTheme.typography.bodyMedium,
                        color = HealthColors.TextMuted,
                        modifier = Modifier.align(Alignment.CenterVertically),
                    )
                }
            }
            Spacer(Modifier.height(12.dp))
            SectionTitle("Sessions")
            GlassCard(padding = 6.dp) {
                if (history.isEmpty()) {
                    EmptyHint("No sessions yet. Breathe for a minute.")
                } else {
                    history.forEach { entry ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    "${entry.kind} · ${entry.minutes} min",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    Format.date(entry.at),
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(80.dp))
        }
    }
}
