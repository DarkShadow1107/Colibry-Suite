package com.colibry.phone

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.KeyguardManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.telecom.Call
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat

/**
 * One notification surface for the whole call lifecycle.
 *
 * The notification intentionally uses RemoteViews instead of the platform's
 * default template. It keeps the important call actions visible and gives the
 * user a consistent Zenith card whether the call screen is foregrounded or
 * backgrounded.
 */
object CallNotificationHelper {
    const val INCOMING_CHANNEL_ID = "phone_calls_v4"
    const val ONGOING_CHANNEL_ID = "phone_calls_ongoing_v4"
    const val NOTIFICATION_ID = 2001
    private const val MISSED_CHANNEL_ID = "phone_missed_calls"
    private const val MISSED_ID = 2004

    private val LEGACY_CHANNEL_IDS = listOf(
        "phone_calls",
        "phone_calls_ongoing",
        "phone_calls_v2",
        "phone_calls_ongoing_v2",
        "phone_calls_v3",
        "phone_calls_ongoing_v3"
    )

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java)

        // Remove channels created by earlier notification implementations.
        // This also removes any stale notification that could otherwise remain
        // beside the single v3 Zenith call notification.
        LEGACY_CHANNEL_IDS.forEach { manager.deleteNotificationChannel(it) }

        if (manager.getNotificationChannel(INCOMING_CHANNEL_ID) == null) {
            val incoming = NotificationChannel(
                INCOMING_CHANNEL_ID,
                "Incoming calls",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                // PhoneInCallService owns the ringtone and vibration. Keeping
                // this channel silent prevents Android from alerting a second
                // time for the same incoming call.
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                setBypassDnd(true)
            }
            manager.createNotificationChannel(incoming)
        }

        if (manager.getNotificationChannel(ONGOING_CHANNEL_ID) == null) {
            val ongoing = NotificationChannel(
                ONGOING_CHANNEL_ID,
                "Ongoing calls",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(ongoing)
        }

        if (manager.getNotificationChannel(MISSED_CHANNEL_ID) == null) {
            manager.createNotificationChannel(NotificationChannel(
                MISSED_CHANNEL_ID, "Missed calls", NotificationManager.IMPORTANCE_DEFAULT,
            ))
        }
    }

    fun showMissed(context: Context, caller: String) {
        ensureChannels(context)
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        val pending = PendingIntent.getActivity(context, MISSED_ID, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(context, MISSED_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification_call)
            .setContentTitle("Missed call")
            .setContentText(caller)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
        context.getSystemService(NotificationManager::class.java).notify(MISSED_ID, notification)
    }

    fun show(
        context: Context,
        name: String,
        number: String,
        call: Call,
        photo: Bitmap? = null,
        forceHeadsUp: Boolean = false
    ) {
        // The call screen owns the foreground experience. Notifications are
        // only a background hand-off and must never sit on top of it.
        if (CallManager.getCurrentCall() !== call ||
            call.state == Call.STATE_DISCONNECTED || call.state == Call.STATE_DISCONNECTING) return
        val token = CallManager.notificationToken(call) ?: return
        if (CallActivity.isCallActivityVisible) {
            cancel(context)
            return
        }

        val incoming = call.state == Call.STATE_RINGING
        ensureChannels(context)
        val title = if (name.isNotBlank() && name != number) name else number
        val preference = context
            .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.notification_style", "auto")
        // A full-screen call is launched directly by PhoneInCallService. Its
        // notification must stay quiet so Android does not show a second
        // heads-up/full-screen surface over the call activity.
        val quietIncoming = incoming && !forceHeadsUp && preference != "heads_up"
        val alertingIncoming = incoming && !quietIncoming

        val callIntent = Intent(context, CallActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("incoming_call", incoming)
            putExtra("caller_number", number)
            putExtra("caller_name", title)
            data = Uri.fromParts("colibry-call", token, null)
        }
        val contentPending = PendingIntent.getActivity(
            context,
            2000,
            callIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val answerPending = actionPending(context, "ANSWER_CALL", token, 2002)
        val endPending = actionPending(context, if (incoming) "DECLINE_CALL" else "END_CALL", token, 2003)

        // RemoteViews chronometers use elapsedRealtime, not Unix wall time.
        val elapsedNow = SystemClock.elapsedRealtime()
        val connectedAt = call.details.connectTimeMillis
        val showDuration = !incoming && connectedAt > 0
        val elapsedStart = elapsedNow -
            (System.currentTimeMillis() - connectedAt).coerceIn(0L, elapsedNow)
        val compact = RemoteViews(context.packageName, R.layout.notification_call).apply {
            setImageViewResource(R.id.notification_icon, R.drawable.ic_notification_call)
            if (photo != null) setImageViewBitmap(R.id.notification_icon, photo)
            setTextViewText(R.id.notification_title, if (incoming) "Incoming call" else "Ongoing call")
            setTextViewText(R.id.notification_subtitle, title)
            setTextViewText(R.id.notification_action_secondary, if (incoming) "Decline" else "")
            setTextViewText(R.id.notification_action_primary, if (incoming) "Answer" else "End call")
            setViewVisibility(R.id.notification_action_secondary, if (incoming) View.VISIBLE else View.GONE)
            setOnClickPendingIntent(R.id.notification_action_secondary, if (incoming) endPending else contentPending)
            setOnClickPendingIntent(R.id.notification_action_primary, if (incoming) answerPending else endPending)
            if (showDuration) setChronometer(R.id.notification_chronometer, elapsedStart, null, true)
            setViewVisibility(R.id.notification_chronometer, if (showDuration) View.VISIBLE else View.GONE)
        }

        val expanded = RemoteViews(context.packageName, R.layout.notification_call_expanded).apply {
            setImageViewResource(R.id.notification_icon, R.drawable.ic_notification_call)
            if (photo != null) setImageViewBitmap(R.id.notification_icon, photo)
            setTextViewText(R.id.notification_title, if (incoming) "Incoming call" else "Ongoing call")
            setTextViewText(R.id.notification_subtitle, title)
            setTextViewText(R.id.notification_action_secondary, if (incoming) "Decline" else "")
            setTextViewText(R.id.notification_action_primary, if (incoming) "Answer" else "End call")
            setViewVisibility(R.id.notification_action_secondary, if (incoming) View.VISIBLE else View.GONE)
            setOnClickPendingIntent(R.id.notification_action_secondary, if (incoming) endPending else contentPending)
            setOnClickPendingIntent(R.id.notification_action_primary, if (incoming) answerPending else endPending)
            if (showDuration) setChronometer(R.id.notification_chronometer, elapsedStart, null, true)
            setViewVisibility(R.id.notification_chronometer, if (showDuration) View.VISIBLE else View.GONE)
        }

        val builder = NotificationCompat.Builder(
            context,
            if (alertingIncoming) INCOMING_CHANNEL_ID else ONGOING_CHANNEL_ID
        )
            .setSmallIcon(R.drawable.ic_notification_call)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setPriority(if (alertingIncoming) NotificationCompat.PRIORITY_MAX else NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(!alertingIncoming)
            .setContentIntent(contentPending)
            .setCustomContentView(compact)
            .setCustomBigContentView(expanded)

        val manager = context.getSystemService(NotificationManager::class.java)
        if (alertingIncoming) builder.setCustomHeadsUpContentView(expanded)
        val locked = context.getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == true
        if (alertingIncoming && (preference == "full_screen" || (preference == "auto" && locked)) &&
            (Build.VERSION.SDK_INT < 34 || manager.canUseFullScreenIntent())) {
            builder.setFullScreenIntent(contentPending, true)
        }
        cancelDuplicateCallNotifications(manager)
        manager.notify(NOTIFICATION_ID, builder.build())
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.cancel(NOTIFICATION_ID)
        cancelDuplicateCallNotifications(manager, includeCurrent = true)
    }

    private fun cancelDuplicateCallNotifications(
        manager: NotificationManager,
        includeCurrent: Boolean = false
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return

        // Remove any older call notification posted by this app, while
        // leaving unrelated app notifications untouched. All current call
        // states reuse NOTIFICATION_ID, so only one Zenith call card remains.
        try {
            manager.activeNotifications
                .filter {
                    if (!includeCurrent && it.id == NOTIFICATION_ID) return@filter false
                    if (it.notification.category == NotificationCompat.CATEGORY_CALL) return@filter true
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val channelId = it.notification.channelId
                        return@filter LEGACY_CHANNEL_IDS.contains(channelId) ||
                            channelId?.contains("phone_calls", ignoreCase = true) == true
                    }
                    false
                }
                .forEach { manager.cancel(it.tag, it.id) }
        } catch (_: SecurityException) {
            // Some vendor builds restrict active notification inspection. The
            // shared NOTIFICATION_ID still guarantees normal updates remain
            // consolidated on those devices.
        }
    }

    private fun actionPending(context: Context, action: String, token: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, CallActionReceiver::class.java).apply {
            this.action = action
            data = Uri.fromParts("colibry-call", token, null)
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_IMMUTABLE
        )
    }
}
