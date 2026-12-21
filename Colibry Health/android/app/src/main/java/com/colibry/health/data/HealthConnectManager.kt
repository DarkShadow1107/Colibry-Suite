package com.colibry.health.data

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.request.AggregateRequest
import kotlinx.coroutines.CancellationException
import java.time.ZoneId
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.Instant
import java.time.temporal.ChronoUnit

enum class HealthConnectAvailability { AVAILABLE, UPDATE_REQUIRED, NOT_INSTALLED }

/**
 * Optional bridge to Android Health Connect, which is how watch apps and
 * other trackers share data. Everything is read-only and best effort: if the
 * provider is missing or a permission is denied, the app keeps working with
 * its own sensor data and manual entries.
 */
object HealthConnectManager {
    const val HEALTH_CONNECT_PACKAGE = "com.google.android.apps.healthdata"

    val permissions: Set<String> = setOf(
        HealthPermission.getReadPermission(StepsRecord::class),
        HealthPermission.getReadPermission(DistanceRecord::class),
        HealthPermission.getReadPermission(HeartRateRecord::class),
        HealthPermission.getReadPermission(SleepSessionRecord::class),
        HealthPermission.getReadPermission(WeightRecord::class),
        HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class),
    )

    /** The provider can be in three states, and each needs a different UI. */
    fun availability(context: Context): HealthConnectAvailability = try {
        when (HealthConnectClient.getSdkStatus(context)) {
            HealthConnectClient.SDK_AVAILABLE -> HealthConnectAvailability.AVAILABLE
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED ->
                HealthConnectAvailability.UPDATE_REQUIRED
            else -> HealthConnectAvailability.NOT_INSTALLED
        }
    } catch (_: Exception) {
        HealthConnectAvailability.NOT_INSTALLED
    }

    fun client(context: Context): HealthConnectClient? = try {
        if (availability(context) == HealthConnectAvailability.AVAILABLE) {
            HealthConnectClient.getOrCreate(context)
        } else {
            null
        }
    } catch (_: Exception) {
        null
    }

    suspend fun granted(context: Context): Set<String> = try {
        client(context)?.permissionController?.getGrantedPermissions().orEmpty()
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (_: Exception) {
        emptySet()
    }

    /** Play Store page for installing or updating Health Connect. */
    fun storeIntent(): Intent =
        Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$HEALTH_CONNECT_PACKAGE"))

    /** Web fallback for devices without the Play Store. */
    fun webStoreIntent(): Intent = Intent(
        Intent.ACTION_VIEW,
        Uri.parse("https://play.google.com/store/apps/details?id=$HEALTH_CONNECT_PACKAGE"),
    )

    fun settingsIntent(): Intent = Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)

    data class Day(val date: String, val steps: Int, val meters: Double, val kcal: Double)

    data class Imported(
        val daily: List<Day> = emptyList(),
        val heartRates: List<Pair<Long, Int>> = emptyList(),
        val sleepSessions: List<SleepSessionRecord> = emptyList(),
        val weightKg: Float? = null,
        val weightTime: Long = 0L,
    ) {
        val isEmpty: Boolean
            get() = daily.isEmpty() && heartRates.isEmpty() &&
                sleepSessions.isEmpty() && weightKg == null
    }

    /**
     * Reads the last [days] of every record type the user allowed.
     * Returns null when Health Connect is unavailable, no permission was
     * granted, or the provider rejects the read.
     */
    suspend fun importRecent(context: Context, days: Long = 7): Imported? {
        val client = client(context) ?: return null
        val allowed = granted(context)
        if (allowed.isEmpty()) return null
        val end = Instant.now()
        val start = end.minus(days, ChronoUnit.DAYS)
        val range = TimeRangeFilter.between(start, end)
        // Aggregate by local midnight (including DST changes) so Health Connect
        // can resolve overlapping watch and phone sources. Total calories
        // include resting energy and cannot be used as active calories.
        val daily = mutableListOf<Day>()
        if (HealthPermission.getReadPermission(StepsRecord::class) in allowed) {
            val zone = ZoneId.systemDefault()
            val today = end.atZone(zone).toLocalDate()
            val metrics = buildSet<androidx.health.connect.client.aggregate.AggregateMetric<*>> {
                add(StepsRecord.COUNT_TOTAL)
                if (HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class) in allowed) {
                    add(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL)
                }
                if (HealthPermission.getReadPermission(DistanceRecord::class) in allowed) {
                    add(DistanceRecord.DISTANCE_TOTAL)
                }
            }
            for (offset in 0L until days) {
                val date = today.minusDays(offset)
                val from = date.atStartOfDay(zone).toInstant()
                val until = minOf(end, date.plusDays(1).atStartOfDay(zone).toInstant())
                if (from >= until) continue
                try {
                    val totals = client.aggregate(AggregateRequest(metrics, TimeRangeFilter.between(from, until)))
                    val count = totals[StepsRecord.COUNT_TOTAL] ?: continue
                    if (count in 1L..Int.MAX_VALUE.toLong()) {
                        daily += Day(
                            date.toString(), count.toInt(),
                            totals[DistanceRecord.DISTANCE_TOTAL]?.inMeters ?: 0.0,
                            totals[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]?.inKilocalories ?: 0.0,
                        )
                    }
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    break
                }
            }
        }
        var result = Imported(daily = daily)
        try {
            if (HealthPermission.getReadPermission(HeartRateRecord::class) in allowed) {
                val samples = client.readRecords(
                    ReadRecordsRequest(recordType = HeartRateRecord::class, timeRangeFilter = range, ascendingOrder = false)
                ).records.asSequence().flatMap { record ->
                    record.samples.asReversed().asSequence().map { it.time.toEpochMilli() to it.beatsPerMinute.toInt() }
                }.take(1000).toList()
                result = result.copy(heartRates = samples)
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
        }
        try {
            if (HealthPermission.getReadPermission(SleepSessionRecord::class) in allowed) {
                val sessions = client.readRecords(
                    ReadRecordsRequest(recordType = SleepSessionRecord::class, timeRangeFilter = range, ascendingOrder = false, pageSize = 60)
                ).records
                result = result.copy(sleepSessions = sessions)
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
        }
        try {
            if (HealthPermission.getReadPermission(WeightRecord::class) in allowed) {
                val weight = client.readRecords(
                    ReadRecordsRequest(recordType = WeightRecord::class, timeRangeFilter = range, ascendingOrder = false, pageSize = 1)
                ).records.firstOrNull()
                if (weight != null) result = result.copy(
                    weightKg = weight.weight.inKilograms.toFloat(), weightTime = weight.time.toEpochMilli(),
                )
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
        }
        return result
    }
}
