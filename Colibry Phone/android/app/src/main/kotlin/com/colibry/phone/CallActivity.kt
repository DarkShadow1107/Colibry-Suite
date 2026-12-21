package com.colibry.phone

import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.telecom.Call
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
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
 * The service maintains the call notification even when this task is hidden.
 */
class CallActivity : FlutterActivity() {
    companion object {
        const val CALL_INTENT_CHANNEL = "com.colibry.phone/call_intent"
        const val CALL_CHANNEL = "com.colibry.phone/calls"
        const val CALL_EVENTS = "com.colibry.phone/call_events"
        private const val TAG = "CallActivity"

    }

    private var isCallActivityVisible = false
    private var earShield: View? = null
    private var previousBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
    private val earChanged: (Boolean) -> Unit = { covered -> showEarShield(covered) }
    private var pendingNumber: String? = null
    private var pendingName: String? = null
    private var pendingIsIncoming = true
    private val callsFinished: () -> Unit = {
        if (!CallManager.hasAnyLiveCall() && !isFinishing) {
            val locked = getSystemService(android.app.KeyguardManager::class.java)?.isKeyguardLocked == true
            clearLockScreenFlags()
            if (CallManager.startedLocked || locked || !isCallActivityVisible) finishCallActivity()
        }
    }
    private var callChannel: MethodChannel? = null
    private var intentChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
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
        // FlutterActivity.onCreate starts the engine and registers plugins.
        // Ask Android to show the call window before that cold-start work.
        if (CallManager.hasAnyLiveCall()) setupLockScreenFlags()
        super.onCreate(savedInstanceState)
        if (!CallManager.hasAnyLiveCall()) {
            finishAndRemoveTask()
            return
        }
        CallManager.onCallsFinished = callsFinished
        // Stay subscribed across onPause: turning the display off at the ear
        // may pause the activity, but "far" must still uncover the controls.
        CallManager.onEarCoveredChanged = earChanged
        showEarShield(CallManager.earCovered)
        Log.d(TAG, "CallActivity onCreate called")
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (!CallManager.hasAnyLiveCall()) {
            finishCallActivity()
            return
        }
        setupLockScreenFlags()
        setIntent(intent)
        Log.d(TAG, "CallActivity new intent received")
        handleIntent(intent)
        offerPhoneAccount()
        // Engine is already running, so we can push the new data to Flutter now.
        sendCallDataToFlutter()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        CallManager.callWindowFocused = hasFocus && isCallActivityVisible
    }

    override fun onPause() {
        super.onPause()
        CallManager.callWindowFocused = false
        isCallActivityVisible = false
        if (CallManager.onVisibleCallChanged === updateVisibleCall) CallManager.onVisibleCallChanged = null
        dismissAccountPrompt()

        if (!CallManager.hasAnyLiveCall() && !isFinishing) finishCallActivity()
    }

    override fun onResume() {
        super.onResume()
        if (!CallManager.hasAnyLiveCall() || isFinishing) {
            if (!isFinishing) finishCallActivity()
            return
        }
        isCallActivityVisible = true
        CallManager.callWindowFocused = hasWindowFocus()
        if (CallManager.getCurrentCall()?.state == Call.STATE_RINGING) setupLockScreenFlags()
        CallManager.onVisibleCallChanged = updateVisibleCall
        updateVisibleCall()
    }

    private fun snapshot(): Map<String, Any?>? {
        val call = CallManager.getCurrentCall() ?: return null
        return mapOf(
            "number" to pendingNumber,
            "name" to pendingName,
            "incoming" to pendingIsIncoming,
            "callId" to CallManager.notificationToken(call),
            "photo" to CallManager.caller(call)?.photo,
        )
    }

    private fun sendCallDataToFlutter() {
        val engine = flutterEngine ?: return
        try {
            val ch = MethodChannel(engine.dartExecutor.binaryMessenger, CALL_INTENT_CHANNEL)
            ch.invokeMethod("setCallIntent", snapshot() ?: return)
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
            pendingName = CallManager.caller(call)?.name ?: details?.callerDisplayName
                ?: intent.getStringExtra("caller_name")?.takeIf { matchesIntent } ?: number
            pendingIsIncoming = if (Build.VERSION.SDK_INT >= 29) {
                details?.callDirection == Call.Details.DIRECTION_INCOMING
            } else call.state == Call.STATE_RINGING || (matchesIntent && intent.getBooleanExtra("incoming_call", false))
        }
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
                "getPendingCall" -> result.success(null)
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
                    result.success(snapshot())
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

    @Suppress("DEPRECATION")
    private fun setupLockScreenFlags() {
        val ringing = CallManager.getCurrentCall()?.state == Call.STATE_RINGING
        val wake = ringing || !CallManager.earCovered
        window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
        if (wake) window.addFlags(
            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(wake)
        }
    }

    @Suppress("DEPRECATION")
    private fun showEarShield(near: Boolean) {
        val covered = near && CallManager.getCurrentCall()?.state != Call.STATE_RINGING
        if (covered == (earShield != null)) return
        if (covered) {
            if (isFinishing || isDestroyed) return
            // Cancel a gesture already in progress before intercepting new
            // touches. Never pass touches through to the app behind the call.
            val now = android.os.SystemClock.uptimeMillis()
            val cancel = MotionEvent.obtain(now, now, MotionEvent.ACTION_CANCEL, 0f, 0f, 0)
            try { super.dispatchTouchEvent(cancel) } finally { cancel.recycle() }
            val shield = View(this).apply {
                setBackgroundColor(android.graphics.Color.BLACK)
                isClickable = true
                importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            }
            earShield = shield
            addContentView(shield, ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT,
            ))
            previousBrightness = window.attributes.screenBrightness
            window.attributes = window.attributes.apply { screenBrightness = 0.01f }
            window.clearFlags(
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
            if (Build.VERSION.SDK_INT >= 27) setTurnScreenOn(false)
        } else {
            val shield = earShield ?: return
            (shield.parent as? ViewGroup)?.removeView(shield)
            earShield = null
            window.attributes = window.attributes.apply { screenBrightness = previousBrightness }
            if (!isFinishing && CallManager.hasAnyLiveCall()) {
                setupLockScreenFlags()
            }
        }
    }

    override fun dispatchTouchEvent(event: MotionEvent): Boolean =
        earShield != null || super.dispatchTouchEvent(event)

    @Suppress("DEPRECATION")
    private fun clearLockScreenFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(false)
            setTurnScreenOn(false)
        }
        window.clearFlags(
            android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
            android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
            android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        )
    }

    fun finishCallActivity() {
        Log.d(TAG, "Finishing CallActivity")
        if (CallManager.hasAnyLiveCall() || isFinishing) return
        clearLockScreenFlags()
        dismissAccountPrompt()
        isCallActivityVisible = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            finishAndRemoveTask()
        } else {
            finish()
        }
    }

    override fun onDestroy() {
        Log.d(TAG, "CallActivity destroyed")
        if (CallManager.onEarCoveredChanged === earChanged) CallManager.onEarCoveredChanged = null
        if (CallManager.onCallsFinished === callsFinished) CallManager.onCallsFinished = null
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
