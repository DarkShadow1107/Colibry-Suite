package com.colibry.agent

import android.app.*
import android.content.Context
import android.content.Intent

// The service shares the inference process. Never restart or replay a request.
class ReplyService : Service() {
    override fun onBind(intent: Intent?) = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(ONGOING, notification(this, true, "Working on your request"))
        if (owner == null) stopSelf(startId)
        return START_NOT_STICKY
    }

    companion object {
        private const val ONGOING = 7101
        private const val DONE = 7102
        private var owner: Any? = null

        private fun notification(c: Context, running: Boolean, label: String): Notification {
            val id = if (running) "local_inference" else "reply_ready"
            val manager = c.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(NotificationChannel(id,
                if (running) "Active requests" else "Completed requests",
                if (running) NotificationManager.IMPORTANCE_LOW else NotificationManager.IMPORTANCE_DEFAULT))
            val open = Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return Notification.Builder(c, id).setSmallIcon(android.R.drawable.stat_notify_chat)
                .setContentTitle("Agent").setContentText(label).setOngoing(running).setAutoCancel(!running)
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setContentIntent(PendingIntent.getActivity(c, 0, open, PendingIntent.FLAG_IMMUTABLE)).build()
        }

        fun begin(c: Context): Any? = runCatching {
            c.startForegroundService(Intent(c, ReplyService::class.java))
            Any().also { owner = it }
        }.getOrNull()

        fun finish(c: Context, token: Any?, message: String?) {
            if (token == null || token !== owner) return
            owner = null
            c.stopService(Intent(c, ReplyService::class.java))
            val manager = c.getSystemService(NotificationManager::class.java)
            if (message != null && manager.areNotificationsEnabled()) {
                runCatching { manager.notify(DONE, notification(c, false, message)) }
            }
        }
    }
}
