package com.colibry.health.data

import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.roundToInt

/** The user's body profile and daily goals, stored in SharedPreferences. */
data class UserProfile(
    val name: String = "",
    val birthYear: Int = 0,
    val sex: String = "female",
    val heightCm: Int = 0,
    val weightKg: Float = 0f,
    val stepGoal: Int = 8000,
    val waterGoalMl: Int = 2000,
    val calorieGoal: Int = 2000,
    val sleepGoalMin: Int = 480,
) {
    val isSet: Boolean
        get() = name.isNotBlank() && birthYear in 1900..2100 &&
            heightCm in 80..250 && weightKg in 20f..400f

    val age: Int
        get() = (LocalDate.now().year - birthYear).coerceIn(0, 130)

    val bmi: Float
        get() = if (heightCm <= 0) 0f else weightKg / ((heightCm / 100f) * (heightCm / 100f))

    val bmiLabel: String
        get() = when {
            bmi <= 0f -> "Add your height"
            bmi < 18.5f -> "Underweight"
            bmi < 25f -> "Healthy"
            bmi < 30f -> "Overweight"
            else -> "Obese"
        }
}

data class HeartRateSample(
    val id: Long,
    val at: Long,
    val bpm: Int,
    val source: String,
)

data class SleepEntry(
    val id: Long,
    val start: Long,
    val end: Long,
    val deepMinutes: Int,
    val lightMinutes: Int,
    val remMinutes: Int,
    val awakeMinutes: Int,
) {
    val totalMinutes: Int get() = deepMinutes + lightMinutes + remMinutes
    val score: Int
        get() {
            if (totalMinutes == 0) return 0
            val durationScore = (totalMinutes / 480f * 70f).coerceAtMost(70f)
            val qualityScore = (deepMinutes + remMinutes) / totalMinutes.toFloat() * 30f
            return (durationScore + qualityScore).roundToInt().coerceIn(1, 100)
        }
}

data class WorkoutEntry(
    val id: Long,
    val type: String,
    val start: Long,
    val end: Long,
    val distanceM: Double,
    val calories: Int,
    val avgBpm: Int,
    val maxBpm: Int,
    val points: String,
) {
    val durationMinutes: Int get() = ((end - start) / 60_000L).toInt().coerceAtLeast(0)
}

data class MealEntry(
    val id: Long,
    val at: Long,
    val name: String,
    val calories: Int,
    val protein: Float,
    val carbs: Float,
    val fat: Float,
)

data class WaterEntry(val id: Long, val at: Long, val ml: Int)

data class BodyEntry(
    val id: Long,
    val at: Long,
    val weight: Float,
    val bodyFat: Float,
    val waist: Float,
)

data class CycleEntry(
    val id: Long,
    val start: Long,
    val end: Long?,
    val flow: Int,
    val symptoms: String,
)

data class MindfulnessEntry(
    val id: Long,
    val at: Long,
    val minutes: Int,
    val kind: String,
)

/** A snapshot for the Today tab. */
data class DashboardData(
    val steps: Int = 0,
    val stepGoal: Int = 8000,
    val distanceKm: Double = 0.0,
    val activeCalories: Int = 0,
    val activeMinutes: Int = 0,
    val heartRate: Int? = null,
    val restingHeartRate: Int? = null,
    val sleepMinutes: Int = 0,
    val sleepScore: Int = 0,
    val waterMl: Int = 0,
    val waterGoalMl: Int = 2000,
    val weightKg: Float? = null,
    val caloriesEaten: Int = 0,
    val calorieGoal: Int = 2000,
    val mindfulMinutes: Int = 0,
    val streak: Int = 0,
)

enum class ExerciseType(val label: String, val met: Float) {
    RUNNING("Running", 9.8f),
    WALKING("Walking", 3.5f),
    CYCLING("Cycling", 7.5f),
    GYM("Strength", 5.0f),
    YOGA("Yoga", 3.0f),
    SWIMMING("Swimming", 8.0f);

    companion object {
        fun fromLabel(label: String): ExerciseType =
            entries.firstOrNull { it.label == label } ?: WALKING
    }
}

object Format {
    private val dateTime = DateTimeFormatter.ofPattern("MMM d, HH:mm", Locale.getDefault())
    private val time = DateTimeFormatter.ofPattern("HH:mm", Locale.getDefault())
    private val day = DateTimeFormatter.ofPattern("EEE, MMM d", Locale.getDefault())

    fun dayKey(date: LocalDate = LocalDate.now()): String = date.toString()

    fun date(epochMillis: Long): String =
        LocalDateTime.ofInstant(java.time.Instant.ofEpochMilli(epochMillis), ZoneId.systemDefault())
            .format(dateTime)

    fun clock(epochMillis: Long): String =
        LocalDateTime.ofInstant(java.time.Instant.ofEpochMilli(epochMillis), ZoneId.systemDefault())
            .format(time)

    fun dayLabel(date: LocalDate): String = date.format(day)

    fun duration(minutes: Int): String {
        val h = minutes / 60
        val m = minutes % 60
        return if (h > 0) "${h}h ${m}m" else "${m}m"
    }

    fun elapsed(millis: Long): String {
        val total = (millis / 1000).toInt().coerceAtLeast(0)
        val h = total / 3600
        val m = (total % 3600) / 60
        val s = total % 60
        return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%02d:%02d".format(m, s)
    }

    fun km(meters: Double): String =
        if (meters < 1000) "${meters.roundToInt()} m" else String.format(Locale.US, "%.2f km", meters / 1000)

    fun parseTime(text: String): LocalTime? {
        val match = Regex("^(\\d{1,2})[:. ]?(\\d{2})$").find(text.trim()) ?: return null
        val hour = match.groupValues[1].toIntOrNull() ?: return null
        val minute = match.groupValues[2].toIntOrNull() ?: return null
        if (hour !in 0..23 || minute !in 0..59) return null
        return LocalTime.of(hour, minute)
    }
}
