package com.colibry.phone

import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.telecom.Call
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager
import io.flutter.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Separate Activity for phone calls.
 * Runs in its own task/instance, separate from the main Phone app.
 * This allows the call screen to appear as a separate window like Samsung's phone app.
 *
 * This is the "call entity" - it only shows call-related screens (dialing, incoming,
 * connected, ended). It cannot access favorites, settings, or any other main app screens.
 * It self-terminates when the call ends.
 *
 * When the user backgrounds this activity during an active call, an ongoing notification
 * with chronometer is shown. Tapping the notification brings this activity back to front.
 */
class CallActivity : FlutterActivity() {
    companion object {
        const val CALL_INTENT_CHANNEL = "com.colibry.phone/call_intent"
        const val CALL_CHANNEL = "com.colibry.phone/calls"
        const val CALL_EVENTS = "com.colibry.phone/call_events"
        private const val TAG = "CallActivity"

        const val CHANNEL_ID = CallNotificationHelper.ONGOING_CHANNEL_ID
        const val NOTIFICATION_ID = CallNotificationHelper.NOTIFICATION_ID

        @Volatile
        var pendingNumber: String? = null
        @Volatile
        var pendingName: String? = null
        @Volatile
        var pendingIsIncoming: Boolean = true

        @Volatile
        var isCallActivityVisible: Boolean = false
        @Volatile
        var callStartTime: Long = 0L
        @Volatile
        var activeCallName: String = ""
        @Volatile
        var activeCallNumber: String = ""
    }

    private var callChannel: MethodChannel? = null
    private var intentChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var hasNotifiedActiveCall: Boolean = false
    private var accountPrompt: AlertDialog? = null
    private var promptedCall: Call? = null
    private val updateVisibleCall: () -> Unit = {
        val current = CallManager.getCurrentCall()
        if (current != null) {
            handleIntent(intent)
            sendCallDataToFlutter()
        }
        if (current?.state == Call.STATE_SELECT_PHONE_ACCOUNT) offerPhoneAccount()
        else dismissAccountPrompt()
    }

    override fun getDartEntrypointFunctionName(): String {
        val name = super.getDartEntrypointFunctionName()
        Log.d(TAG, "getDartEntrypointFunctionName: manifest=$name, returning callEntrypoint")
        return "callEntrypoint"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.d(TAG, "CallActivity onCreate called")
        // Store intent data in static vars — Flutter will pull via getCallIntent
        // during callEntrypoint. Do NOT try to push to Flutter here because
        // the engine's method channel handler is not configured yet.
        handleIntent(intent)
        setupLockScreenFlags()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        Log.d(TAG, "CallActivity new intent received")
        handleIntent(intent)
        offerPhoneAccount()
        // Engine is already running, so we can push the new data to Flutter now.
        sendCallDataToFlutter()
    }

    override fun onPause() {
        super.onPause()
        isCallActivityVisible = false
        if (CallManager.onVisibleCallChanged === updateVisibleCall) CallManager.onVisibleCallChanged = null
        dismissAccountPrompt()

        if (CallManager.hasLiveCall()) {
            showOngoingNotification()
        }
    }

    override fun onResume() {
        super.onResume()
        val token = intent.data?.takeIf { it.scheme == "colibry-call" }?.schemeSpecificPart
        if (token != null && !CallManager.hasLiveCall()) {
            finishAndRemoveTask()
            return
        }
        isCallActivityVisible = true
        CallManager.onVisibleCallChanged = updateVisibleCall
        hasNotifiedActiveCall = false
        if (CallManager.hasLiveCall()) {
            // The call screen is the only foreground call surface. Remove
            // any background card that was posted during the transition.
            try { CallNotificationHelper.cancel(this) } catch (_: Exception) {}
            updateVisibleCall()
        }
    }

    private fun sendCallDataToFlutter() {
        val engine = flutterEngine ?: return
        try {
            val ch = MethodChannel(engine.dartExecutor.binaryMessenger, CALL_INTENT_CHANNEL)
            ch.invokeMethod("setCallIntent", mapOf(
                "number" to pendingNumber,
                "name" to pendingName,
                "incoming" to pendingIsIncoming,
                "callId" to CallManager.getCurrentCall()?.let(CallManager::notificationToken),
            ))
            Log.d(TAG, "Sent setCallIntent to Flutter: number=$pendingNumber, incoming=$pendingIsIncoming")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending call data to Flutter: ${e.message}")
        }
    }

    private fun handleIntent(intent: Intent) {
        val call = CallManager.getCurrentCall()
        if (call != null) {
            val details = call.details
            val number = details?.handle?.schemeSpecificPart ?: "Unknown"
            val matchesIntent = intent.getStringExtra("caller_number") == number
            pendingNumber = number
            pendingName = details?.callerDisplayName
                ?: intent.getStringExtra("caller_name")?.takeIf { matchesIntent } ?: number
            pendingIsIncoming = if (Build.VERSION.SDK_INT >= 29) {
                details?.callDirection == Call.Details.DIRECTION_INCOMING
            } else call.state == Call.STATE_RINGING || (matchesIntent && intent.getBooleanExtra("incoming_call", false))
            activeCallName = pendingName.orEmpty()
            activeCallNumber = number
            return
        }
        if (intent.data?.scheme == "colibry-call") return
        if (!intent.hasExtra("caller_number") && !intent.hasExtra("incoming_call") && !intent.hasExtra("outgoing_call")) return

        val isIncoming = intent.getBooleanExtra("incoming_call", false)
        val isOutgoing = intent.getBooleanExtra("outgoing_call", false)

        pendingIsIncoming = if (isOutgoing) false else isIncoming
        pendingNumber = intent.getStringExtra("caller_number") ?: "Unknown"
        pendingName = intent.getStringExtra("caller_name") ?: pendingNumber ?: "Unknown"

        if (!isIncoming && !isOutgoing) {
            pendingIsIncoming = true
        }

        Log.d(TAG, "handleIntent: number=$pendingNumber, name=$pendingName, incoming=$pendingIsIncoming")

        if (isOutgoing) {
            callStartTime = System.currentTimeMillis()
            activeCallName = pendingName ?: ""
            activeCallNumber = pendingNumber ?: ""
        }
        // Do NOT call sendCallDataToFlutter() here — the caller decides when
        // the Flutter engine is ready to receive it.
    }

    @Suppress("DEPRECATION")
    private fun offerPhoneAccount() {
        val call = CallManager.getCurrentCall()?.takeIf { it.state == Call.STATE_SELECT_PHONE_ACCOUNT } ?: return
        if (!isCallActivityVisible || call === promptedCall) return
        val telecom = getSystemService(TelecomManager::class.java) ?: return
        val accounts = runCatching {
            call.details?.extras?.getParcelableArrayList<PhoneAccountHandle>(Call.AVAILABLE_PHONE_ACCOUNTS)
                ?: telecom.callCapablePhoneAccounts
        }.getOrElse { emptyList() }
        if (accounts.isEmpty()) return
        dismissAccountPrompt()
        promptedCall = call
        val labels = accounts.mapIndexed { index, handle ->
            runCatching { telecom.getPhoneAccount(handle)?.label }.getOrNull() ?: "Phone account ${index + 1}"
        }.toTypedArray()
        accountPrompt = AlertDialog.Builder(this)
            .setTitle("Choose a SIM for this call")
            .setItems(labels) { _, index ->
                if (call.state == Call.STATE_SELECT_PHONE_ACCOUNT) call.phoneAccountSelected(accounts[index], false)
            }
            .setNegativeButton("Cancel") { _, _ ->
                if (call.state == Call.STATE_SELECT_PHONE_ACCOUNT) call.disconnect()
            }
            .setOnCancelListener {
                if (call.state == Call.STATE_SELECT_PHONE_ACCOUNT) call.disconnect()
            }
            .show()
    }

    private fun dismissAccountPrompt() {
        accountPrompt?.dismiss()
        accountPrompt = null
        promptedCall = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Log.d(TAG, "configureFlutterEngine: starting channel setup")

        callChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_CHANNEL)
        callChannel?.setMethodCallHandler { call, result ->
            Log.d(TAG, "callChannel method: ${call.method}")
            when (call.method) {
                "answerCall" -> result.success(CallManager.answerCall())
                "rejectCall" -> result.success(CallManager.rejectCall())
                "endCall" -> result.success(CallManager.endCall())
                "makeCall" -> {
                    val number = call.argument<String>("number")
                    if (number != null) {
                        result.success(placePhoneCall(number))
                    } else result.error("INVALID_NUMBER", "Phone number required", null)
                }
                "sendDtmf" -> {
                    val digit = call.argument<String>("digit")
                    if (digit != null && digit.isNotEmpty()) { CallManager.sendDtmf(digit[0]); result.success(true) }
                    else result.error("INVALID_DIGIT", "Digit required", null)
                }
                "setMuted" -> result.success(CallManager.toggleMute(call.argument<Boolean>("muted") ?: false))
                "setSpeaker" -> result.success(CallManager.toggleSpeaker(call.argument<Boolean>("speaker") ?: false))
                "setHold" -> { result.success(CallManager.setHold(call.argument<Boolean>("hold") ?: false)) }
                "hasActiveCall" -> { result.success(CallManager.getCurrentCall() != null) }
                "finishIfLocked" -> {
                    result.success(true)
                }
                "bringCallToFront" -> {
                    val callIntent = Intent(this@CallActivity, CallActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                    }
                    startActivity(callIntent)
                    result.success(true)
                }
                "hasActiveCallNative" -> {
                    result.success(PhoneInCallService.activeCallCount > 0 || CallManager.getCurrentCall() != null)
                }
                "moveTaskToBack" -> {
                    moveTaskToBack(true)
                    result.success(true)
                }
                "showOngoingNotification" -> {
                    val name = call.argument<String>("name") ?: activeCallName
                    val number = call.argument<String>("number") ?: activeCallNumber
                    activeCallName = name
                    activeCallNumber = number
                    if (callStartTime == 0L) callStartTime = System.currentTimeMillis()
                    showOngoingNotification()
                    result.success(true)
                }
                "cancelNotification" -> {
                    cancelNotification()
                    result.success(true)
                }
                "finishActivity" -> {
                    finishCallActivity()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        eventChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_EVENTS)
        eventChannel?.setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    CallManager.setEventSink(events)
                    Log.d(TAG, "EventChannel: onListen, sink=$eventSink")
                }
                override fun onCancel(arguments: Any?) {
                    Log.d(TAG, "EventChannel: onCancel")
                    CallManager.removeEventSink(eventSink)
                    eventSink = null
                }
            }
        )

        intentChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_INTENT_CHANNEL)
        intentChannel?.setMethodCallHandler { call, result ->
            Log.d(TAG, "intentChannel method: ${call.method}")
            when (call.method) {
                "getCallIntent" -> {
                    handleIntent(intent)
                    Log.d(TAG, "getCallIntent returning: number=$pendingNumber, name=$pendingName, incoming=$pendingIsIncoming")
                    result.success(mapOf(
                        "number" to pendingNumber,
                        "name" to pendingName,
                        "incoming" to pendingIsIncoming,
                        "callId" to CallManager.getCurrentCall()?.let(CallManager::notificationToken),
                    ))
                }
                "finish" -> {
                    Log.d(TAG, "Received finish command from Flutter")
                    finishCallActivity()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        Log.d(TAG, "Channels configured for CallActivity")

        // Push call data to Flutter now that the engine is fully configured.
        sendCallDataToFlutter()
    }

    fun showOngoingNotification() {
        if (hasNotifiedActiveCall) return
        if (!CallManager.hasLiveCall()) return

        val call = CallManager.getCurrentCall() ?: return
        val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"
        val name = call.details?.callerDisplayName ?: activeCallName.takeIf { activeCallNumber == number && it.isNotBlank() } ?: number

        try {
            CallNotificationHelper.show(
                context = this,
                name = name,
                number = number,
                call = call
            )
            hasNotifiedActiveCall = true
            Log.d(TAG, "Ongoing notification shown: $name")
        } catch (e: Exception) {
            Log.e(TAG, "Error showing ongoing notification: ${e.message}")
        }
    }

    private fun placePhoneCall(number: String): Boolean {
        return try {
            val telecom = getSystemService(Context.TELECOM_SERVICE) as android.telecom.TelecomManager
            if (telecom.defaultDialerPackage == packageName) {
                telecom.placeCall(android.net.Uri.fromParts("tel", number, null), Bundle())
            } else {
                startActivity(Intent(Intent.ACTION_CALL).apply {
                    data = android.net.Uri.parse("tel:$number")
                })
            }
            true
        } catch (_: SecurityException) {
            try {
                startActivity(Intent(Intent.ACTION_DIAL).apply {
                    data = android.net.Uri.parse("tel:$number")
                })
                true
            } catch (_: Exception) {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun cancelNotification() {
        hasNotifiedActiveCall = false
        try { CallNotificationHelper.cancel(this) } catch (_: Exception) {}
    }

    private fun setupLockScreenFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            // The call surface must never time out: the proximity wake lock
            // turns the screen off at the ear, but it has to come back as soon
            // as the phone is pulled away, even from the lock screen.
            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                android.view.WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
    }

    private fun clearLockScreenFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(false)
            setTurnScreenOn(false)
            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            @Suppress("DEPRECATION")
            window.clearFlags(
                android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                android.view.WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
    }

    fun finishCallActivity() {
        Log.d(TAG, "Finishing CallActivity")
        cancelNotification()
        clearLockScreenFlags()
        dismissAccountPrompt()
        isCallActivityVisible = false
        callStartTime = 0L
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            finishAndRemoveTask()
        } else {
            finish()
        }
    }

    override fun onDestroy() {
        Log.d(TAG, "CallActivity destroyed")
        if (!CallManager.hasLiveCall()) {
            cancelNotification()
        }
        clearLockScreenFlags()
        isCallActivityVisible = false
        callChannel = null
        intentChannel = null
        CallManager.removeEventSink(eventSink)
        if (CallManager.onVisibleCallChanged === updateVisibleCall) CallManager.onVisibleCallChanged = null
        eventSink = null
        eventChannel = null
        super.onDestroy()
    }
}

private fun String?.ifEmpty(default: String): String = if (this.isNullOrEmpty()) default else this
