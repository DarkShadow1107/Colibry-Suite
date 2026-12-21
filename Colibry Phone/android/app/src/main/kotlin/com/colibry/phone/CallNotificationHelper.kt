package com.colibry.phone

import android.app.ActivityOptions
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.telecom.Call
import android.telecom.TelecomManager
import android.telephony.PhoneNumberUtils
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person
import androidx.core.graphics.drawable.IconCompat

/** The service owns a single persistent card, independent of Flutter visibility. */
object CallNotificationHelper {
    private const val TAG = "ColibryPhone"
    const val INCOMING_CHANNEL_ID = "phone_calls_v4"
    const val DND_CHANNEL_ID = "phone_calls_dnd"
    private const val BANNER_RING_CHANNEL = "phone_calls_banner_ring"
    const val ONGOING_CHANNEL_ID = "phone_calls_ongoing_v4"
    const val NOTIFICATION_ID = 2001
    private const val MISSED_CHANNEL_ID = "phone_missed_calls"
    private const val MISSED_ID = 2004
    private const val CONTENT_REQUEST = 2000
    private const val ANSWER_REQUEST = 2002
    private const val DECLINE_REQUEST = 2003
    private const val END_REQUEST = 2005
    private const val MISSED_CLEAR_REQUEST = 2006
    private const val FULL_SCREEN_REQUEST = 2007
    private const val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    private val LEGACY_CHANNEL_IDS = listOf(
        "phone_calls",
        "phone_calls_ongoing",
        "phone_calls_v2",
        "phone_calls_ongoing_v2",
        "phone_calls_v3",
        "phone_calls_ongoing_v3",
    )

    private fun manager(context: Context) =
        requireNotNull(context.getSystemService(NotificationManager::class.java))

    fun removeLegacyChannels(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = manager(context)
        LEGACY_CHANNEL_IDS.forEach { runCatching { manager.deleteNotificationChannel(it) } }
    }

    @Volatile private var channelsReady = false

    private fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < 26 || channelsReady) return
        val manager = manager(context)
        // The audible channel handles priority filtering and the default
        // Android 16+ ringtone. Local playback uses the silent channel.
        manager.createNotificationChannels(listOf(
            NotificationChannel(BANNER_RING_CHANNEL, "Call banner ringtone", NotificationManager.IMPORTANCE_DEFAULT).apply {
                setSound(Settings.System.DEFAULT_RINGTONE_URI, AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                vibrationPattern = longArrayOf(0, 1000, 1000)
                enableVibration(true)
            },
            NotificationChannel(INCOMING_CHANNEL_ID, "Incoming calls", NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            },
            NotificationChannel(DND_CHANNEL_ID, "Ringing calls", NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(
                    Settings.System.DEFAULT_RINGTONE_URI,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                vibrationPattern = longArrayOf(0, 1000, 1000)
                enableVibration(true)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            },
            NotificationChannel(ONGOING_CHANNEL_ID, "Ongoing calls", NotificationManager.IMPORTANCE_LOW).apply {
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            },
            NotificationChannel(MISSED_CHANNEL_ID, "Missed calls", NotificationManager.IMPORTANCE_DEFAULT).apply {
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            },
        ))
        channelsReady = true
    }

    // Only the explicit, immutable full-screen call intent needs the dialer's
    // background launch privileges. Ordinary taps and actions use their own intents.
    @Suppress("DEPRECATION")
    private fun fullScreenIntent(context: Context, open: Intent): PendingIntent {
        val options = if (Build.VERSION.SDK_INT >= 35) {
            val mode = if (Build.VERSION.SDK_INT >= 36) {
                ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOW_ALWAYS
            } else ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
            ActivityOptions.makeBasic().setPendingIntentCreatorBackgroundActivityStartMode(mode).toBundle()
        } else null
        return PendingIntent.getActivity(context, FULL_SCREEN_REQUEST, open, FLAGS, options)
    }

    fun showMissed(context: Context, count: Int, number: String?, caller: CallerInfo?) {
        try {
            ensureChannels(context)
            val open = Intent(context, MainActivity::class.java).apply {
                action = MissedCallReceiver.OPEN
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val clear = Intent(context, CallActionReceiver::class.java).setAction(MissedCallReceiver.CLEAR)
            val callerText = caller?.name?.takeIf { it.isNotBlank() }
                ?: number?.takeIf { it.isNotBlank() }
                ?: "Unknown caller"
            val card = NotificationCompat.Builder(context, MISSED_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification_call)
                .setColor(0xffde425b.toInt())
                .setCategory("missed_call")
                .setContentTitle(if (count > 1) "$count missed calls" else "Missed call")
                .setContentText(if (count > 1) "Tap to view recent calls" else callerText)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(PendingIntent.getActivity(context, MISSED_ID, open, FLAGS))
                .setDeleteIntent(PendingIntent.getBroadcast(context, MISSED_CLEAR_REQUEST, clear, FLAGS))
            caller?.icon?.let { card.setLargeIcon(it) }
            manager(context).notify(MISSED_ID, card.build())
        } catch (e: Exception) {
            Log.w(TAG, "Unable to show missed call notification: ${e.message}")
        }
    }

    fun cancelMissed(context: Context) {
        try { manager(context).cancel(MISSED_ID) } catch (_: Exception) {}
    }

    /**
     * Post or refresh the one persistent call card. Returns true only when a
     * notification was actually posted (so the caller can fall back to a
     * direct activity launch when notifications are unavailable).
     */
    fun show(
        context: Context, call: Call, fullScreen: Boolean = false,
        ringByChannel: Boolean = false, receivedCall: Boolean = false, banner: Boolean = false,
    ): Boolean {
        if (CallManager.getCurrentCall() !== call || !CallManager.hasLiveCall()) return false
        val token = CallManager.notificationToken(call) ?: return false
        try {
            ensureChannels(context)
            if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
            val incoming = call.state == Call.STATE_RINGING
            val audible = incoming && ringByChannel
            val channelId = when {
                !incoming -> ONGOING_CHANNEL_ID
                banner -> if (audible) BANNER_RING_CHANNEL else ONGOING_CHANNEL_ID
                audible -> DND_CHANNEL_ID
                else -> INCOMING_CHANNEL_ID
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (manager(context).getNotificationChannel(channelId)?.importance == NotificationManager.IMPORTANCE_NONE) {
                    return false
                }
            }

            val details = call.details
            val number = details?.handle?.schemeSpecificPart.orEmpty()
            val caller = CallManager.caller(call)
            val title = caller?.name?.takeIf { it.isNotBlank() }
                ?: details?.callerDisplayName?.takeIf { it.isNotBlank() }
                ?: number.ifBlank { "Unknown caller" }
            val status = when (call.state) {
                Call.STATE_RINGING -> "Incoming call"
                Call.STATE_HOLDING -> "On hold"
                Call.STATE_ACTIVE -> "Ongoing call"
                Call.STATE_SELECT_PHONE_ACCOUNT -> "Choose a SIM"
                else -> "Calling…"
            }
            val subtitle = if (number.isNotBlank() && number != title) "$status · $number" else status
            // Both RemoteViews and CallStyle need EXTRA_PEOPLE for Android's
            // starred-contact and repeat-caller filters. Android records the
            // caller on cancellation, so keep it when the call is answered.
            val callerNumber = if (receivedCall && details?.handlePresentation == TelecomManager.PRESENTATION_ALLOWED &&
                details.handle?.scheme == "tel" && number.any(Char::isDigit) && number !in listOf("-1", "-2", "-3")
            ) PhoneNumberUtils.normalizeNumber(number) else null
            val person = Person.Builder().setName(title).apply {
                if (!callerNumber.isNullOrBlank()) setUri("tel:$callerNumber")
                caller?.icon?.let { setIcon(IconCompat.createWithBitmap(it)) }
            }.build()
            fun buildCard(builder: NotificationCompat.Builder): Notification {
                if (person.uri != null) builder.addPerson(person)
                // FLAG_ONLY_ALERT_ONCE on an insistent update stops Android's
                // looping ringtone. Switching back to a silent channel stops it.
                builder.setOnlyAlertOnce(!audible)
                return builder.build().apply {
                    if (audible) flags = flags or Notification.FLAG_INSISTENT
                }
            }
            val uri = Uri.fromParts("colibry-call", token, null)
            val open = Intent(context, CallActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                data = uri
                putExtra("incoming_call", incoming)
                putExtra("caller_number", number)
                putExtra("caller_name", title)
            }
            val content = PendingIntent.getActivity(context, CONTENT_REQUEST, open, FLAGS)
            fun action(name: String, requestCode: Int) = PendingIntent.getBroadcast(
                context,
                requestCode,
                Intent(context, CallActionReceiver::class.java).setData(uri).setAction(name),
                FLAGS,
            )
            val answerPending = action("ANSWER_CALL", ANSWER_REQUEST)
            val declinePending = action("DECLINE_CALL", DECLINE_REQUEST)
            val endPending = action("END_CALL", END_REQUEST)

            val manager = manager(context)
            val wantsFullScreen = incoming && (fullScreen || CallManager.wantsFullScreen(call))
            // Android 14+ rejects CallStyle unless the notification is tied to
            // a foreground service or carries (or attempted) a full-screen
            // intent. The incoming full-screen path attaches one; when the
            // permission is denied Android drops it and records the attempt.
            // Below API 31 the RemoteViews card with real action buttons is
            // more consistent than AndroidX's pre-CallStyle compatibility path.
            val callStyleAllowed = Build.VERSION.SDK_INT >= 31 &&
                (Build.VERSION.SDK_INT < 34 || wantsFullScreen)
            val useCallStyle = incoming && !banner && callStyleAllowed

            fun buildFallback(): NotificationCompat.Builder {
                val compact = RemoteViews(context.packageName, R.layout.notification_call)
                val expanded = RemoteViews(context.packageName, R.layout.notification_call_expanded)
                val elapsedNow = SystemClock.elapsedRealtime()
                val connectedAt = details?.connectTimeMillis ?: 0L
                val showTimer = !incoming && connectedAt > 0
                val elapsedStart = if (showTimer) {
                    elapsedNow - (System.currentTimeMillis() - connectedAt).coerceIn(0L, elapsedNow)
                } else 0L
                val callerIcon = caller?.icon
                for (view in listOf(compact, expanded)) {
                    val iconView = R.id.notification_icon
                    if (callerIcon != null) {
                        view.setImageViewBitmap(R.id.notification_photo, callerIcon)
                        view.setViewVisibility(R.id.notification_photo, View.VISIBLE)
                        view.setViewVisibility(iconView, View.GONE)
                    } else {
                        view.setImageViewResource(iconView, R.drawable.ic_notification_call)
                        view.setViewVisibility(iconView, View.VISIBLE)
                        view.setViewVisibility(R.id.notification_photo, View.GONE)
                    }
                    view.setTextViewText(R.id.notification_title, title)
                    view.setTextViewText(R.id.notification_subtitle, subtitle)
                    view.setTextViewText(R.id.notification_action_secondary, "Decline")
                    view.setTextViewText(R.id.notification_action_primary, "Answer")
                    view.setTextViewText(R.id.notification_action_end, "End call")
                    view.setViewVisibility(
                        R.id.notification_action_secondary,
                        if (incoming) View.VISIBLE else View.GONE,
                    )
                    view.setViewVisibility(
                        R.id.notification_action_primary,
                        if (incoming) View.VISIBLE else View.GONE,
                    )
                    view.setViewVisibility(
                        R.id.notification_action_end,
                        if (incoming) View.GONE else View.VISIBLE,
                    )
                    view.setOnClickPendingIntent(R.id.notification_action_secondary, declinePending)
                    view.setOnClickPendingIntent(R.id.notification_action_primary, answerPending)
                    view.setOnClickPendingIntent(R.id.notification_action_end, endPending)
                    view.setContentDescription(R.id.notification_action_secondary, "Decline")
                    view.setContentDescription(R.id.notification_action_primary, "Answer")
                    view.setContentDescription(R.id.notification_action_end, "End call")
                    view.setViewVisibility(
                        R.id.notification_chronometer,
                        if (showTimer) View.VISIBLE else View.GONE,
                    )
                    if (showTimer) view.setChronometer(R.id.notification_chronometer, elapsedStart, null, true)
                }
                val builder = NotificationCompat.Builder(context, channelId)
                    .setSmallIcon(R.drawable.ic_notification_call)
                    .setColor(0xff148d79.toInt())
                    .setCategory(NotificationCompat.CATEGORY_CALL)
                    .setContentTitle(title)
                    .setContentText(subtitle)
                    .setContentIntent(content)
                    .setPriority(if (incoming) NotificationCompat.PRIORITY_MAX else NotificationCompat.PRIORITY_DEFAULT)
                    .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                    .setOngoing(true)
                    .setAutoCancel(false)
                    .setSilent(!incoming)
                    .setShowWhen(false)
                    .setCustomContentView(compact)
                    .setCustomBigContentView(expanded)
                if (incoming && !banner) builder.setCustomHeadsUpContentView(expanded)
                if (banner) builder.setPriority(NotificationCompat.PRIORITY_DEFAULT)
                if (wantsFullScreen) builder.setFullScreenIntent(fullScreenIntent(context, open), true)
                // The caller image is already inside RemoteViews. Modern
                // System UI can also render a large icon next to those views.
                if (Build.VERSION.SDK_INT < 31) callerIcon?.let { builder.setLargeIcon(it) }
                return builder
            }

            if (useCallStyle && incoming) {
                val style = NotificationCompat.CallStyle.forIncomingCall(person, declinePending, answerPending)
                    .setAnswerButtonColorHint(0xff14975a.toInt())
                    .setDeclineButtonColorHint(0xffdc354b.toInt())
                val card = NotificationCompat.Builder(context, channelId)
                    .setSmallIcon(R.drawable.ic_notification_call)
                    .setCategory(NotificationCompat.CATEGORY_CALL)
                    .setStyle(style)
                    .setColor(0xff148d79.toInt())
                    .setContentTitle(title)
                    .setContentText(subtitle)
                    .setContentIntent(content)
                    .setPriority(NotificationCompat.PRIORITY_MAX)
                    .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                    .setOngoing(true)
                    .setAutoCancel(false)
                    .setSilent(!incoming)
                    .setShowWhen(false)
                if (wantsFullScreen) card.setFullScreenIntent(fullScreenIntent(context, open), true)
                try {
                    manager.notify(NOTIFICATION_ID, buildCard(card))
                    return true
                } catch (e: Exception) {
                    Log.w(TAG, "CallStyle notification rejected — using fallback card: ${e.message}")
                }
            }

            try {
                manager.notify(NOTIFICATION_ID, buildCard(buildFallback()))
                return true
            } catch (e: Exception) {
                Log.e(TAG, "Unable to post call notification: ${e.message}")
                return false
            }
        } catch (e: Exception) {
            Log.e(TAG, "Unable to build call notification: ${e.message}")
            return false
        }
    }

    fun cancel(context: Context) {
        try { manager(context).cancel(NOTIFICATION_ID) } catch (_: Exception) {}
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                manager(context).activeNotifications
                    .filter {
                        it.id != NOTIFICATION_ID && (
                            it.notification.category == NotificationCompat.CATEGORY_CALL ||
                                (it.notification.channelId?.contains("phone_calls", ignoreCase = true) == true)
                            )
                    }
                    .forEach { manager(context).cancel(it.tag, it.id) }
            } catch (_: Exception) {}
        }
    }
}
