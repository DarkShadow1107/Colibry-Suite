package com.colibry.browser

import android.app.KeyguardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.os.*
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** One connection for the lifetime of the Ask Agent sheet, including temporary follow-ups. */
internal class PageSharing(private val activity: MainActivity) : ServiceConnection {
    private val handler = Handler(Looper.getMainLooper())
    private var service: Messenger? = null
    private var bound = false
    private var pending: MethodChannel.Result? = null
    private var args: Bundle? = null
    private var serial = 0
    private var secureAdded = false
    private val timeout = Runnable { close("Agent timed out. Try again.") }
    private val responses = Messenger(Handler(Looper.getMainLooper()) { message ->
        if (message.arg1 == serial && pending != null &&
            activity.packageManager.getPackagesForUid(message.sendingUid)?.contains(AGENT) == true) {
            if (!trusted()) close("Unlock your phone to use Agent.")
            else {
                handler.removeCallbacks(timeout)
                val result = pending
                pending = null
                val error = message.data.getString("error")
                if (error == null) result?.success(message.data.getString("json"))
                else result?.error("AGENT", error, null)
            }
        }
        true
    })

    private fun trusted() = !activity.getSystemService(KeyguardManager::class.java).isDeviceLocked &&
        activity.packageManager.checkSignatures(activity.packageName, AGENT) == PackageManager.SIGNATURE_MATCH

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "colibry/browser/page").setMethodCallHandler { call, result ->
            when (call.method) {
                "protect" -> {
                    val flag = WindowManager.LayoutParams.FLAG_SECURE
                    if (activity.window.attributes.flags and flag == 0) {
                        activity.window.addFlags(flag)
                        secureAdded = true
                    }
                    result.success(null)
                }
                "close" -> {
                    close()
                    if (secureAdded) activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    secureAdded = false
                    result.success(null)
                }
                "stop" -> { close(); result.success(null) }
                "cancel" -> {
                    if (pending != null && service != null && trusted()) {
                        handler.removeCallbacks(timeout)
                        pending?.error("STOPPED", "Request stopped.", null)
                        pending = null
                        serial++
                        runCatching {
                            service?.send(Message.obtain().also {
                                it.arg1 = serial
                                it.data = Bundle().apply { putString("action", "cancel") }
                                it.replyTo = responses
                            })
                        }.onFailure { close() }
                    } else if (pending != null) close()
                    result.success(null)
                }
                "ask", "history", "open" -> {
                    if (!trusted() || !activity.hasWindowFocus() || pending != null) {
                        result.error("UNAVAILABLE", "Unlock your phone and install Agent from the same source as Browser.", null)
                        return@setMethodCallHandler
                    }
                    // Older services use Agent's selected pack and cannot guarantee Omni.
                    @Suppress("DEPRECATION")
                    val compatible = runCatching { activity.packageManager.getPackageInfo(AGENT, 0).versionCode >= 81 }.getOrDefault(false)
                    if (call.method == "ask" && !compatible) {
                        result.error("UPDATE", "Update Colibry Agent to 0.72.0 or later for LFM 3 Omni 2B.", null)
                        return@setMethodCallHandler
                    }
                    args = Bundle().apply {
                        putString("action", call.method)
                        for (field in listOf("id", "url", "question", "text", "key")) putString(field, call.argument(field))
                        putInt("offset", call.argument<Int>("offset") ?: 0)
                        putBoolean("temporary", call.argument<Boolean>("temporary") == true)
                        putLong("captured", call.argument<Long>("captured") ?: 0L)
                    }
                    serial++
                    pending = result
                    handler.postDelayed(timeout, 10000)
                    if (service != null) send() else {
                        val intent = Intent().setClassName(AGENT, "$AGENT.BrowserChatService")
                        bound = runCatching { activity.bindService(intent, this, Context.BIND_AUTO_CREATE) }.getOrDefault(false)
                        if (!bound) close("Install or update Colibry Agent to use page chat.")
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun send() {
        val data = args ?: return
        args = null
        if (!trusted()) { close(); return }
        handler.removeCallbacks(timeout)
        handler.postDelayed(timeout, 615000)
        runCatching {
            checkNotNull(service).send(Message.obtain().also {
                it.arg1 = serial
                it.data = data
                it.replyTo = responses
            })
        }.onFailure { close("Agent disconnected. Try again.") }
    }

    override fun onServiceConnected(name: ComponentName, binder: IBinder) {
        if (!bound || name.packageName != AGENT) return
        service = Messenger(binder)
        send()
    }
    override fun onServiceDisconnected(name: ComponentName) = close("Agent disconnected. Try again.")
    override fun onBindingDied(name: ComponentName) = close("Agent was updated. Try again.")
    override fun onNullBinding(name: ComponentName) = close("Update Agent to use page chat.")

    fun close(reason: String = "Request stopped.") {
        handler.removeCallbacks(timeout)
        serial++
        args = null
        pending?.error("STOPPED", reason, null)
        pending = null
        service = null
        if (bound) activity.unbindService(this)
        bound = false
    }
}
