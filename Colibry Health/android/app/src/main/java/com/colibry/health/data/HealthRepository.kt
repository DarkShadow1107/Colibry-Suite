package com.colibry.health.data

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.net.Uri
import androidx.health.connect.client.records.SleepSessionRecord
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.roundToInt

/**
 * Single gateway to local health data. All database work runs on the IO
 * dispatcher; the UI only ever receives plain Kotlin lists and snapshots.
 */
class HealthRepository private constructor(private val context: Context) {
    private val database = HealthDatabase(context.applicationContext)
    private val prefs = context.getSharedPreferences("health_profile", Context.MODE_PRIVATE)

    companion object {
        @Volatile
        private var instance: HealthRepository? = null

        fun get(context: Context): HealthRepository =
            instance ?: synchronized(this) {
                instance ?: HealthRepository(context.applicationContext).also { instance = it }
            }
    }

    // ---------------------------------------------------------------- profile

    fun profile(): UserProfile = UserProfile(
        name = prefs.getString("name", "") ?: "",
        birthYear = prefs.getInt("birth_year", 0),
        sex = prefs.getString("sex", "female") ?: "female",
        heightCm = prefs.getInt("height_cm", 0),
        weightKg = prefs.getFloat("weight_kg", 0f),
        stepGoal = prefs.getInt("step_goal", 8000),
        waterGoalMl = prefs.getInt("water_goal", 2000),
        calorieGoal = prefs.getInt("calorie_goal", 2000),
        sleepGoalMin = prefs.getInt("sleep_goal", 480),
    )

    fun saveProfile(profile: UserProfile) {
        prefs.edit()
            .putString("name", profile.name)
            .putInt("birth_year", profile.birthYear)
            .putString("sex", profile.sex)
            .putInt("height_cm", profile.heightCm)
            .putFloat("weight_kg", profile.weightKg)
            .putInt("step_goal", profile.stepGoal)
            .putInt("water_goal", profile.waterGoalMl)
            .putInt("calorie_goal", profile.calorieGoal)
            .putInt("sleep_goal", profile.sleepGoalMin)
            .apply()
    }

    private fun setWeight(weight: Float) {
        prefs.edit().putFloat("weight_kg", weight).apply()
    }

    // -------------------------------------------------------------- helpers

    private fun <T> query(
        sql: String,
        args: Array<String>? = null,
        mapper: (Cursor) -> T,
    ): List<T> {
        val cursor = database.readableDatabase.rawQuery(sql, args)
        return cursor.use { c ->
            val result = ArrayList<T>()
            while (c.moveToNext()) result.add(mapper(c))
            result
        }
    }

    private fun insert(table: String, values: ContentValues): Long =
        database.writableDatabase.insert(table, null, values)

    private fun delete(table: String, where: String, args: Array<String>): Int =
        database.writableDatabase.delete(table, where, args)

    private fun startOfDayMillis(date: LocalDate = LocalDate.now()): Long =
        date.atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()

    // ---------------------------------------------------------------- steps

    @Synchronized
    private fun saveStepsSync(
        day: String,
        count: Int,
        distanceM: Double,
        calories: Int,
        activeMinutes: Int,
        fromConnect: Boolean = false,
    ) {
        val previous = query("SELECT count FROM steps WHERE day = ?", arrayOf(day)) {
            it.getInt(0)
        }.firstOrNull()
        if (previous != null && (previous > count || (previous == count && !fromConnect))) return
        val values = ContentValues().apply {
            put("day", day)
            put("count", count)
            put("distance_m", distanceM)
            put("calories", calories)
            put("active_minutes", activeMinutes)
        }
        database.writableDatabase.insertWithOnConflict(
            "steps", null, values, SQLiteDatabase.CONFLICT_REPLACE,
        )
    }

    private fun estimateDistance(steps: Int): Double = steps * 0.78

    private fun estimateCalories(steps: Int, weightKg: Float): Int {
        val weight = if (weightKg > 0f) weightKg else 70f
        return (steps * weight * 0.0005f).roundToInt()
    }

    private fun flushPendingSteps() {
        val pending = StepTracker.takePending(context) ?: return
        val weight = profile().weightKg
        saveStepsSync(
            pending.first,
            pending.second,
            estimateDistance(pending.second),
            estimateCalories(pending.second, weight),
            (pending.second / 110).coerceAtLeast(0),
        )
    }

    suspend fun saveTodaySteps(): Unit = withContext(Dispatchers.IO) {
        flushPendingSteps()
        val count = StepTracker.read(context)
        val weight = profile().weightKg
        saveStepsSync(
            Format.dayKey(), count, estimateDistance(count),
            estimateCalories(count, weight), (count / 110).coerceAtLeast(0),
        )
    }

    suspend fun stepsHistory(days: Int = 30): List<Pair<String, Int>> =
        withContext(Dispatchers.IO) {
            flushPendingSteps()
            query(
                "SELECT day, count FROM steps ORDER BY day DESC LIMIT ?",
                arrayOf(days.toString()),
            ) { it.getString(0) to it.getInt(1) }.reversed()
        }

    suspend fun stepsTotal(): Long = withContext(Dispatchers.IO) {
        query("SELECT COALESCE(SUM(count), 0) FROM steps") { it.getLong(0) }.firstOrNull() ?: 0L
    }

    // ------------------------------------------------------------ heart rate

    suspend fun addHeartRate(
        bpm: Int,
        source: String = "manual",
        at: Long = System.currentTimeMillis(),
    ): Long = withContext(Dispatchers.IO) {
        if (bpm !in 30..250) return@withContext -1L
        insert(
            "heart_rate",
            ContentValues().apply {
                put("at", at)
                put("bpm", bpm.coerceIn(30, 250))
                put("source", source)
            },
        )
    }

    suspend fun latestHeartRate(): Int? = withContext(Dispatchers.IO) {
        query("SELECT bpm FROM heart_rate ORDER BY at DESC LIMIT 1") { it.getInt(0) }
            .firstOrNull()
    }

    suspend fun restingHeartRate(): Int? = withContext(Dispatchers.IO) {
        query("SELECT MIN(bpm) FROM heart_rate WHERE bpm BETWEEN 35 AND 120") { it.getInt(0) }
            .firstOrNull()?.takeIf { it > 0 }
    }

    suspend fun heartRateHistory(limit: Int = 50): List<HeartRateSample> =
        withContext(Dispatchers.IO) {
            query(
                "SELECT id, at, bpm, source FROM heart_rate ORDER BY at DESC LIMIT ?",
                arrayOf(limit.toString()),
            ) { HeartRateSample(it.getLong(0), it.getLong(1), it.getInt(2), it.getString(3)) }
        }

    suspend fun deleteHeartRate(id: Long): Unit = withContext(Dispatchers.IO) {
        delete("heart_rate", "id = ?", arrayOf(id.toString()))
    }

    // ----------------------------------------------------------------- sleep

    suspend fun addSleep(
        start: Long,
        end: Long,
        deep: Int,
        light: Int,
        rem: Int,
        awake: Int,
    ): Long = withContext(Dispatchers.IO) {
        if (end <= start) return@withContext -1L
        insert(
            "sleep",
            ContentValues().apply {
                put("start", start)
                put("end", end)
                put("deep", deep.coerceAtLeast(0))
                put("light", light.coerceAtLeast(0))
                put("rem", rem.coerceAtLeast(0))
                put("awake", awake.coerceAtLeast(0))
            },
        )
    }

    suspend fun sleepHistory(limit: Int = 30): List<SleepEntry> = withContext(Dispatchers.IO) {
        query(
            "SELECT id, start, end, deep, light, rem, awake FROM sleep ORDER BY end DESC LIMIT ?",
            arrayOf(limit.toString()),
        ) {
            SleepEntry(
                it.getLong(0), it.getLong(1), it.getLong(2),
                it.getInt(3), it.getInt(4), it.getInt(5), it.getInt(6),
            )
        }
    }

    suspend fun latestSleep(): SleepEntry? = sleepHistory(1).firstOrNull()

    suspend fun deleteSleep(id: Long): Unit = withContext(Dispatchers.IO) {
        delete("sleep", "id = ?", arrayOf(id.toString()))
    }

    // -------------------------------------------------------------- workouts

    suspend fun addWorkout(
        type: String,
        start: Long,
        end: Long,
        distanceM: Double,
        calories: Int,
        avgBpm: Int,
        maxBpm: Int,
        points: String,
    ): Long = withContext(Dispatchers.IO) {
        insert(
            "workouts",
            ContentValues().apply {
                put("type", type)
                put("start", start)
                put("end", end.coerceAtLeast(start))
                put("distance_m", distanceM.coerceAtLeast(0.0))
                put("calories", calories.coerceAtLeast(0))
                put("avg_bpm", avgBpm.coerceAtLeast(0))
                put("max_bpm", maxBpm.coerceAtLeast(0))
                put("points", points)
            },
        )
    }

    suspend fun workouts(limit: Int = 50): List<WorkoutEntry> = withContext(Dispatchers.IO) {
        query(
            "SELECT id, type, start, end, distance_m, calories, avg_bpm, max_bpm, points " +
                "FROM workouts ORDER BY start DESC LIMIT ?",
            arrayOf(limit.toString()),
        ) {
            WorkoutEntry(
                it.getLong(0), it.getString(1), it.getLong(2), it.getLong(3),
                it.getDouble(4), it.getInt(5), it.getInt(6), it.getInt(7), it.getString(8),
            )
        }
    }

    suspend fun deleteWorkout(id: Long): Unit = withContext(Dispatchers.IO) {
        delete("workouts", "id = ?", arrayOf(id.toString()))
    }

    // --------------------------------------------------------- food and water

    suspend fun addMeal(
        name: String,
        calories: Int,
        protein: Float,
        carbs: Float,
        fat: Float,
    ): Long = withContext(Dispatchers.IO) {
        if (name.isBlank() || calories < 0) return@withContext -1L
        insert(
            "meals",
            ContentValues().apply {
                put("at", System.currentTimeMillis())
                put("name", name.trim())
                put("calories", calories)
                put("protein", protein.coerceAtLeast(0f))
                put("carbs", carbs.coerceAtLeast(0f))
                put("fat", fat.coerceAtLeast(0f))
            },
        )
    }

    suspend fun mealsToday(): List<MealEntry> = withContext(Dispatchers.IO) {
        query(
            "SELECT id, at, name, calories, protein, carbs, fat FROM meals WHERE at >= ? ORDER BY at DESC",
            arrayOf(startOfDayMillis().toString()),
        ) { MealEntry(it.getLong(0), it.getLong(1), it.getString(2), it.getInt(3), it.getFloat(4), it.getFloat(5), it.getFloat(6)) }
    }

    suspend fun deleteMeal(id: Long): Unit = withContext(Dispatchers.IO) {
        delete("meals", "id = ?", arrayOf(id.toString()))
    }

    suspend fun addWater(ml: Int): Long = withContext(Dispatchers.IO) {
        if (ml == 0) return@withContext -1L
        insert(
            "water",
            ContentValues().apply {
                put("at", System.currentTimeMillis())
                put("ml", ml.coerceIn(-2000, 5000))
            },
        )
    }

    suspend fun waterToday(): Int = withContext(Dispatchers.IO) {
        query(
            "SELECT COALESCE(SUM(ml), 0) FROM water WHERE at >= ?",
            arrayOf(startOfDayMillis().toString()),
        ) { it.getInt(0) }.firstOrNull()?.coerceAtLeast(0) ?: 0
    }

    // ------------------------------------------------------------------ body

    suspend fun addBody(weight: Float, bodyFat: Float, waist: Float): Long =
        withContext(Dispatchers.IO) {
            if (weight !in 20f..400f) return@withContext -1L
            setWeight(weight)
            insert(
                "body",
                ContentValues().apply {
                    put("at", System.currentTimeMillis())
                    put("weight", weight)
                    put("body_fat", bodyFat.coerceIn(0f, 75f))
                    put("waist", waist.coerceIn(0f, 300f))
                },
            )
        }

    suspend fun bodyHistory(limit: Int = 90): List<BodyEntry> = withContext(Dispatchers.IO) {
        query(
            "SELECT id, at, weight, body_fat, waist FROM body ORDER BY at ASC LIMIT ?",
            arrayOf(limit.toString()),
        ) { BodyEntry(it.getLong(0), it.getLong(1), it.getFloat(2), it.getFloat(3), it.getFloat(4)) }
    }

    // ----------------------------------------------------------------- cycle

    suspend fun addCycle(start: Long, end: Long?, flow: Int, symptoms: String): Long =
        withContext(Dispatchers.IO) {
            insert(
                "cycle",
                ContentValues().apply {
                    put("start", start)
                    if (end != null) put("end", end) else putNull("end")
                    put("flow", flow.coerceIn(1, 3))
                    put("symptoms", symptoms)
                },
            )
        }

    suspend fun cycleHistory(limit: Int = 24): List<CycleEntry> = withContext(Dispatchers.IO) {
        query(
            "SELECT id, start, end, flow, symptoms FROM cycle ORDER BY start DESC LIMIT ?",
            arrayOf(limit.toString()),
        ) {
            CycleEntry(
                it.getLong(0), it.getLong(1),
                if (it.isNull(2)) null else it.getLong(2),
                it.getInt(3), it.getString(4),
            )
        }
    }

    suspend fun deleteCycle(id: Long): Unit = withContext(Dispatchers.IO) {
        delete("cycle", "id = ?", arrayOf(id.toString()))
    }

    // ----------------------------------------------------------- mindfulness

    suspend fun addMindfulness(minutes: Int, kind: String): Long =
        withContext(Dispatchers.IO) {
            if (minutes <= 0) return@withContext -1L
            insert(
                "mindful",
                ContentValues().apply {
                    put("at", System.currentTimeMillis())
                    put("minutes", minutes)
                    put("kind", kind)
                },
            )
        }

    suspend fun mindfulToday(): Int = withContext(Dispatchers.IO) {
        query(
            "SELECT COALESCE(SUM(minutes), 0) FROM mindful WHERE at >= ?",
            arrayOf(startOfDayMillis().toString()),
        ) { it.getInt(0) }.firstOrNull() ?: 0
    }

    suspend fun mindfulnessHistory(limit: Int = 30): List<MindfulnessEntry> =
        withContext(Dispatchers.IO) {
            query(
                "SELECT id, at, minutes, kind FROM mindful ORDER BY at DESC LIMIT ?",
                arrayOf(limit.toString()),
            ) { MindfulnessEntry(it.getLong(0), it.getLong(1), it.getInt(2), it.getString(3)) }
        }

    // ------------------------------------------------------------ dashboard

    suspend fun dashboard(): DashboardData = withContext(Dispatchers.IO) {
        flushPendingSteps()
        val profile = profile()
        val sensorSteps = StepTracker.read(context)
        val today = Format.dayKey()
        val record = query("SELECT count, distance_m, calories FROM steps WHERE day = ?", arrayOf(today)) {
            Triple(it.getInt(0), it.getDouble(1), it.getInt(2))
        }.firstOrNull()
        val recorded = record?.first ?: 0
        // Health Connect may have seen more steps (a watch) than this phone:
        // keep the larger number instead of adding both and double counting.
        val steps = maxOf(sensorSteps, recorded)
        val weight = profile.weightKg
        if (sensorSteps > recorded) saveStepsSync(
            today, steps, estimateDistance(steps),
            estimateCalories(steps, weight), (steps / 110).coerceAtLeast(0),
        )
        val heartRate = latestHeartRate()
        val resting = restingHeartRate()
        val sleep = latestSleep()
        val water = waterToday()
        val meals = mealsToday()
        val mindful = mindfulToday()
        DashboardData(
            steps = steps,
            stepGoal = profile.stepGoal,
            distanceKm = (record?.takeIf { it.first == steps }?.second ?: estimateDistance(steps)) / 1000.0,
            activeCalories = record?.takeIf { it.first == steps }?.third ?: estimateCalories(steps, weight),
            activeMinutes = (steps / 110).coerceAtLeast(0),
            heartRate = heartRate,
            restingHeartRate = resting,
            sleepMinutes = sleep?.totalMinutes ?: 0,
            sleepScore = sleep?.score ?: 0,
            waterMl = water,
            waterGoalMl = profile.waterGoalMl,
            weightKg = weight.takeIf { it > 0f },
            caloriesEaten = meals.sumOf { it.calories },
            calorieGoal = profile.calorieGoal,
            mindfulMinutes = mindful,
            streak = streak(),
        )
    }

    /** Consecutive days, ending today, that reached the step goal. */
    suspend fun streak(): Int = withContext(Dispatchers.IO) {
        val goal = profile().stepGoal
        val counts = query("SELECT day, count FROM steps ORDER BY day DESC") {
            it.getString(0) to it.getInt(1)
        }.toMap()
        var day = LocalDate.now()
        var streak = 0
        while (true) {
            val count = counts[day.toString()] ?: break
            if (count < goal) break
            streak++
            day = day.minusDays(1)
        }
        streak
    }

    // -------------------------------------------------- Health Connect sync

    fun lastHealthConnectSync(): Long = prefs.getLong("health_connect_synced_at", 0L)

    private val syncLock = Mutex()

    suspend fun syncHealthConnect(force: Boolean = false): Int? = syncLock.withLock {
        if (!force && System.currentTimeMillis() - lastHealthConnectSync() in 0L until 300_000L) {
            return@withLock null
        }
        val imported = HealthConnectManager.importRecent(context) ?: return@withLock null
        if (imported.isEmpty) return@withLock 0
        applyHealthConnect(imported)
    }

    /**
     * Merges records read from Health Connect. Repeated syncs are safe:
     * heart rate and sleep are de-duplicated by their timestamps, weight only
     * when it changed, and steps are never summed with the phone's counter.
     * Returns how many new records were stored.
     */
    private suspend fun applyHealthConnect(
        imported: HealthConnectManager.Imported,
    ): Int = withContext(Dispatchers.IO) {
        var added = 0
        val earliest = imported.heartRates.minOfOrNull { it.first }
        val known = if (earliest == null) mutableSetOf<Long>() else query(
            "SELECT at FROM heart_rate WHERE at >= ?", arrayOf(earliest.toString()),
        ) { it.getLong(0) }.toMutableSet()
        for ((at, bpm) in imported.heartRates) {
            if (bpm !in 30..250) continue
            if (!known.add(at)) continue
            insert(
                "heart_rate",
                ContentValues().apply {
                    put("at", at)
                    put("bpm", bpm)
                    put("source", "Health Connect")
                },
            )
            added++
        }
        for (session in imported.sleepSessions) {
            val start = session.startTime.toEpochMilli()
            val end = session.endTime.toEpochMilli()
            if (end <= start) continue
            val minutes = ((end - start) / 60_000L).toInt().coerceIn(0, 1440)
            if (minutes < 30) continue
            val exists = query(
                "SELECT 1 FROM sleep WHERE start = ? AND end = ? LIMIT 1",
                arrayOf(start.toString(), end.toString()),
            ) { true }.isNotEmpty()
            if (exists) continue
            fun duration(vararg kinds: Int) = (session.stages.sumOf {
                if (it.stage in kinds) it.endTime.toEpochMilli() - it.startTime.toEpochMilli() else 0L
            } / 60_000L).toInt().coerceIn(0, minutes)
            val deep = duration(SleepSessionRecord.STAGE_TYPE_DEEP)
            val rem = duration(SleepSessionRecord.STAGE_TYPE_REM)
            val awake = duration(SleepSessionRecord.STAGE_TYPE_AWAKE,
                SleepSessionRecord.STAGE_TYPE_OUT_OF_BED, SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED)
            insert(
                "sleep",
                ContentValues().apply {
                    put("start", start)
                    put("end", end)
                    put("deep", deep)
                    put("light", (minutes - deep - rem - awake).coerceAtLeast(0))
                    put("rem", rem)
                    put("awake", awake)
                },
            )
            added++
        }
        imported.weightKg?.let { weight ->
            if (weight in 20f..400f) {
                val last = query("SELECT at, weight FROM body ORDER BY at DESC LIMIT 1") {
                    it.getLong(0) to it.getFloat(1)
                }.firstOrNull()
                if (last == null || (imported.weightTime > last.first && kotlin.math.abs(last.second - weight) >= 0.1f)) {
                    insert(
                        "body",
                        ContentValues().apply {
                            put("at", imported.weightTime)
                            put("weight", weight)
                            put("body_fat", 0f)
                            put("waist", 0f)
                        },
                    )
                    setWeight(weight)
                    added++
                }
            }
        }
        for (day in imported.daily) {
            val count = day.steps
            if (day.date == Format.dayKey() && StepTracker.read(context) > count) continue
            val existing = query("SELECT count, distance_m, calories FROM steps WHERE day = ?", arrayOf(day.date)) {
                Triple(it.getInt(0), it.getDouble(1), it.getInt(2))
            }.firstOrNull()
            if (existing != null && existing.first > count) continue
            val distance = day.meters.takeIf { it > 0 } ?: estimateDistance(count)
            val calories = day.kcal.takeIf { it > 0 }?.roundToInt() ?: estimateCalories(count, profile().weightKg)
            if (existing == Triple(count, distance, calories)) continue
            saveStepsSync(day.date, count, distance, calories, count / 110, fromConnect = true)
            added++
        }
        prefs.edit()
            .putLong("health_connect_synced_at", System.currentTimeMillis())
            .apply()
        added
    }

    // --------------------------------------------------------- achievements

    data class Achievement(
        val title: String,
        val description: String,
        val icon: String,
        val unlocked: Boolean,
    )

    suspend fun achievements(): List<Achievement> = withContext(Dispatchers.IO) {
        val totalSteps = stepsTotal()
        val bestDay = query("SELECT COALESCE(MAX(count), 0) FROM steps") { it.getInt(0) }.firstOrNull() ?: 0
        val workouts = query("SELECT COUNT(*), COALESCE(SUM(distance_m), 0) FROM workouts") {
            it.getInt(0) to it.getDouble(1)
        }.firstOrNull() ?: (0 to 0.0)
        val sleepNights = query("SELECT COUNT(*) FROM sleep") { it.getInt(0) }.firstOrNull() ?: 0
        val mindfulSessions = query("SELECT COUNT(*) FROM mindful") { it.getInt(0) }.firstOrNull() ?: 0
        val bestWater = query("SELECT COALESCE(MAX(total), 0) FROM (SELECT SUM(ml) AS total FROM water GROUP BY at / 86400000)") {
            it.getInt(0)
        }.firstOrNull() ?: 0
        listOf(
            Achievement("First steps", "Track your first day", "👟", totalSteps > 0),
            Achievement("10K club", "Walk 10,000 steps in a day", "🏆", bestDay >= 10_000),
            Achievement("Week streak", "Reach your goal 7 days in a row", "🔥", streak() >= 7),
            Achievement("First workout", "Finish one workout", "💪", workouts.first > 0),
            Achievement("Marathon", "Cover 42 km in workouts", "🏃", workouts.second >= 42_000),
            Achievement("Well hydrated", "Reach your water goal", "💧", bestWater >= profile().waterGoalMl),
            Achievement("Good sleeper", "Log seven nights of sleep", "😴", sleepNights >= 7),
            Achievement("Zen mind", "Finish ten mindfulness sessions", "🧘", mindfulSessions >= 10),
        )
    }

    // --------------------------------------------------------- export/import

    suspend fun exportData(uri: Uri): Boolean = withContext(Dispatchers.IO) {
        try {
            val root = JSONObject()
            root.put("schema", 1)
            root.put("exportedAt", System.currentTimeMillis())
            root.put("profile", profileToJson(profile()))
            root.put("steps", dump("SELECT day, count, distance_m, calories, active_minutes FROM steps", listOf("day", "count", "distance_m", "calories", "active_minutes")))
            root.put("heartRate", dump("SELECT at, bpm, source FROM heart_rate ORDER BY at", listOf("at", "bpm", "source")))
            root.put("sleep", dump("SELECT start, end, deep, light, rem, awake FROM sleep ORDER BY start", listOf("start", "end", "deep", "light", "rem", "awake")))
            root.put("workouts", dump("SELECT type, start, end, distance_m, calories, avg_bpm, max_bpm, points FROM workouts ORDER BY start", listOf("type", "start", "end", "distance_m", "calories", "avg_bpm", "max_bpm", "points")))
            root.put("meals", dump("SELECT at, name, calories, protein, carbs, fat FROM meals ORDER BY at", listOf("at", "name", "calories", "protein", "carbs", "fat")))
            root.put("water", dump("SELECT at, ml FROM water ORDER BY at", listOf("at", "ml")))
            root.put("body", dump("SELECT at, weight, body_fat, waist FROM body ORDER BY at", listOf("at", "weight", "body_fat", "waist")))
            root.put("cycle", dump("SELECT start, end, flow, symptoms FROM cycle ORDER BY start", listOf("start", "end", "flow", "symptoms")))
            root.put("mindful", dump("SELECT at, minutes, kind FROM mindful ORDER BY at", listOf("at", "minutes", "kind")))
            val stream = context.contentResolver.openOutputStream(uri) ?: return@withContext false
            stream.use { it.write(root.toString(2).toByteArray()) }
            true
        } catch (error: Exception) {
            false
        }
    }

    private fun dump(sql: String, columns: List<String>): JSONArray {
        val array = JSONArray()
        val cursor = database.readableDatabase.rawQuery(sql, null)
        cursor.use { c ->
            while (c.moveToNext()) {
                val row = JSONObject()
                columns.forEachIndexed { index, column ->
                    when (c.getType(index)) {
                        Cursor.FIELD_TYPE_INTEGER -> row.put(column, c.getLong(index))
                        Cursor.FIELD_TYPE_FLOAT -> row.put(column, c.getDouble(index))
                        Cursor.FIELD_TYPE_NULL -> row.put(column, JSONObject.NULL)
                        else -> row.put(column, c.getString(index))
                    }
                }
                array.put(row)
            }
        }
        return array
    }

    private fun profileToJson(profile: UserProfile) = JSONObject().apply {
        put("name", profile.name)
        put("birthYear", profile.birthYear)
        put("sex", profile.sex)
        put("heightCm", profile.heightCm)
        put("weightKg", profile.weightKg.toDouble())
        put("stepGoal", profile.stepGoal)
        put("waterGoalMl", profile.waterGoalMl)
        put("calorieGoal", profile.calorieGoal)
        put("sleepGoalMin", profile.sleepGoalMin)
    }

    suspend fun importBackup(uri: Uri): Boolean = withContext(Dispatchers.IO) {
        try {
            val text = context.contentResolver.openInputStream(uri)?.use {
                it.readBytes().toString(Charsets.UTF_8)
            } ?: return@withContext false
            val root = JSONObject(text)
            if (root.optInt("schema", 0) != 1) return@withContext false
            val db = database.writableDatabase
            db.beginTransaction()
            try {
                listOf("steps", "heart_rate", "sleep", "workouts", "meals", "water", "body", "cycle", "mindful")
                    .forEach { db.delete(it, null, null) }
                val profileJson = root.optJSONObject("profile")
                if (profileJson != null) {
                    saveProfile(
                        profile().copy(
                            name = profileJson.optString("name", profile().name),
                            birthYear = profileJson.optInt("birthYear", profile().birthYear),
                            sex = profileJson.optString("sex", profile().sex),
                            heightCm = profileJson.optInt("heightCm", profile().heightCm),
                            weightKg = profileJson.optDouble("weightKg", profile().weightKg.toDouble()).toFloat(),
                            stepGoal = profileJson.optInt("stepGoal", profile().stepGoal),
                            waterGoalMl = profileJson.optInt("waterGoalMl", profile().waterGoalMl),
                            calorieGoal = profileJson.optInt("calorieGoal", profile().calorieGoal),
                            sleepGoalMin = profileJson.optInt("sleepGoalMin", profile().sleepGoalMin),
                        )
                    )
                }
                restore(db, root.optJSONArray("steps"), "steps")
                restore(db, root.optJSONArray("heartRate"), "heart_rate")
                restore(db, root.optJSONArray("sleep"), "sleep")
                restore(db, root.optJSONArray("workouts"), "workouts")
                restore(db, root.optJSONArray("meals"), "meals")
                restore(db, root.optJSONArray("water"), "water")
                restore(db, root.optJSONArray("body"), "body")
                restore(db, root.optJSONArray("cycle"), "cycle")
                restore(db, root.optJSONArray("mindful"), "mindful")
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
            true
        } catch (error: Exception) {
            false
        }
    }

    private fun restore(db: SQLiteDatabase, rows: JSONArray?, table: String) {
        if (rows == null) return
        for (index in 0 until rows.length()) {
            val row = rows.optJSONObject(index) ?: continue
            val values = ContentValues()
            row.keys().forEach { key ->
                val value = row.get(key)
                when (value) {
                    is Int -> values.put(key, value)
                    is Long -> values.put(key, value)
                    is Double -> values.put(key, value)
                    is Boolean -> values.put(key, if (value) 1 else 0)
                    JSONObject.NULL -> values.putNull(key)
                    else -> values.put(key, value.toString())
                }
            }
            db.insert(table, null, values)
        }
    }

    suspend fun clearAll(): Unit = withContext(Dispatchers.IO) {
        val db = database.writableDatabase
        listOf("steps", "heart_rate", "sleep", "workouts", "meals", "water", "body", "cycle", "mindful")
            .forEach { db.delete(it, null, null) }
        context.getSharedPreferences(StepTracker.PREFS, Context.MODE_PRIVATE)
            .edit().clear().apply()
        StepTracker.todaySteps.value = 0
    }
}
