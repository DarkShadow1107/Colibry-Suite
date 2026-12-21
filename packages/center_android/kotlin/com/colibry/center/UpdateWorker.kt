package com.colibry.center

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.io.IOException
import java.util.concurrent.TimeUnit

class UpdateWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    companion object {
        private const val JOB = "daily-updates"
        fun schedule(context: Context, enabled: Boolean) {
            val work = WorkManager.getInstance(context)
            if (!enabled) {
                work.cancelUniqueWork(JOB)
                return
            }
            val request = PeriodicWorkRequest.Builder(UpdateWorker::class.java, 24, TimeUnit.HOURS)
                .setInitialDelay(24, TimeUnit.HOURS)
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build()
            work.enqueueUniquePeriodicWork(JOB, ExistingPeriodicWorkPolicy.KEEP, request)
        }
    }

    override fun doWork(): Result {
        val context = applicationContext
        val store = Store(context)
        if (!store.prefs.getBoolean("daily", true)) return Result.success()
        try {
            store.refresh()
            val manager = context.getSystemService(NotificationManager::class.java)
            if (!manager.areNotificationsEnabled() || isStopped) return Result.success()
            val rows = store.snapshot()["apps"] as List<*>
            val updates = rows.filterIsInstance<Map<*, *>>().filter {
                it["installed"] != null && it["newer"] == true
            }
            val key = updates.joinToString { "${it["id"]}:${it["availableCode"]}" }
            if (updates.isEmpty()) manager.cancel(1)
            else if (key != store.prefs.getString("notified", null)) {
                manager.createNotificationChannel(NotificationChannel(JOB, "App updates", NotificationManager.IMPORTANCE_DEFAULT))
                val intent = Intent(context, MainActivity::class.java).setAction("updates")
                val pending = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)
                manager.notify(1, Notification.Builder(context, JOB)
                    .setSmallIcon(R.drawable.ic_update)
                    .setContentTitle("Colibry updates available: ${updates.size}")
                    .setContentText(updates.joinToString { it["name"].toString() })
                    .setContentIntent(pending).setAutoCancel(true).build())
            }
            store.prefs.edit().putString("notified", key).apply()
        } catch (_: IOException) {
            if (runAttemptCount < 2) return Result.retry()
        } catch (_: Exception) {
            // The last verified catalog and error remain available in Center.
        }
        return Result.success()
    }
}
