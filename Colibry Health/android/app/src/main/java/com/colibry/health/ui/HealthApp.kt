package com.colibry.health.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.List
import androidx.compose.material.icons.filled.Person
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import com.colibry.health.data.HealthRepository
import com.colibry.health.data.UserProfile
import com.colibry.health.ui.screens.BodyScreen
import com.colibry.health.ui.screens.CycleScreen
import com.colibry.health.ui.screens.DashboardScreen
import com.colibry.health.ui.screens.FitnessScreen
import com.colibry.health.ui.screens.HeartRateScreen
import com.colibry.health.ui.screens.MindfulnessScreen
import com.colibry.health.ui.screens.NutritionScreen
import com.colibry.health.ui.screens.ProfileScreen
import com.colibry.health.ui.screens.SleepScreen
import com.colibry.health.ui.screens.StepsScreen

enum class HealthTab(val label: String, val icon: ImageVector) {
    TODAY("Today", Icons.Default.Home),
    FITNESS("Fitness", Icons.Default.Favorite),
    NUTRITION("Food", Icons.Default.List),
    SLEEP("Sleep", Icons.Default.DateRange),
    YOU("You", Icons.Default.Person),
}

sealed interface HealthRoute {
    data object Steps : HealthRoute
    data object HeartRate : HealthRoute
    data object Body : HealthRoute
    data object Cycle : HealthRoute
    data object Mindfulness : HealthRoute
}

@Composable
fun ColibryHealthApp() {
    val context = LocalContext.current
    val repository = remember { HealthRepository.get(context) }
    var profile by remember { mutableStateOf(repository.profile()) }

    LaunchedEffect(Unit) { HealthThemeManager.restore(context) }

    ColibryHealthTheme {
        Surface(color = HealthColors.Background, modifier = Modifier.fillMaxSize()) {
            Box(
                Modifier
                    .fillMaxSize()
                    .background(
                        Brush.verticalGradient(
                            listOf(
                                HealthColors.BackgroundAlt,
                                HealthColors.Background,
                                HealthColors.Background,
                            ),
                        ),
                    ),
            ) {
                if (!profile.isSet) {
                    OnboardingScreen(profile) { updated ->
                        repository.saveProfile(updated)
                        profile = updated
                    }
                } else {
                    MainShell(repository, profile) { updated ->
                        repository.saveProfile(updated)
                        profile = updated
                    }
                }
            }
        }
    }
}

@Composable
private fun MainShell(
    repository: HealthRepository,
    profile: UserProfile,
    onProfileChanged: (UserProfile) -> Unit,
) {
    var tab by remember { mutableStateOf(HealthTab.TODAY) }
    var route by remember { mutableStateOf<HealthRoute?>(null) }
    var refresh by remember { mutableStateOf(0) }

    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle, repository) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            while (true) {
                try {
                    if ((repository.syncHealthConnect() ?: 0) > 0) {
                        onProfileChanged(repository.profile())
                        refresh++
                    }
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    // Retry next time the app resumes or the foreground interval elapses.
                }
                delay(300_000L)
            }
        }
    }

    BackHandler(enabled = route != null) { route = null }

    Scaffold(
        containerColor = HealthColors.Background,
        bottomBar = {
            if (route == null) {
                NavigationBar(
                    containerColor = HealthColors.Surface.copy(alpha = 0.94f),
                    modifier = Modifier.border(
                        1.dp,
                        HealthColors.Border,
                        RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
                    ),
                ) {
                    HealthTab.entries.forEach { item ->
                        NavigationBarItem(
                            selected = tab == item,
                            onClick = { tab = item },
                            icon = { Icon(item.icon, contentDescription = item.label) },
                            label = { Text(item.label) },
                        )
                    }
                }
            }
        },
    ) { insets ->
        Box(Modifier.fillMaxSize().padding(insets)) {
            val current = route
            if (current != null) {
                val back = { route = null }
                when (current) {
                    HealthRoute.Steps -> StepsScreen(repository, profile, refresh, onBack = back)
                    HealthRoute.HeartRate -> HeartRateScreen(repository, profile, refresh, onBack = back)
                    HealthRoute.Body -> BodyScreen(repository, profile, refresh, onBack = back)
                    HealthRoute.Cycle -> CycleScreen(repository, profile, refresh, onBack = back)
                    HealthRoute.Mindfulness -> MindfulnessScreen(repository, refresh, onBack = back)
                }
            } else {
                when (tab) {
                    HealthTab.TODAY -> DashboardScreen(
                        repository, profile, refresh,
                        onOpen = { route = it },
                        onTab = { tab = it },
                        onChanged = { refresh++ },
                    )
                    HealthTab.FITNESS -> FitnessScreen(
                        repository, profile, refresh,
                        onChanged = { refresh++ },
                    )
                    HealthTab.NUTRITION -> NutritionScreen(
                        repository, profile, refresh,
                        onChanged = { refresh++ },
                    )
                    HealthTab.SLEEP -> SleepScreen(
                        repository, profile, refresh,
                        onChanged = { refresh++ },
                    )
                    HealthTab.YOU -> ProfileScreen(
                        repository, profile, refresh,
                        onProfileChanged = onProfileChanged,
                        onChanged = { refresh++ },
                        onOpen = { route = it },
                    )
                }
            }
        }
    }
}

@Composable
private fun OnboardingScreen(initial: UserProfile, onDone: (UserProfile) -> Unit) {
    var name by remember { mutableStateOf(initial.name) }
    var birthYear by remember { mutableStateOf(if (initial.birthYear > 0) initial.birthYear.toString() else "") }
    var sex by remember { mutableStateOf(initial.sex) }
    var height by remember { mutableStateOf(if (initial.heightCm > 0) initial.heightCm.toString() else "") }
    var weight by remember { mutableStateOf(if (initial.weightKg > 0f) initial.weightKg.toString() else "") }
    var stepGoal by remember { mutableStateOf(initial.stepGoal) }
    var waterGoal by remember { mutableStateOf(initial.waterGoalMl) }
    var calorieGoal by remember { mutableStateOf(initial.calorieGoal) }

    val year = birthYear.toIntOrNull()
    val heightValue = height.toIntOrNull()
    val weightValue = weight.toFloatOrNull()
    val valid = name.isNotBlank() &&
        year != null && year in 1900..2015 &&
        heightValue != null && heightValue in 80..250 &&
        weightValue != null && weightValue in 20f..400f

    Column(
        Modifier
            .fillMaxSize()
            .background(HealthColors.Background)
            .verticalScroll(rememberScrollState())
            .padding(20.dp),
    ) {
        Spacer(Modifier.height(24.dp))
        Text(
            "COLIBRY HEALTH",
            style = MaterialTheme.typography.labelSmall,
            color = HealthColors.Green,
            letterSpacing = 2.sp,
        )
        Spacer(Modifier.height(8.dp))
        Text(
            "Your health,\nyour data.",
            style = MaterialTheme.typography.displaySmall,
            color = HealthColors.TextPrimary,
        )
        Spacer(Modifier.height(8.dp))
        Text(
            "Everything is stored on this device. No account, no cloud.",
            style = MaterialTheme.typography.bodyMedium,
            color = HealthColors.TextSecondary,
        )
        Spacer(Modifier.height(24.dp))

        GlassCard {
            Text("About you", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
            Spacer(Modifier.height(10.dp))
            OutlinedTextFieldColored(name, { name = it.take(40) }, "Name")
            Spacer(Modifier.height(10.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedTextFieldColored(
                    birthYear, { birthYear = it.filter(Char::isDigit).take(4) }, "Birth year",
                    Modifier.weight(1f),
                )
                OutlinedTextFieldColored(
                    height, { height = it.filter(Char::isDigit).take(3) }, "Height (cm)",
                    Modifier.weight(1f),
                )
            }
            Spacer(Modifier.height(10.dp))
            OutlinedTextFieldColored(weight, { weight = it.filter { c -> c.isDigit() || c == '.' } }, "Weight (kg)")
            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("female" to "Female", "male" to "Male", "other" to "Other").forEach { (key, label) ->
                    ChoicePill(label, sex == key, HealthColors.Pink) { sex = key }
                }
            }
        }

        Spacer(Modifier.height(14.dp))
        GlassCard {
            Text("Daily goals", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
            Spacer(Modifier.height(4.dp))
            GoalStepper("Steps", stepGoal, "steps", 500, 1000..50_000) { stepGoal = it }
            GoalStepper("Water", waterGoal, "ml", 250, 500..6000) { waterGoal = it }
            GoalStepper("Calories", calorieGoal, "kcal", 100, 1200..5000) { calorieGoal = it }
        }

        Spacer(Modifier.height(22.dp))
        Button(
            onClick = {
                onDone(
                    initial.copy(
                        name = name.trim(),
                        birthYear = year ?: 0,
                        sex = sex,
                        heightCm = heightValue ?: 0,
                        weightKg = weightValue ?: 0f,
                        stepGoal = stepGoal,
                        waterGoalMl = waterGoal,
                        calorieGoal = calorieGoal,
                    )
                )
            },
            enabled = valid,
            modifier = Modifier.fillMaxWidth().height(52.dp),
            shape = RoundedCornerShape(16.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = HealthColors.Green,
                contentColor = HealthColors.Background,
                disabledContainerColor = HealthColors.Glass,
                disabledContentColor = HealthColors.TextMuted,
            ),
        ) {
            Text("Start tracking", fontWeight = FontWeight.Bold)
        }
        Spacer(Modifier.height(10.dp))
        Text(
            "You can change these later in the You tab.",
            style = MaterialTheme.typography.bodySmall,
            color = HealthColors.TextMuted,
            modifier = Modifier.fillMaxWidth(),
        )
        Spacer(Modifier.height(20.dp))
    }
}

@Composable
private fun OutlinedTextFieldColored(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    modifier: Modifier = Modifier,
) {
    androidx.compose.material3.OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        label = { Text(label) },
        singleLine = true,
        modifier = modifier,
        colors = androidx.compose.material3.OutlinedTextFieldDefaults.colors(
            focusedTextColor = HealthColors.TextPrimary,
            unfocusedTextColor = HealthColors.TextPrimary,
            focusedBorderColor = HealthColors.Green,
            unfocusedBorderColor = HealthColors.Border,
            focusedLabelColor = HealthColors.Green,
            unfocusedLabelColor = HealthColors.TextMuted,
            cursorColor = HealthColors.Green,
        ),
    )
}
