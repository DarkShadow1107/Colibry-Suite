package com.colibry.phone

import android.telecom.InCallService
import android.telecom.Call
import android.telecom.CallEndpoint
import android.telecom.DisconnectCause
import android.app.KeyguardManager
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.media.AudioManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.RingtoneManager
import android.media.Ringtone
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.content.Context
import android.Manifest
import android.content.pm.PackageManager
import android.os.PowerManager
import android.net.Uri
import android.provider.ContactsContract
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.util.Log

class PhoneInCallService : InCallService(), SensorEventListener {

    companion object {
        const val CHANNEL_ID = CallNotificationHelper.INCOMING_CHANNEL_ID
        const val NOTIFICATION_ID = CallNotificationHelper.NOTIFICATION_ID
        @Volatile
        var activeCallCount: Int = 0
            private set
    }

    private var ringtone: Ringtone? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var proximityWakeLock: PowerManager.WakeLock? = null
    private var am: AudioManager? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private val handledCalls = mutableSetOf<Call>()
    private val missedCalls = mutableSetOf<Call>()
    private val callCallbacks = mutableMapOf<Call, Call.Callback>()
    private var sensorManager: SensorManager? = null
    private var lastAccelMagnitude: Float? = null
    private var callIsRinging = false
    private var callIsActive = false
    private var quietApplied = false
    private var originalRingVolume: Int? = null
    private var lastIncomingNumber: String? = null
    private var lastIncomingAt: Long = 0L
    private val notificationHandler = Handler(Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()
        try {
            am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            CallManager.setInCallService(this)
            sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
            ensureChannel()
            cancelNotification()
        } catch (e: Exception) {
            // Telecom must keep the service alive even if an optional device
            // service (audio, sensors, or notifications) is unavailable.
            Log.e("FlutterPhone", "InCallService initialization failed: ${e.message}")
        }
    }

    override fun onDestroy() {
        notificationHandler.removeCallbacksAndMessages(null)
        callCallbacks.forEach { (call, callback) ->
            try { call.unregisterCallback(callback) } catch (_: Exception) {}
        }
        callCallbacks.clear()
        try { sensorManager?.unregisterListener(this) } catch (_: Exception) {}
        releaseProximityWakeLock()
        stopRingtone()
        stopVibration()
        releaseWakeLock()
        restoreRingVolume()
        cancelNotification()
        handledCalls.clear()
        missedCalls.clear()
        activeCallCount = 0
        CallManager.clearCalls()
        CallManager.setInCallService(null)
        super.onDestroy()
    }

    private fun ensureChannel() {
        CallNotificationHelper.ensureChannels(this)
    }

    override fun onCallAdded(call: Call) {
        super.onCallAdded(call)
        if (call in callCallbacks) return
        val callback = object : Call.Callback() {
            override fun onStateChanged(call: Call, state: Int) {
                if (call in callCallbacks) handleState(call, state)
            }
        }
        callCallbacks[call] = callback
        CallManager.onCallAdded(call)
        activeCallCount = callCallbacks.size
        registerMotionSensors()

        try {
            call.registerCallback(callback)
        } catch (e: Exception) {
            Log.e("FlutterPhone", "Unable to attach call callback: ${e.message}")
        }
        // Handle calls Telecom delivered already ringing, dialing or active.
        handleState(call, call.state)
    }

    private fun handleIncoming(call: Call) {
        if (!handledCalls.add(call)) return
        val alreadyRinging = callIsRinging
        callIsRinging = true
        quietApplied = false

        val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"

        if (!alreadyRinging) {
            acquireWakeLock()
            startRingtone(number)
            startVibration()
        }

        val name = call.details?.callerDisplayName ?: lookupContact(number) ?: number
        launchUI(call, number, name, incoming = true)
    }

    private fun handleOutgoing(call: Call) {
        if (!handledCalls.add(call)) return
        val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"
        val name = call.details?.callerDisplayName ?: lookupContact(number) ?: number
        launchUI(call, number, name, incoming = false)
    }

    private fun launchUI(call: Call, number: String, name: String, incoming: Boolean) {
        val style = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.notification_style", "auto")
        if (CallManager.getCurrentCall() !== call) return
        val locked = getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == true
        val interactive = getSystemService(PowerManager::class.java)?.isInteractive == true
        val shouldOpenImmediately = !incoming || style == "full_screen" ||
            (style != "heads_up" && (locked || !interactive))

        if (shouldOpenImmediately) {
            val intent = Intent(this, CallActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(if (incoming) "incoming_call" else "outgoing_call", true)
                putExtra("caller_number", number)
                putExtra("caller_name", name)
            }
            try {
                startActivity(intent)
                Log.d("FlutterPhone", "CallActivity launched directly")

                // Let the call activity finish its resume transition before
                // evaluating notification visibility. If it is foreground,
                // CallNotificationHelper cancels the card; if the user is in
                // another app, the same card is retained in the shade.
                notificationHandler.postDelayed({
                    if (call in callCallbacks && CallManager.getCurrentCall() === call) {
                        val state = call.state
                        if (state != Call.STATE_DISCONNECTED && state != Call.STATE_DISCONNECTING) {
                            showNotification(
                                call,
                                name,
                                number,
                                lookupPhoto(number),
                                forceHeadsUp = state == Call.STATE_RINGING,
                            )
                        }
                    }
                }, 350L)
            } catch (e: Exception) {
                Log.w("FlutterPhone", "Direct CallActivity launch blocked — using heads-up notification: ${e.message}")
                showNotification(
                    call,
                    name,
                    number,
                    lookupPhoto(number),
                    forceHeadsUp = incoming
                )
            }
        } else {
            // Heads-up mode intentionally has no call activity until the user
            // taps the custom notification.
            showNotification(
                call,
                name,
                number,
                lookupPhoto(number),
                forceHeadsUp = true
            )
        }
    }

    private fun showNotification(
        call: Call,
        name: String,
        number: String,
        photo: Bitmap?,
        forceHeadsUp: Boolean = false
    ) {
        try {
            CallNotificationHelper.show(
                context = this,
                name = name,
                number = number,
                call = call,
                photo = photo,
                forceHeadsUp = forceHeadsUp
            )
        } catch (e: Exception) {
            // Notification permission/OEM notification restrictions must not
            // crash Telecom's call service. The call screen still works.
            Log.e("FlutterPhone", "Unable to show call notification: ${e.message}")
        }
    }

    override fun onCallRemoved(call: Call) {
        super.onCallRemoved(call)
        callCallbacks.remove(call)?.let { callback ->
            try { call.unregisterCallback(callback) } catch (_: Exception) {}
        }
        activeCallCount = callCallbacks.size
        reportMissedCall(call)
        CallManager.onCallRemoved(call)
        reconcileCallPresentation()
        if (activeCallCount == 0) {
            try { sensorManager?.unregisterListener(this) } catch (_: Exception) {}
            lastAccelMagnitude = null
            callIsRinging = false
            callIsActive = false
            quietApplied = false
            restoreRingVolume()
        }

        handledCalls.remove(call)
        missedCalls.remove(call)

        if (activeCallCount == 0) {
            MainActivity.pendingIncomingCall = null
            MainActivity.pendingOutgoingCall = null
        }
    }

    private fun handleState(call: Call, state: Int) {
        CallManager.onStateChanged(call, state)
        when (state) {
            Call.STATE_RINGING -> handleIncoming(call)
            Call.STATE_DIALING -> handleOutgoing(call)
            Call.STATE_SELECT_PHONE_ACCOUNT -> {
                val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"
                launchUI(call, number, number, incoming = false)
            }
            Call.STATE_DISCONNECTED -> {
                reportMissedCall(call)
                reconcileCallPresentation()
            }
            else -> reconcileCallPresentation()
        }
    }

    override fun onAvailableCallEndpointsChanged(availableEndpoints: MutableList<CallEndpoint>) {
        CallManager.setAvailableEndpoints(availableEndpoints)
    }

    private fun reportMissedCall(call: Call) {
        if (call.state != Call.STATE_DISCONNECTED ||
            call.details?.disconnectCause?.code != DisconnectCause.MISSED ||
            !missedCalls.add(call)) return
        val number = call.details?.handle?.schemeSpecificPart ?: "Unknown caller"
        val name = call.details?.callerDisplayName ?: lookupContact(number) ?: number
        runCatching { CallNotificationHelper.showMissed(this, name) }
    }

    private fun reconcileCallPresentation() {
        callIsRinging = callCallbacks.keys.any { it.state == Call.STATE_RINGING }
        callIsActive = callCallbacks.keys.any { it.state == Call.STATE_ACTIVE }
        updateProximityWakeLock()
        if (!callIsRinging) {
            stopRingtone()
            stopVibration()
            releaseWakeLock()
            restoreRingVolume()
        }
        val call = CallManager.getCurrentCall()
        if (call == null || !CallManager.hasLiveCall()) {
            cancelNotification()
            return
        }
        val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"
        val name = call.details?.callerDisplayName ?: lookupContact(number) ?: number
        showNotification(call, name, number, lookupPhoto(number))
    }

    /**
     * Keeps the screen tied to the proximity sensor for the duration of an
     * active call: off at the ear, on again as soon as the phone is pulled
     * away. This is what lets a locked phone wake straight to the in-call
     * screen so the call can be ended.
     */
    private fun updateProximityWakeLock() {
        val shouldHold = callIsActive
        try {
            if (shouldHold && proximityWakeLock?.isHeld != true) {
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                proximityWakeLock = pm.newWakeLock(
                    PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK,
                    "FlutterPhone::Proximity"
                ).apply {
                    setReferenceCounted(false)
                    acquire()
                }
            } else if (!shouldHold) {
                releaseProximityWakeLock()
            }
        } catch (e: Exception) {
            // Some devices do not expose a proximity sensor; the call still
            // works, the screen simply follows the normal timeout.
            Log.w("FlutterPhone", "Proximity wake lock unavailable: ${e.message}")
            proximityWakeLock = null
        }
    }

    private fun releaseProximityWakeLock() {
        try {
            if (proximityWakeLock?.isHeld == true) proximityWakeLock?.release()
        } catch (_: Exception) {}
        proximityWakeLock = null
    }

    private fun acquireWakeLock() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(
                PowerManager.FULL_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP or PowerManager.ON_AFTER_RELEASE,
                "FlutterPhone::WakeLock"
            )
            wakeLock?.acquire(120_000)
        } catch (_: Exception) {}
    }

    private fun releaseWakeLock() {
        try { if (wakeLock?.isHeld == true) wakeLock?.release() } catch (_: Exception) {}
        wakeLock = null
    }

    private fun startRingtone(number: String) {
        try {
            val ringtonePrefs = getSharedPreferences("phone_prefs", Context.MODE_PRIVATE)
            val bypassDnd = shouldBypassDnd(number)
            val audioAttributes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val builder = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                if (bypassDnd) builder.setFlags(AudioAttributes.FLAG_AUDIBILITY_ENFORCED)
                builder.build()
            } else {
                @Suppress("DEPRECATION")
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            }

            // Request audio focus. Favorite/repeated-call overrides use an
            // enforced ringtone attribute so Android DND can honor the app's
            // explicit exception instead of silently suppressing the call.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(audioAttributes)
                    .setWillPauseWhenDucked(false)
                    .build()
                am?.requestAudioFocus(audioFocusRequest!!)
            }

            // Check for custom ringtone URI from SharedPreferences
            originalRingVolume = am?.getStreamVolume(AudioManager.STREAM_RING)
            if (ringtonePrefs.getBoolean("pocket_mode", false)) {
                val maxVolume = am?.getStreamMaxVolume(AudioManager.STREAM_RING) ?: 0
                if (maxVolume > 0) am?.setStreamVolume(AudioManager.STREAM_RING, maxVolume, 0)
            }
            val customUriStr = ringtonePrefs.getString("custom_ringtone_uri", null)
            val uri = if (customUriStr != null) Uri.parse(customUriStr)
                      else RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)

            ringtone = RingtoneManager.getRingtone(this, uri)
            ringtone?.setAudioAttributes(audioAttributes)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                ringtone?.isLooping = true
            }
            ringtone?.play()
        } catch (_: Exception) {}
    }

    private fun stopRingtone() {
        try { ringtone?.stop() } catch (_: Exception) {}
        ringtone = null
        restoreRingVolume()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest?.let { am?.abandonAudioFocusRequest(it) }
            }
        } catch (_: Exception) {}
        audioFocusRequest = null
    }

    private fun startVibration() {
        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)
                (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            else @Suppress("DEPRECATION") getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                vibrator?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 1000, 1000), 0))
            else @Suppress("DEPRECATION") vibrator?.vibrate(longArrayOf(0, 1000, 1000), 0)
        } catch (_: Exception) {}
    }

    private fun stopVibration() { try { vibrator?.cancel() } catch (_: Exception) {}; vibrator = null }

    private fun shouldBypassDnd(number: String): Boolean {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val favoriteOverride = prefs.getBoolean("flutter.dnd_override_favorites", false) &&
            isFavoriteContact(number)

        val now = System.currentTimeMillis()
        val repeated = lastIncomingNumber == number &&
            lastIncomingAt > 0L && now - lastIncomingAt <= 15 * 60 * 1000L
        lastIncomingNumber = number
        lastIncomingAt = now

        val repeatedOverride = prefs.getBoolean("flutter.dnd_override_repeated", false) && repeated
        return favoriteOverride || repeatedOverride
    }

    private fun isFavoriteContact(number: String): Boolean {
        if (checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
            return false
        }
        val uri = Uri.withAppendedPath(
            ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
            Uri.encode(number)
        )
        return try {
            contentResolver.query(
                uri,
                arrayOf(ContactsContract.Contacts.STARRED),
                null,
                null,
                null
            )?.use { cursor ->
                cursor.moveToFirst() &&
                    cursor.getInt(cursor.getColumnIndexOrThrow(ContactsContract.Contacts.STARRED)) != 0
            } ?: false
        } catch (e: Exception) {
            Log.w("FlutterPhone", "Unable to check favorite caller: ${e.message}")
            false
        }
    }

    private fun cancelNotification() {
        try { CallNotificationHelper.cancel(this) } catch (_: Exception) {}
    }

    private fun lookupContact(number: String): String? {
        if (checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
            return null
        }
        val uri = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number))
        try {
            contentResolver.query(uri, arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) return c.getString(0)
            }
        } catch (_: Exception) {}
        return null
    }

    private fun lookupPhoto(number: String): Bitmap? {
        if (checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
            return null
        }
        val uri = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number))
        try {
            contentResolver.query(uri, arrayOf(ContactsContract.PhoneLookup.PHOTO_URI), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val p = c.getString(0)
                    if (p != null) contentResolver.openInputStream(Uri.parse(p))?.use { return BitmapFactory.decodeStream(it) }
                }
            }
        } catch (_: Exception) {}
        return null
    }

    private fun registerMotionSensors() {
        try {
            val sm = sensorManager ?: return
            sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
                sm.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
            }
        } catch (_: Exception) {}
    }

    private fun restoreRingVolume() {
        try {
            val previous = originalRingVolume
            if (previous != null) am?.setStreamVolume(AudioManager.STREAM_RING, previous, 0)
        } catch (_: Exception) {}
        originalRingVolume = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ACCELEROMETER) return
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]
        val magnitude = kotlin.math.sqrt(x * x + y * y + z * z)
        val prefs = getSharedPreferences("phone_prefs", Context.MODE_PRIVATE)

        if (callIsRinging && !quietApplied && prefs.getBoolean("quiet_ring_on_pickup", false)) {
            val last = lastAccelMagnitude
            if (last != null && kotlin.math.abs(magnitude - last) > 3.5f) {
                try {
                    val current = am?.getStreamVolume(AudioManager.STREAM_RING) ?: 0
                    val quieter = (current * 0.35f).toInt().coerceAtLeast(1)
                    am?.setStreamVolume(AudioManager.STREAM_RING, quieter, 0)
                    quietApplied = true
                } catch (_: Exception) {}
            }
        }

        if (callIsActive && prefs.getBoolean("flip_for_speaker", false) && z < -7.0f) {
            CallManager.toggleSpeaker(true)
        }
        lastAccelMagnitude = magnitude
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
