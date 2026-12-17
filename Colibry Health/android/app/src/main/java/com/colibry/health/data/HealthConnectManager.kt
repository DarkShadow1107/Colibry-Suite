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
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ReadRecordsRequest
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
        HealthPermission.getReadPermission(TotalCaloriesBurnedRecord::class),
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

    data class Imported(
        val steps: Long = 0,
        val distanceM: Double = 0.0,
        val activeCalories: Double = 0.0,
        val heartRates: List<Pair<Long, Int>> = emptyList(),
        val sleepSessions: List<Pair<Long, Long>> = emptyList(),
        val weightKg: Float? = null,
    ) {
        val isEmpty: Boolean
            get() = steps == 0L && heartRates.isEmpty() &&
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
        var result = Imported()
        try {
            if (HealthPermission.getReadPermission(StepsRecord::class) in allowed) {
                val records = client.readRecords(
                    ReadRecordsRequest(recordType = StepsRecord::class, timeRangeFilter = range)
                ).records
                result = result.copy(steps = records.sumOf { it.count })
            }
        } catch (_: Exception) {
        }
        try {
            if (HealthPermission.getReadPermission(DistanceRecord::class) in allowed) {
                val meters = client.readRecords(
                    ReadRecordsRequest(recordType = DistanceRecord::class, timeRangeFilter = range)
                ).records.sumOf { it.distance.inMeters }
                result = result.copy(distanceM = meters)
            }
        } catch (_: Exception) {
        }
        try {
            if (HealthPermission.getReadPermission(TotalCaloriesBurnedRecord::class) in allowed) {
                val kcal = client.readRecords(
                    ReadRecordsRequest(recordType = TotalCaloriesBurnedRecord::class, timeRangeFilter = range)
                ).records.sumOf { it.energy.inKilocalories }
                result = result.copy(activeCalories = kcal)
            }
        } catch (_: Exception) {
        }
        try {
            if (HealthPermission.getReadPermission(HeartRateRecord::class) in allowed) {
                val samples = client.readRecords(
                    ReadRecordsRequest(recordType = HeartRateRecord::class, timeRangeFilter = range)
                ).records.flatMap { record ->
                    record.samples.map { it.time.toEpochMilli() to it.beatsPerMinute.toInt() }
                }
                result = result.copy(heartRates = samples)
            }
        } catch (_: Exception) {
        }
        try {
            if (HealthPermission.getReadPermission(SleepSessionRecord::class) in allowed) {
                val sessions = client.readRecords(
                    ReadRecordsRequest(recordType = SleepSessionRecord::class, timeRangeFilter = range)
                ).records.map {
                    it.startTime.toEpochMilli() to it.endTime.toEpochMilli()
                }
                result = result.copy(sleepSessions = sessions)
            }
        } catch (_: Exception) {
        }
        try {
            if (HealthPermission.getReadPermission(WeightRecord::class) in allowed) {
                val weight = client.readRecords(
                    ReadRecordsRequest(recordType = WeightRecord::class, timeRangeFilter = range)
                ).records.lastOrNull()?.weight?.inKilograms?.toFloat()
                result = result.copy(weightKg = weight)
            }
        } catch (_: Exception) {
        }
        return result
    }
}
