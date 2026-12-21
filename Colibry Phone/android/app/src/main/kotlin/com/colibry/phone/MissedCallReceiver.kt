package com.colibry.phone

import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.provider.CallLog.Calls
import android.telecom.TelecomManager
import android.util.Log
import java.util.concurrent.Executors

/** Telecom sends one count update to the default dialer instead of posting its own card. */
class MissedCallReceiver : BroadcastReceiver() {
    companion object {
        const val CLEAR = "com.colibry.phone.CLEAR_MISSED"
        const val OPEN = "com.colibry.phone.OPEN_MISSED"
        private val worker = Executors.newSingleThreadExecutor()

        /** Clear the unread missed flag because the dialer owns the card. */
        private fun markMissedCallsRead(context: Context) {
            try {
                context.contentResolver.update(
                    Calls.CONTENT_URI,
                    ContentValues().apply { put(Calls.NEW, 0) },
                    "${Calls.TYPE} = ? AND ${Calls.NEW} = 1",
                    arrayOf(Calls.MISSED_TYPE.toString()),
                )
            } catch (e: Exception) {
                Log.w("ColibryPhone", "Unable to mark missed calls as read: ${e.message}")
            }
        }

        fun clear(context: Context) {
            val app = context.applicationContext
            CallNotificationHelper.cancelMissed(app)
            runCatching { app.getSystemService(TelecomManager::class.java)?.cancelMissedCallsNotification() }
            try {
                worker.execute { markMissedCallsRead(app) }
            } catch (_: Exception) {
                markMissedCallsRead(app)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != TelecomManager.ACTION_SHOW_MISSED_CALLS_NOTIFICATION) return
        val count = intent.getIntExtra(TelecomManager.EXTRA_NOTIFICATION_COUNT, 1)
        val number = intent.getStringExtra(TelecomManager.EXTRA_NOTIFICATION_PHONE_NUMBER)
        val pending = goAsync()
        val app = context.applicationContext
        worker.execute {
            try {
                if (count <= 0) {
                    CallNotificationHelper.cancelMissed(app)
                    markMissedCallsRead(app)
                } else {
                    val caller = if (count == 1 && !number.isNullOrBlank()) CallerInfo.lookup(app, number) else null
                    CallNotificationHelper.showMissed(app, count, number, caller)
                }
            } catch (e: Exception) {
                Log.w("ColibryPhone", "Unable to update missed calls", e)
            } finally {
                pending.finish()
            }
        }
    }
}
