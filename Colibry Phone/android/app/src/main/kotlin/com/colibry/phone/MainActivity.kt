package com.colibry.phone

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel
import android.telecom.TelecomManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.net.Uri
import android.Manifest
import android.content.pm.PackageManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import android.app.KeyguardManager
import android.app.NotificationManager
import android.os.PowerManager
import android.media.AudioManager
import android.media.RingtoneManager
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import android.content.ComponentName

class MainActivity : FlutterActivity() {
    private val DIALER_CHANNEL = "com.colibry.phone/dialer"
    private val CALL_CHANNEL = "com.colibry.phone/calls"
    private val CALL_EVENTS = "com.colibry.phone/call_events"
    private val ICON_CHANNEL = "com.colibry.phone/icon"
    private val PERMISSION_CHANNEL = "com.colibry.phone/permissions"

    private var isIncomingCallMode = false
    private var wasLockedWhenCallStarted = false

    companion object {
        @Volatile
        var pendingIncomingCall: Pair<String, String>? = null
        @Volatile
        var pendingOutgoingCall: Pair<String, String>? = null
    }

    private var previewPlayer: MediaPlayer? = null
    private val previewHandler = Handler(Looper.getMainLooper())
    private var callEventSink: EventChannel.EventSink? = null

    private fun stopRingtonePreview() {
        previewHandler.removeCallbacksAndMessages(null)
        try { previewPlayer?.stop() } catch (_: Exception) {}
        try { previewPlayer?.release() } catch (_: Exception) {}
        previewPlayer = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Ensure AudioManager is available for speaker/mute controls

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DIALER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkDefaultDialer" -> {
                    val tm = getSystemService(Context.TELECOM_SERVICE) as TelecomManager
                    result.success(tm.defaultDialerPackage == packageName)
                }
                "requestDefaultDialer" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent = Intent(TelecomManager.ACTION_CHANGE_DEFAULT_DIALER)
                        intent.putExtra(TelecomManager.EXTRA_CHANGE_DEFAULT_DIALER_PACKAGE_NAME, packageName)
                        startActivity(intent)
                        result.success(true)
                    } else result.success(false)
                }
                "openDefaultDialerSettings" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            startActivity(Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS))
                        } else {
                            val intent = Intent(TelecomManager.ACTION_CHANGE_DEFAULT_DIALER)
                            intent.putExtra(TelecomManager.EXTRA_CHANGE_DEFAULT_DIALER_PACKAGE_NAME, packageName)
                            startActivity(intent)
                        }
                        result.success(true)
                    } catch (e: Exception) { result.success(false) }
                }
                "requestManageOwnCalls" -> {
                    val uri = Uri.parse("package:$packageName")
                    if (Build.VERSION.SDK_INT >= 30) startActivity(Intent("android.settings.MANAGE_OWN_CALLS_SETTINGS", uri))
                    else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, uri))
                    result.success(true)
                }
                "requestWriteSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        startActivity(Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS, Uri.parse("package:$packageName")))
                        result.success(true)
                    } else result.success(false)
                }
                "openNotificationSettings" -> {
                    val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                        putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    }
                    startActivity(intent)
                    result.success(true)
                }
                "openDndPolicySettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        if (!nm.isNotificationPolicyAccessGranted) {
                            startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                        }
                    }
                    result.success(true)
                }
                "hasNotificationPolicyAccess" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        result.success(nm.isNotificationPolicyAccessGranted)
                    } else result.success(true)
                }
                "hasManageOwnCalls" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        result.success(android.provider.Settings.Secure.getInt(contentResolver, "manage_own_calls_enabled", 0) == 1)
                    } else result.success(true)
                }
                "hasWriteSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        result.success(android.provider.Settings.System.canWrite(this))
                    } else result.success(true)
                }
                "getPendingCall" -> {
                    // Flutter calls this to check for pending calls (avoids race condition)
                    val incoming = pendingIncomingCall
                    val outgoing = pendingOutgoingCall
                    pendingIncomingCall = null
                    pendingOutgoingCall = null
                    if (incoming != null) {
                        result.success(mapOf("type" to "incoming", "number" to incoming.first, "name" to incoming.second))
                    } else if (outgoing != null) {
                        result.success(mapOf("type" to "outgoing", "number" to outgoing.first, "name" to outgoing.second))
                    } else {
                        result.success(null)
                    }
                }
                "getSystemRingtones" -> {
                    val ringtones = mutableListOf<Map<String, String>>()
                    try {
                        val manager = RingtoneManager(this)
                        manager.setType(RingtoneManager.TYPE_RINGTONE)
                        val cursor = manager.cursor
                        var pos = 0
                        while (cursor.moveToNext()) {
                            val title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX)
                            val uri = manager.getRingtoneUri(pos)
                            ringtones.add(mapOf(
                                "name" to (title ?: "Ringtone $pos"),
                                "uri" to (uri?.toString() ?: "")
                            ))
                            pos++
                        }
                        cursor.close()
                    } catch (e: Exception) {
                        android.util.Log.e("FlutterPhone", "Error getting ringtones: ${e.message}")
                    }
                    result.success(ringtones)
                }
                "setCustomRingtoneUri" -> {
                    val uri = call.argument<String>("uri")
                    getSharedPreferences("phone_prefs", Context.MODE_PRIVATE)
                        .edit()
                        .putString("custom_ringtone_uri", if (uri.isNullOrEmpty()) null else uri)
                        .apply()
                    result.success(true)
                }
                "setCallMotionSettings" -> {
                    getSharedPreferences("phone_prefs", Context.MODE_PRIVATE).edit()
                        .putBoolean("quiet_ring_on_pickup", call.argument<Boolean>("quietRingOnPickup") ?: false)
                        .putBoolean("pocket_mode", call.argument<Boolean>("pocketMode") ?: false)
                        .putBoolean("flip_for_speaker", call.argument<Boolean>("flipForSpeaker") ?: false)
                        .apply()
                    result.success(true)
                }
                "playRingtonePreview" -> {
                    val uri = call.argument<String>("uri")
                    stopRingtonePreview()
                    if (uri != null) {
                        try {
                            previewPlayer = MediaPlayer().apply {
                                setDataSource(this@MainActivity, Uri.parse(uri))
                                prepare()
                                start()
                            }
                            // Auto-stop after 4 seconds
                            previewHandler.postDelayed({
                                stopRingtonePreview()
                            }, 4000)
                            result.success(true)
                        } catch (e: Exception) {
                            android.util.Log.e("FlutterPhone", "Error playing preview: ${e.message}")
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "stopRingtonePreview" -> {
                    stopRingtonePreview()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "answerCall" -> result.success(CallManager.answerCall())
                "rejectCall" -> {
                    val accepted = CallManager.rejectCall()
                    if (accepted && wasLockedWhenCallStarted && !CallManager.hasLiveCall()) finishAndRemoveFromRecents()
                    result.success(accepted)
                }
                "endCall" -> {
                    val accepted = CallManager.endCall()
                    if (accepted && wasLockedWhenCallStarted && !CallManager.hasLiveCall()) finishAndRemoveFromRecents()
                    result.success(accepted)
                }
                "makeCall" -> {
                    val number = call.argument<String>("number")
                    if (number != null) { result.success(makePhoneCall(number)) }
                    else result.error("INVALID_NUMBER", "Phone number required", null)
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
                "getPendingCall" -> {
                    val incoming = pendingIncomingCall
                    val outgoing = pendingOutgoingCall
                    pendingIncomingCall = null
                    pendingOutgoingCall = null
                    if (incoming != null) {
                        result.success(mapOf("type" to "incoming", "number" to incoming.first, "name" to incoming.second))
                    } else if (outgoing != null) {
                        result.success(mapOf("type" to "outgoing", "number" to outgoing.first, "name" to outgoing.second))
                    } else {
                        result.success(null)
                    }
                }
                "finishIfLocked" -> {
                    if (wasLockedWhenCallStarted || isScreenLocked()) finishAndRemoveFromRecents()
                    result.success(true)
                }
                "bringCallToFront" -> {
                    val callIntent = Intent(this, CallActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                    }
                    startActivity(callIntent)
                    result.success(true)
                }
                "launchCallActivity" -> {
                    val number = call.argument<String>("number") ?: ""
                    val name = call.argument<String>("name") ?: number
                    val incoming = call.argument<Boolean>("incoming") ?: false
                    val callIntent = Intent(this, CallActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or
                                Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                        putExtra(if (incoming) "incoming_call" else "outgoing_call", true)
                        putExtra("caller_number", number)
                        putExtra("caller_name", name)
                    }
                    startActivity(callIntent)
                    result.success(true)
                }
                "hasActiveCallNative" -> {
                    result.success(PhoneInCallService.activeCallCount > 0 || CallManager.getCurrentCall() != null)
                }
                "moveTaskToBack" -> {
                    try { moveTaskToBack(true) } catch (_: Exception) {}
                    result.success(true)
                }
                "incomingCall" -> { result.success(true) } // Handled via getPendingCall
                "outgoingCall" -> { result.success(true) } // Handled via getPendingCall
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_EVENTS).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    callEventSink = events
                    CallManager.setEventSink(events)
                }
                override fun onCancel(arguments: Any?) {
                    CallManager.removeEventSink(callEventSink)
                    callEventSink = null
                }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ICON_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setAppIcon" -> {
                    val iconAlias = call.argument<String>("alias")
                    if (iconAlias == null || iconAlias.isEmpty()) {
                        result.error("INVALID_ALIAS", "Icon alias required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val packageManager = packageManager
                        val aliases = listOf(
                            "MainActivityDefault",
                            "MainActivityCustom",
                            "MainActivityAurora",
                            "MainActivityHtc",
                            "MainActivityMaterial",
                            "MainActivityModern",
                            "MainActivityMinimal",
                            "MainActivityOxygen",
                            "MainActivityPro"
                        )
                        // Enable the selected component first to avoid zero-active-launcher state
                        val targetComponent = ComponentName(this, "$packageName.$iconAlias")
                        packageManager.setComponentEnabledSetting(
                            targetComponent,
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                            PackageManager.DONT_KILL_APP
                        )

                        // Disable all other components
                        for (alias in aliases) {
                            if (alias != iconAlias) {
                                val componentName = ComponentName(this, "$packageName.$alias")
                                packageManager.setComponentEnabledSetting(
                                    componentName,
                                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                                    PackageManager.DONT_KILL_APP
                                )
                            }
                        }
                        getSharedPreferences("phone_prefs", Context.MODE_PRIVATE)
                            .edit()
                            .putString("current_icon_alias", iconAlias)
                            .apply()
                        result.success(true)

                        // Launcher refresh is asynchronous. Never terminate the
                        // process: it may currently host an active Telecom call.
                    } catch (e: Exception) {
                        android.util.Log.e("FlutterPhone", "Error setting icon: ${e.message}")
                        result.error("ICON_ERROR", e.message, null)
                    }
                }
                "getCurrentIcon" -> {
                    val alias = getSharedPreferences("phone_prefs", Context.MODE_PRIVATE)
                        .getString("current_icon_alias", "MainActivityClassic")
                    result.success(alias)
                }
                "pinAppShortcut" -> {
                    val imagePath = call.argument<String>("imagePath")
                    val label = call.argument<String>("label") ?: "Phone"
                    if (imagePath == null || imagePath.isEmpty()) {
                        result.error("INVALID_PATH", "Image path required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val file = java.io.File(imagePath)
                        if (!file.exists()) {
                            result.error("FILE_NOT_FOUND", "File does not exist: $imagePath", null)
                            return@setMethodCallHandler
                        }
                        val bitmap = android.graphics.BitmapFactory.decodeFile(imagePath)
                        if (bitmap == null) {
                            result.error("DECODE_FAILED", "Failed to decode bitmap", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val shortcutManager = getSystemService(android.content.pm.ShortcutManager::class.java)
                            if (shortcutManager != null && shortcutManager.isRequestPinShortcutSupported) {
                                val intent = Intent(this, MainActivity::class.java).apply {
                                    action = Intent.ACTION_MAIN
                                    addCategory(Intent.CATEGORY_LAUNCHER)
                                }
                                val pinShortcutInfo = android.content.pm.ShortcutInfo.Builder(this, "custom_phone_shortcut_${System.currentTimeMillis()}")
                                    .setShortLabel(label)
                                    .setIcon(android.graphics.drawable.Icon.createWithBitmap(bitmap))
                                    .setIntent(intent)
                                    .build()
                                shortcutManager.requestPinShortcut(pinShortcutInfo, null)
                                result.success(true)
                            } else {
                                result.error("NOT_SUPPORTED", "Shortcut pinning not supported or disabled on this device", null)
                            }
                        } else {
                            result.error("SDK_NOT_SUPPORTED", "Shortcut pinning requires Android 8.0+", null)
                        }
                    } catch (e: Exception) {
                        android.util.Log.e("FlutterPhone", "Error pinning shortcut: ${e.message}")
                        result.error("SHORTCUT_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PERMISSION_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        result.success(Settings.canDrawOverlays(this))
                    } else {
                        result.success(true)
                    }
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                        startActivity(intent)
                    }
                    result.success(true)
                }
                "hasNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        result.success(ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
                    } else {
                        result.success(true)
                    }
                }
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 101)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun finishAndRemoveFromRecents() {
        isIncomingCallMode = false
        wasLockedWhenCallStarted = false
        clearLockScreenFlags()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) finishAndRemoveTask() else finish()
    }

    private fun isScreenLocked(): Boolean {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return km.isKeyguardLocked || !pm.isInteractive
    }

    private fun makePhoneCall(number: String): Boolean {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CALL_PHONE) != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.CALL_PHONE), 1)
            return false
        }
        try {
            val tm = getSystemService(Context.TELECOM_SERVICE) as TelecomManager
            if (tm.defaultDialerPackage == packageName) {
                tm.placeCall(Uri.fromParts("tel", number, null), Bundle())
            } else {
                startActivity(Intent(Intent.ACTION_CALL).apply { data = Uri.parse("tel:$number"); flags = Intent.FLAG_ACTIVITY_NEW_TASK })
            }
            return true
        } catch (e: SecurityException) {
            return try {
                startActivity(Intent(Intent.ACTION_DIAL).apply { data = Uri.parse("tel:$number") })
                true
            } catch (_: Exception) {
                false
            }
        } catch (_: Exception) {
            return false
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingCallIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIncomingCallIntent(intent)
    }

    private fun setupLockScreenFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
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

    private fun handleIncomingCallIntent(intent: Intent?) {
        if (intent == null) return
        if (intent.getBooleanExtra("incoming_call", false) == true) {
            isIncomingCallMode = true
            wasLockedWhenCallStarted = isScreenLocked()
            setupLockScreenFlags()

            val number = intent.getStringExtra("caller_number") ?: "Unknown"
            val name = intent.getStringExtra("caller_name") ?: ""

            // Always store in companion - Flutter will pull via getPendingCall
            pendingIncomingCall = Pair(number, name)
            android.util.Log.d("FlutterPhone", "Stored pending incoming call: $name ($number)")

            // Also try to push via method channel if engine is ready
            val messenger = flutterEngine?.dartExecutor?.binaryMessenger
            if (messenger != null) {
                try {
                    MethodChannel(messenger, CALL_CHANNEL).invokeMethod(
                        "incomingCall", mapOf("number" to number, "name" to name)
                    )
                } catch (_: Exception) {}
            }
            intent.removeExtra("incoming_call")
            intent.removeExtra("caller_number")
            intent.removeExtra("caller_name")
        }

        if (intent.getBooleanExtra("outgoing_call", false) == true) {
            wasLockedWhenCallStarted = isScreenLocked()
            setupLockScreenFlags()

            val number = intent.getStringExtra("caller_number") ?: "Unknown"
            val name = intent.getStringExtra("caller_name") ?: number

            pendingOutgoingCall = Pair(number, name)
            android.util.Log.d("FlutterPhone", "Stored pending outgoing call: $name ($number)")

            val messenger = flutterEngine?.dartExecutor?.binaryMessenger
            if (messenger != null) {
                try {
                    MethodChannel(messenger, CALL_CHANNEL).invokeMethod(
                        "outgoingCall", mapOf("number" to number, "name" to name)
                    )
                } catch (_: Exception) {}
            }
            intent.removeExtra("outgoing_call")
            intent.removeExtra("caller_number")
            intent.removeExtra("caller_name")
        }
    }

    override fun onDestroy() {
        CallManager.removeEventSink(callEventSink)
        callEventSink = null
        super.onDestroy()
        clearLockScreenFlags()
        stopRingtonePreview()
    }
}
