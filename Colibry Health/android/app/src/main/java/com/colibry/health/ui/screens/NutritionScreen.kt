package com.colibry.health.ui.screens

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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.List
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.colibry.health.data.HealthRepository
import com.colibry.health.data.MealEntry
import com.colibry.health.data.UserProfile
import com.colibry.health.ui.EmptyHint
import com.colibry.health.ui.GlassCard
import com.colibry.health.ui.HealthColors
import com.colibry.health.ui.MetricRing
import com.colibry.health.ui.MetricRow
import com.colibry.health.ui.NumberField
import com.colibry.health.ui.ScreenHeader
import com.colibry.health.ui.SectionTitle
import com.colibry.health.ui.TextInput
import kotlinx.coroutines.launch
import java.util.Locale

@Composable
fun NutritionScreen(
    repository: HealthRepository,
    profile: UserProfile,
    refresh: Int,
    onChanged: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var meals by remember { mutableStateOf<List<MealEntry>>(emptyList()) }
    var water by remember { mutableStateOf(0) }
    var version by remember { mutableStateOf(0) }
    var showAdd by remember { mutableStateOf(false) }
    var name by remember { mutableStateOf("") }
    var calories by remember { mutableStateOf("") }
    var protein by remember { mutableStateOf("") }
    var carbs by remember { mutableStateOf("") }
    var fat by remember { mutableStateOf("") }

    LaunchedEffect(refresh, version) {
        meals = repository.mealsToday()
        water = repository.waterToday()
    }

    val eaten = meals.sumOf { it.calories }
    val proteinTotal = meals.sumOf { it.protein.toDouble() }
    val carbsTotal = meals.sumOf { it.carbs.toDouble() }
    val fatTotal = meals.sumOf { it.fat.toDouble() }
    val proteinGoal = profile.calorieGoal * 0.25 / 4
    val carbsGoal = profile.calorieGoal * 0.5 / 4
    val fatGoal = profile.calorieGoal * 0.25 / 9

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ScreenHeader("Food", "Calories, macros and water")
        Column(Modifier.padding(horizontal = 16.dp)) {
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MetricRing(
                        progress = if (profile.calorieGoal > 0) eaten / profile.calorieGoal.toFloat() else 0f,
                        color = HealthColors.Green,
                        modifier = Modifier.size(132.dp),
                        strokeWidth = 13.dp,
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(
                                "$eaten",
                                style = MaterialTheme.typography.headlineMedium,
                                color = HealthColors.TextPrimary,
                                fontWeight = FontWeight.Black,
                            )
                            Text("of ${profile.calorieGoal} kcal", style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
                        }
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(Modifier.weight(1f)) {
                        MetricRow(Icons.Default.List, "Eaten", "$eaten kcal", HealthColors.Green)
                        MetricRow(
                            Icons.Default.Add, "Left",
                            "${(profile.calorieGoal - eaten).coerceAtLeast(0)} kcal", HealthColors.Teal,
                        )
                        MetricRow(Icons.Default.Favorite, "Meals", "${meals.size}", HealthColors.Pink)
                    }
                }
                Spacer(Modifier.height(10.dp))
                Button(
                    onClick = { showAdd = true },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = HealthColors.Green,
                        contentColor = HealthColors.Background,
                    ),
                ) { Text("Add food") }
            }

            Spacer(Modifier.height(12.dp))
            GlassCard {
                Text("Macros", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                Spacer(Modifier.height(8.dp))
                MacroBar("Protein", proteinTotal, proteinGoal, HealthColors.Pink)
                MacroBar("Carbs", carbsTotal, carbsGoal, HealthColors.Orange)
                MacroBar("Fat", fatTotal, fatGoal, HealthColors.Yellow)
            }

            Spacer(Modifier.height(12.dp))
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MetricRing(
                        progress = if (profile.waterGoalMl > 0) water / profile.waterGoalMl.toFloat() else 0f,
                        color = HealthColors.Blue,
                        modifier = Modifier.size(64.dp),
                        strokeWidth = 7.dp,
                    ) {
                        Text(
                            "${water / 1000.0}".take(4),
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.Blue,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                    Spacer(Modifier.width(14.dp))
                    Column(Modifier.weight(1f)) {
                        Text("Water", style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
                        Text(
                            "$water of ${profile.waterGoalMl} ml",
                            style = MaterialTheme.typography.bodySmall,
                            color = HealthColors.TextMuted,
                        )
                    }
                    Column(horizontalAlignment = Alignment.End) {
                        Row {
                            SmallWaterButton("+250") {
                                scope.launch { repository.addWater(250); version++ }
                            }
                            Spacer(Modifier.width(6.dp))
                            SmallWaterButton("+500") {
                                scope.launch { repository.addWater(500); version++ }
                            }
                        }
                        TextButton(onClick = { scope.launch { repository.addWater(-250); version++ } }) {
                            Text("Undo 250", color = HealthColors.TextMuted, style = MaterialTheme.typography.bodySmall)
                        }
                    }
                }
            }

            Spacer(Modifier.height(12.dp))
            SectionTitle("Today's meals")
            GlassCard(padding = 6.dp) {
                if (meals.isEmpty()) {
                    EmptyHint("Nothing logged yet. Add your first meal.")
                } else {
                    meals.forEach { meal ->
                        Row(
                            Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    meal.name,
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = HealthColors.TextPrimary,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Text(
                                    "${meal.calories} kcal · P ${meal.protein.toInt()}g · C ${meal.carbs.toInt()}g · F ${meal.fat.toInt()}g",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = HealthColors.TextMuted,
                                )
                            }
                            IconButton(onClick = {
                                scope.launch {
                                    repository.deleteMeal(meal.id)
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

    if (showAdd) {
        AlertDialog(
            onDismissRequest = { showAdd = false },
            containerColor = HealthColors.Surface,
            title = { Text("Add food", color = HealthColors.TextPrimary) },
            text = {
                Column {
                    TextInput(name, { name = it.take(60) }, "Food name")
                    Spacer(Modifier.height(8.dp))
                    NumberField(calories, { calories = it }, "Calories (kcal)")
                    Spacer(Modifier.height(8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        NumberField(protein, { protein = it }, "Protein g", Modifier.weight(1f), decimal = true)
                        NumberField(carbs, { carbs = it }, "Carbs g", Modifier.weight(1f), decimal = true)
                        NumberField(fat, { fat = it }, "Fat g", Modifier.weight(1f), decimal = true)
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    val kcal = calories.toIntOrNull() ?: return@TextButton
                    if (name.isBlank()) return@TextButton
                    showAdd = false
                    scope.launch {
                        repository.addMeal(
                            name, kcal,
                            protein.toFloatOrNull() ?: 0f,
                            carbs.toFloatOrNull() ?: 0f,
                            fat.toFloatOrNull() ?: 0f,
                        )
                        name = ""
                        calories = ""
                        protein = ""
                        carbs = ""
                        fat = ""
                        version++
                        onChanged()
                    }
                }) { Text("Save") }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text("Cancel") } },
        )
    }
}

@Composable
private fun MacroBar(label: String, value: Double, goal: Double, color: androidx.compose.ui.graphics.Color) {
    Column(Modifier.padding(vertical = 4.dp)) {
        Row {
            Text(label, style = MaterialTheme.typography.bodySmall, color = HealthColors.TextSecondary)
            Spacer(Modifier.weight(1f))
            Text(
                "${value.toInt()} / ${goal.toInt()} g",
                style = MaterialTheme.typography.bodySmall,
                color = HealthColors.TextMuted,
            )
        }
        Spacer(Modifier.height(4.dp))
        androidx.compose.material3.LinearProgressIndicator(
            progress = { if (goal > 0) (value / goal).toFloat().coerceIn(0f, 1f) else 0f },
            color = color,
            trackColor = HealthColors.Track,
            modifier = Modifier.fillMaxWidth().height(6.dp),
        )
    }
}

@Composable
private fun SmallWaterButton(label: String, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = HealthColors.Blue.copy(alpha = 0.2f),
            contentColor = HealthColors.Blue,
        ),
    ) { Text(label, style = MaterialTheme.typography.bodySmall) }
}
