package com.colibry.phone

import android.telecom.InCallService
import android.telecom.Call
import android.telecom.CallAudioState
import android.telecom.CallEndpoint
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.media.AudioManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.RingtoneManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.content.Context
import android.os.PowerManager
import android.net.Uri
import java.util.concurrent.Executors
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

    private var ringtone: CallRingtone? = null
    private var vibrator: Vibrator? = null
    private val incomingWake by lazy { IncomingCallWake(this) }
    private val banner by lazy { IncomingCallBanner(this) }
    private var proximityWakeLock: PowerManager.WakeLock? = null
    private var proximitySensor: Sensor? = null
    private var proximityEnabled = false
    private var endpointIsEarpiece: Boolean? = null
    private var am: AudioManager? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private val handledCalls = mutableSetOf<Call>()
    private val contactWorker = Executors.newSingleThreadExecutor()
    private val audioWorker = Executors.newSingleThreadExecutor()
    private val queriedNumbers = mutableMapOf<Call, String>()
    private var ringGeneration = 0
    private val callCallbacks = mutableMapOf<Call, Call.Callback>()
    private var sensorManager: SensorManager? = null
    private var quietOnPickup = false
    private var flipForSpeaker = false
    private var pocketMode = false
    private var motionRegistered = false
    private var faceUp = false
    private var restingSince = 0L
    private var motionArmed = false
    private var liftStarted = 0L
    private var uprightSince = 0L
    private var startRoutePending = false
    private var routeWindowCall: Call? = null
    private var endpointIsSpeaker: Boolean? = null
    private var callIsRinging = false
    private var callIsActive = false
    private var quietApplied = false
    private val receivedCalls = mutableSetOf<Call>()
    private var alertingCall: Call? = null
    private var ringByChannel = false
    private var silenced = false
    private val notificationHandler = Handler(Looper.getMainLooper())

    // Telecom reports power/volume silencing here. Screen-off broadcasts
    // also occur for AOD and pocket transitions, without any user action.
    override fun onSilenceRinger() {
        if (!callIsRinging) return
        silenced = true
        incomingWake.end()
        alertingCall?.let { CallManager.requestFullScreen(it, false) }
        stopRingtone()
        stopVibration()
        updateMotionSensors()
        if (ringByChannel) {
            ringByChannel = false
            // Replace the sounding card without cancelling it: Android records
            // a repeat caller when a call notification is cancelled.
            CallManager.getCurrentCall()?.let { if (!showNotification(it)) cancelNotification() }
        }
    }

    override fun onCreate() {
        super.onCreate()
        try {
            am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            CallManager.setInCallService(this)
            sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        } catch (e: Exception) {
            // Telecom must keep the service alive even if an optional device
            // service (audio, sensors, or notifications) is unavailable.
            Log.e("FlutterPhone", "InCallService initialization failed: ${e.message}")
        }
    }

    override fun onDestroy() {
        banner.dismiss()
        contactWorker.shutdownNow()
        audioWorker.shutdownNow()
        notificationHandler.removeCallbacksAndMessages(null)
        callCallbacks.forEach { (call, callback) ->
            try { call.unregisterCallback(callback) } catch (_: Exception) {}
        }
        callCallbacks.clear()
        try { sensorManager?.unregisterListener(this) } catch (_: Exception) {}
        stopProximity()
        stopRingtone()
        stopVibration()
        incomingWake.end()
        cancelNotification()
        handledCalls.clear()
        receivedCalls.clear()
        queriedNumbers.clear()
        activeCallCount = 0
        CallManager.clearCalls()
        CallManager.onCallsFinished?.invoke()
        CallManager.setInCallService(null)
        super.onDestroy()
    }

    override fun onCallAdded(call: Call) {
        super.onCallAdded(call)
        if (call in callCallbacks) return
        if (!CallManager.hasLiveCall()) {
            startRoutePending = true
            routeWindowCall = null
            CallManager.routeChosen = false
            faceUp = false
            val prefs = getSharedPreferences("phone_prefs", Context.MODE_PRIVATE)
            quietOnPickup = prefs.getBoolean("quiet_ring_on_pickup", false)
            flipForSpeaker = prefs.getBoolean("flip_for_speaker", false)
            pocketMode = prefs.getBoolean("pocket_mode", false)
            CallManager.startedLocked = getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == true ||
                getSystemService(PowerManager::class.java)?.isInteractive == false
        }
        val callback = object : Call.Callback() {
            override fun onStateChanged(call: Call, state: Int) {
                if (call in callCallbacks) handleState(call, state)
            }

            override fun onDetailsChanged(call: Call, details: Call.Details) {
                if (call !in callCallbacks) return
                if (call === alertingCall && shouldSilence(details) && !silenced) onSilenceRinger()
                if (banner.owns(call)) banner.refresh()
                resolveCaller(call)
            }
        }
        callCallbacks[call] = callback
        CallManager.onCallAdded(call)
        activeCallCount = callCallbacks.size

        try {
            call.registerCallback(callback)
        } catch (e: Exception) {
            Log.e("FlutterPhone", "Unable to attach call callback: ${e.message}")
        }
        // Handle calls Telecom delivered already ringing, dialing or active.
        handleState(call, call.state)
        resolveCaller(call)
    }

    private fun resolveCaller(call: Call) {
        val number = call.details?.handle?.schemeSpecificPart.orEmpty()
        if (queriedNumbers.put(call, number) == number) return
        if (CallManager.caller(call) != null) CallManager.setCaller(call, null)
        try {
            contactWorker.execute {
                val info = CallerInfo.lookup(applicationContext, number)
                notificationHandler.post {
                    if (queriedNumbers[call] != number || call !in callCallbacks) return@post
                    CallManager.setCaller(call, info)
                    if (banner.owns(call)) banner.refresh()
                    // Reposting an insistent notification can restart the ring
                    // or its full-screen intent. The activity already got the update.
                    if (CallManager.getCurrentCall() === call && info != null &&
                        !(call.state == Call.STATE_RINGING && (ringByChannel || CallManager.wantsFullScreen(call)))) {
                        showNotification(call)
                    }
                }
            }
        } catch (_: Exception) {
            // The service may be tearing down while a contact lookup is queued.
        }
    }

    private fun handleIncoming(call: Call) {
        if (alertingCall === call || CallManager.getCurrentCall() !== call) return
        banner.dismiss()
        stopProximity()
        incomingWake.end()
        receivedCalls.add(call)
        callIsRinging = true
        // ACQUIRE_CAUSES_WAKEUP can change isInteractive immediately, before
        // the keyguard is drawn. Decide which UI to launch before waking.
        val screenOff = incomingWake.isDark()
        val locked = screenOff || getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == true
        if (locked) CallManager.startedLocked = true
        selectRinger(call)
        val fullScreen = !silenced && (screenOff || when (
            getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString("flutter.notification_style", "auto")
        ) {
            "full_screen" -> true
            "heads_up" -> false
            else -> locked
        })
        if (!silenced) incomingWake.begin(fullScreen && locked, pocketMode, onCover = { near ->
            ringtone?.setCovered(near && !quietApplied)
        }) {
            if (!silenced && alertingCall === call && CallManager.getCurrentCall() === call &&
                call.state == Call.STATE_RINGING
            ) {
                val stillDark = incomingWake.isDark()
                incomingWake.wakeDisplay()
                if (stillDark || !CallManager.callWindowFocused) openCallActivity(call, incoming = true)
            }
        }
        if (!locked && !fullScreen && !silenced &&
            getSystemService(NotificationManager::class.java)?.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL) {
            banner.show(call)
        }
        launchUI(call, incoming = true, fullScreen = fullScreen, locked = locked)
        updateMotionSensors()
    }

    private fun shouldSilence(details: Call.Details?): Boolean {
        val extras = details?.extras ?: return false
        return (Build.VERSION.SDK_INT >= 29 && extras.getBoolean(Call.EXTRA_SILENT_RINGING_REQUESTED)) ||
            (Build.VERSION.SDK_INT >= 34 && extras.getBoolean(Call.EXTRA_IS_SUPPRESSED_BY_DO_NOT_DISTURB))
    }

    private fun selectRinger(call: Call) {
        if (alertingCall === call) return
        stopRingtone()
        stopVibration()
        alertingCall = call
        ringByChannel = false
        quietApplied = false
        restingSince = 0L
        motionArmed = false
        liftStarted = 0L
        uprightSince = 0L
        faceUp = false
        silenced = shouldSilence(call.details)
        if (silenced) return
        when (getSystemService(NotificationManager::class.java)?.currentInterruptionFilter) {
            NotificationManager.INTERRUPTION_FILTER_NONE,
            NotificationManager.INTERRUPTION_FILTER_ALARMS -> {
                silenced = true
                return
            }
            NotificationManager.INTERRUPTION_FILTER_PRIORITY -> {
                if (Build.VERSION.SDK_INT >= 26) {
                    ringByChannel = true
                    return
                }
            }
        }
        val mode = am?.ringerMode
        if (mode == AudioManager.RINGER_MODE_SILENT) return
        val custom = getSharedPreferences("phone_prefs", Context.MODE_PRIVATE).getString("custom_ringtone_uri", null)
        // On Android 16+ let System UI own the default ring on the one call
        // notification. Custom tones and volume gestures need a local player.
        if (Build.VERSION.SDK_INT >= 36 && custom.isNullOrBlank() && !quietOnPickup && !pocketMode) {
            ringByChannel = true
            return
        }
        if (mode != AudioManager.RINGER_MODE_VIBRATE) startRingtone()
        startVibration()
    }

    private fun handleOutgoing(call: Call) {
        if (!handledCalls.add(call)) return
        CallManager.requestFullScreen(call, false)
        launchUI(call, incoming = false)
    }

    private fun launchUI(call: Call, incoming: Boolean, fullScreen: Boolean = false, locked: Boolean = false) {
        if (CallManager.getCurrentCall() !== call) return
        // Keep the full-screen/heads-up decision for this ringing call so
        // later caller/photo updates use the same compliant notification style.
        CallManager.requestFullScreen(call, incoming && fullScreen)
        val posted = showNotification(call, incoming && fullScreen)
        if (!posted && ringByChannel && !silenced &&
            getSystemService(NotificationManager::class.java)?.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL) {
            ringByChannel = false
            if (am?.ringerMode == AudioManager.RINGER_MODE_NORMAL) startRingtone()
            if (am?.ringerMode != AudioManager.RINGER_MODE_SILENT) startVibration()
        }
        if (!incoming || (!posted && !silenced && !banner.owns(call))) {
            openCallActivity(call, incoming)
        } else if (fullScreen && !locked) {
            // Give the system full-screen intent first refusal. Only fall back
            // when the call window did not appear (permission or OEM policy).
            notificationHandler.postDelayed({
                if (!silenced && alertingCall === call && call.state == Call.STATE_RINGING &&
                    CallManager.getCurrentCall() === call && !CallManager.callWindowFocused) {
                    openCallActivity(call, true)
                }
            }, 700L)
        }
    }

    private fun openCallActivity(call: Call, incoming: Boolean) {
        val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"
        val name = CallManager.caller(call)?.name ?: call.details?.callerDisplayName ?: number
        val intent = Intent(this, CallActivity::class.java).apply {
            data = Uri.fromParts("colibry-call", CallManager.notificationToken(call) ?: return, null)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(if (incoming) "incoming_call" else "outgoing_call", true)
            putExtra("caller_number", number)
            putExtra("caller_name", name)
        }
        try {
            startActivity(intent)
        } catch (e: Exception) {
            Log.w("FlutterPhone", "Direct CallActivity launch blocked: ${e.message}")
        }
    }

    private fun showNotification(call: Call, fullScreen: Boolean = false): Boolean {
        return try {
            CallNotificationHelper.show(
                this, call, fullScreen,
                ringByChannel = ringByChannel && alertingCall === call,
                receivedCall = call in receivedCalls,
                banner = banner.owns(call),
            )
        } catch (e: Exception) {
            // Notification permission/OEM notification restrictions must not
            // crash Telecom's call service. The call screen still works.
            Log.e("FlutterPhone", "Unable to show call notification: ${e.message}")
            false
        }
    }

    override fun onCallRemoved(call: Call) {
        super.onCallRemoved(call)
        callCallbacks.remove(call)?.let { callback ->
            try { call.unregisterCallback(callback) } catch (_: Exception) {}
        }
        activeCallCount = callCallbacks.size
        queriedNumbers.remove(call)
        CallManager.onCallRemoved(call)
        reconcileCallPresentation()
        updateProximity()
        updateMotionSensors()
        preferHandset()
        if (activeCallCount == 0) {
            try { sensorManager?.unregisterListener(this) } catch (_: Exception) {}
            motionRegistered = false
            endpointIsEarpiece = null
            endpointIsSpeaker = null
            CallManager.updateSpeaker(false)
            callIsRinging = false
            callIsActive = false
            quietApplied = false
        }

        handledCalls.remove(call)
        receivedCalls.remove(call)
    }

    private fun handleState(call: Call, state: Int) {
        if (state != Call.STATE_RINGING) CallManager.requestFullScreen(call, false)
        CallManager.onStateChanged(call, state)
        if (call === alertingCall && state != Call.STATE_RINGING) endIncomingAlert()
        when (state) {
            Call.STATE_RINGING -> handleIncoming(call)
            Call.STATE_DIALING -> handleOutgoing(call)
            Call.STATE_SELECT_PHONE_ACCOUNT -> launchUI(call, incoming = false)
            Call.STATE_CONNECTING -> {
                if (Build.VERSION.SDK_INT >= 29 && call.details?.callDirection == Call.Details.DIRECTION_OUTGOING) {
                    handleOutgoing(call)
                } else reconcileCallPresentation()
            }
            else -> reconcileCallPresentation()
        }
        // Dialing and connecting can skip reconcileCallPresentation entirely.
        // For answered calls, release the incoming display lock first.
        updateProximity()
        updateMotionSensors()
        preferHandset()
    }

    override fun onCallEndpointChanged(callEndpoint: CallEndpoint) {
        endpointIsSpeaker = if (callEndpoint.endpointType == CallEndpoint.TYPE_UNKNOWN) null
            else callEndpoint.endpointType == CallEndpoint.TYPE_SPEAKER
        endpointIsSpeaker?.let(CallManager::updateSpeaker)
        endpointIsEarpiece = when (callEndpoint.endpointType) {
            CallEndpoint.TYPE_UNKNOWN -> null
            CallEndpoint.TYPE_EARPIECE -> true
            else -> false
        }
        preferHandset()
        updateProximity()
    }

    @Suppress("OVERRIDE_DEPRECATION")
    override fun onCallAudioStateChanged(audioState: CallAudioState) {
        // Android 8-13 and devices that still report legacy routes.
        if (endpointIsSpeaker == null) CallManager.updateSpeaker(audioState.route == CallAudioState.ROUTE_SPEAKER)
        preferHandset()
        updateProximity()
    }

    override fun onAvailableCallEndpointsChanged(availableEndpoints: MutableList<CallEndpoint>) {
        CallManager.setAvailableEndpoints(availableEndpoints)
        preferHandset()
    }

    @Suppress("DEPRECATION")
    private fun preferHandset() {
        if (!startRoutePending || CallManager.routeChosen) return
        val state = CallManager.getCurrentCall()?.state
        if (state != Call.STATE_ACTIVE && state != Call.STATE_DIALING) return
        if (state == Call.STATE_ACTIVE && routeWindowCall == null) {
            val call = CallManager.getCurrentCall() ?: return
            routeWindowCall = call
            // Some devices report the ringing endpoint first, then switch to
            // speaker shortly after answer. Bound correction to startup.
            notificationHandler.postDelayed({
                if (routeWindowCall === call) {
                    startRoutePending = false
                    routeWindowCall = null
                }
            }, 1800L)
        }
        val speaker = endpointIsSpeaker ?: when (callAudioState?.route) {
            null, 0 -> return
            CallAudioState.ROUTE_SPEAKER -> true
            else -> false
        }
        // Keep existing headset and Bluetooth routes. Never fight a user
        // route selection or repeat the request on every endpoint callback.
        if (speaker) {
            startRoutePending = false
            if (!CallManager.toggleSpeaker(false, initial = true)) startRoutePending = true
        }
    }

    private fun endIncomingAlert() {
        banner.dismiss()
        alertingCall = null
        ringByChannel = false
        callIsRinging = false
        stopRingtone()
        stopVibration()
        incomingWake.end()
        quietApplied = false
        motionArmed = false
        restingSince = 0L
    }

    private fun reconcileCallPresentation() {
        callIsRinging = callCallbacks.keys.any { it.state == Call.STATE_RINGING }
        callIsActive = callCallbacks.keys.any { it.state == Call.STATE_ACTIVE }
        if (!callIsRinging && alertingCall != null) endIncomingAlert()
        val call = CallManager.getCurrentCall()
        if (call == null || !CallManager.hasLiveCall()) {
            cancelNotification()
            CallManager.onCallsFinished?.invoke()
            return
        }
        if (call.state == Call.STATE_RINGING && alertingCall !== call) {
            handleIncoming(call)
            return
        }
        if (call.state != Call.STATE_RINGING && !showNotification(call)) cancelNotification()
    }

    @Suppress("DEPRECATION")
    private fun updateProximity() {
        val handsetCall = callCallbacks.keys.any {
            it.state == Call.STATE_ACTIVE || it.state == Call.STATE_DIALING ||
                it.state == Call.STATE_CONNECTING
        }
        val earpiece = endpointIsEarpiece ?: when (callAudioState?.route) {
            null, 0, CallAudioState.ROUTE_EARPIECE -> true
            else -> false
        }
        val enabled = handsetCall && earpiece && !callIsRinging
        if (enabled == proximityEnabled) return
        if (!enabled) {
            stopProximity()
            return
        }
        proximityEnabled = true
        // Android owns the physical display, including waking it on "far".
        val level = PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK
        try {
            val pm = getSystemService(PowerManager::class.java)
            if (pm != null && pm.isWakeLockLevelSupported(level)) {
                proximityWakeLock = pm.newWakeLock(level, "FlutterPhone::Proximity").apply {
                    setReferenceCounted(false)
                    acquire()
                }
            }
        } catch (e: Exception) {
            Log.w("FlutterPhone", "Proximity wake lock unavailable", e)
        }
        // Also guard the call window on devices that report distance but
        // ignore the screen-off lock or take time to blank the panel.
        try {
            val sm = sensorManager ?: return
            val sensor = sm.getDefaultSensor(Sensor.TYPE_PROXIMITY) ?: return
            if (sm.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL)) {
                proximitySensor = sensor
            }
        } catch (e: Exception) {
            Log.w("FlutterPhone", "Proximity sensor unavailable", e)
        }
    }

    private fun stopProximity() {
        proximityEnabled = false
        proximitySensor?.let { sensor -> runCatching { sensorManager?.unregisterListener(this, sensor) } }
        proximitySensor = null
        CallManager.earCovered = false
        try {
            if (proximityWakeLock?.isHeld == true) proximityWakeLock?.release()
        } catch (_: Exception) {}
        proximityWakeLock = null
    }

    private fun startRingtone() {
        val generation = ++ringGeneration
        val boost = pocketMode
        try {
            audioWorker.execute {
                val custom = runCatching {
                    getSharedPreferences("phone_prefs", Context.MODE_PRIVATE)
                        .getString("custom_ringtone_uri", null)?.takeIf { it.isNotBlank() }?.let(Uri::parse)
                }.getOrNull()
                // Both getRingtone and changing audio attributes can synchronously
                // prepare a MediaPlayer. Keep this off the call window's thread.
                val attributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val defaultUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                val prepared = listOfNotNull(custom, defaultUri).distinct().firstNotNullOfOrNull { uri ->
                    runCatching {
                        CallRingtone.prepare(this, uri, attributes, boost)
                    }.onFailure { Log.w("FlutterPhone", "Ringtone preparation failed", it) }.getOrNull()
                }
                notificationHandler.post {
                    if (generation != ringGeneration || !callIsRinging || silenced) {
                        runCatching { prepared?.stop() }
                        return@post
                    }
                    if (prepared == null) {
                        useChannelFallback()
                    } else {
                        playRingtone(prepared, attributes)
                        notificationHandler.postDelayed({
                            if (generation == ringGeneration && ringtone === prepared &&
                                !runCatching { prepared.isPlaying }.getOrDefault(true)) useChannelFallback()
                        }, 900L)
                    }
                }
            }
        } catch (_: Exception) {
            // Service teardown can race with a new ringing call notification.
        }
    }

    private fun useChannelFallback() {
        val call = alertingCall ?: return
        if (Build.VERSION.SDK_INT < 26 || silenced || ringByChannel || call.state != Call.STATE_RINGING ||
            am?.ringerMode != AudioManager.RINGER_MODE_NORMAL || (am?.getStreamVolume(AudioManager.STREAM_RING) ?: 0) <= 0) return
        stopRingtone()
        ringByChannel = true
        if (showNotification(call)) stopVibration() else ringByChannel = false
    }

    private fun playRingtone(prepared: CallRingtone, audioAttributes: AudioAttributes) {
        // Audio focus and pocket volume are optional: an OEM restriction on
        // either must not abort playback of an otherwise permitted ringtone.
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(audioAttributes)
                    .setWillPauseWhenDucked(false)
                    .build()
                audioFocusRequest?.let { am?.requestAudioFocus(it) }
            }
        }.onFailure { Log.w("FlutterPhone", "Ringtone audio focus unavailable", it) }
        try {
            runCatching { ringtone?.stop() }
            ringtone = prepared
            prepared.setCovered(incomingWake.covered)
            prepared.play()
        } catch (e: Exception) {
            Log.w("FlutterPhone", "Ringtone playback failed", e)
            stopRingtone()
            useChannelFallback()
        }
    }

    private fun stopRingtone() {
        ringGeneration++
        try { ringtone?.stop() } catch (_: Exception) {}
        ringtone = null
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

    private fun cancelNotification() {
        try { CallNotificationHelper.cancel(this) } catch (_: Exception) {}
    }

    private fun updateMotionSensors() {
        val needed = (callIsRinging && !silenced && !ringByChannel && quietOnPickup && !quietApplied) ||
            (callIsActive && !callIsRinging && flipForSpeaker)
        if (motionRegistered == needed) return
        faceUp = false
        motionArmed = false
        restingSince = 0L
        try {
            val sm = sensorManager ?: return
            sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
                if (needed) motionRegistered = sm.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
                else {
                    sm.unregisterListener(this, it)
                    motionRegistered = false
                }
            }
        } catch (_: Exception) {}
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type == Sensor.TYPE_PROXIMITY) {
            if (!proximityEnabled || event.sensor !== proximitySensor) return
            val distance = event.values[0]
            // Binary proximity sensors report their maximum range for "far".
            CallManager.earCovered = distance >= 0f && distance < minOf(5f, event.sensor.maximumRange)
            return
        }
        if (!motionRegistered || event.sensor.type != Sensor.TYPE_ACCELEROMETER) return
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]
        if (callIsRinging && ringtone != null && !quietApplied && quietOnPickup) {
            // Require a stable rest, upward acceleration and then a sustained
            // change of angle. Tilting a phone already in use is insufficient.
            val now = event.timestamp
            val magnitude = kotlin.math.sqrt(x * x + y * y + z * z)
            if (liftStarted != 0L && now - liftStarted > 1_800_000_000L) {
                liftStarted = 0L
                uprightSince = 0L
                motionArmed = false
                restingSince = 0L
            }
            val flat = kotlin.math.abs(z) > 9.1f && magnitude in 9.2f..10.4f
            if (flat) {
                if (restingSince == 0L) restingSince = now
                if (now - restingSince >= 450_000_000L) motionArmed = true
            } else if (motionArmed && liftStarted == 0L) {
                if (kotlin.math.abs(z) > 8f && magnitude > 10.6f) liftStarted = now
                else if (kotlin.math.abs(z) < 8f) motionArmed = false
                restingSince = 0L
            } else restingSince = 0L
            if (liftStarted != 0L && kotlin.math.abs(z) < 6f && magnitude in 8f..12f) {
                if (uprightSince == 0L) uprightSince = now
            } else uprightSince = 0L
            if (uprightSince != 0L && now - uprightSince >= 150_000_000L) {
                try {
                    ringtone?.quiet()
                    quietApplied = true
                    updateMotionSensors()
                } catch (_: Exception) {}
            }
        }

        if (callIsActive && !callIsRinging && flipForSpeaker && !CallManager.earCovered) {
            if (z > 7f) faceUp = true
            if (faceUp && z < -7f) {
                faceUp = false
                if (endpointIsEarpiece ?: (callAudioState?.route == CallAudioState.ROUTE_EARPIECE)) {
                    CallManager.toggleSpeaker(true)
                }
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
