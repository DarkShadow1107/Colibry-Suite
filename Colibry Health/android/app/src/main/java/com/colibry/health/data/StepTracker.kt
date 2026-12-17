package com.colibry.health.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow

/**
 * Today's step count, shared by the foreground step service and the UI.
 *
 * Android's TYPE_STEP_COUNTER reports the total since boot, so the tracker
 * stores the last raw value and accumulates deltas. A reboot (the total
 * suddenly drops) resets the baseline; a day change stashes the finished day
 * so the repository can persist it.
 */
object StepTracker {
    const val PREFS = "health_steps"
    private const val KEY_DAY = "day"
    private const val KEY_STEPS = "steps"
    private const val KEY_LAST_TOTAL = "last_total"
    private const val KEY_PENDING_DAY = "pending_day"
    private const val KEY_PENDING_STEPS = "pending_steps"

    /** Emits today's step count; the service updates it while running. */
    val todaySteps = MutableStateFlow(0)

    fun read(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val steps = if (prefs.getString(KEY_DAY, null) == Format.dayKey()) {
            prefs.getInt(KEY_STEPS, 0)
        } else {
            0
        }
        todaySteps.value = steps
        return steps
    }

    fun onSensorReading(context: Context, total: Float): Int {
        if (total <= 0f) return read(context)
        val value = total.toLong()
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val today = Format.dayKey()
        var day = prefs.getString(KEY_DAY, null)
        var steps = if (day == today) prefs.getInt(KEY_STEPS, 0) else 0
        var last = prefs.getLong(KEY_LAST_TOTAL, -1L)
        if (day != today) {
            if (day != null && steps > 0) {
                prefs.edit()
                    .putString(KEY_PENDING_DAY, day)
                    .putInt(KEY_PENDING_STEPS, steps)
                    .apply()
            }
            day = today
            steps = 0
            last = -1L
        }
        if (last < 0L || value < last) {
            // First reading after install or reboot: start from here.
            last = value
        } else {
            val delta = (value - last).coerceAtMost(20_000L).toInt()
            steps += delta
        }
        prefs.edit()
            .putString(KEY_DAY, today)
            .putInt(KEY_STEPS, steps)
            .putLong(KEY_LAST_TOTAL, value)
            .apply()
        todaySteps.value = steps
        return steps
    }

    /** The day that rolled over since the app last persisted it, if any. */
    fun takePending(context: Context): Pair<String, Int>? {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val day = prefs.getString(KEY_PENDING_DAY, null) ?: return null
        val steps = prefs.getInt(KEY_PENDING_STEPS, 0)
        prefs.edit().remove(KEY_PENDING_DAY).remove(KEY_PENDING_STEPS).apply()
        return day to steps
    }
}
