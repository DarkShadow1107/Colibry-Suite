package com.colibry.center

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val store by lazy { Store(applicationContext) }
    private val executor = Executors.newSingleThreadExecutor()
    private lateinit var channel: MethodChannel
    @Volatile private var canceled = false
    private var pending: MethodChannel.Result? = null
    private var installing: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        UpdateWorker.schedule(this, store.prefs.getBoolean("daily", true))
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "colibry/center")
        channel.setMethodCallHandler { call, result ->
            val id = call.argument<String>("id").orEmpty()
            val code = call.argument<Number>("code")?.toLong() ?: 0L
            val value = call.argument<Boolean>("value") == true
            fun fail(e: Exception) = result.error("center", e.message ?: "Operation failed", null)
            try {
                when (call.method) {
                    "updatesTab" -> {
                        result.success(intent.action == "updates")
                        intent.action = null
                    }
                    "cancel" -> {
                        canceled = true
                        result.success(null)
                    }
                    "notifications" -> {
                        if (Build.VERSION.SDK_INT >= 33 && !getSystemService(NotificationManager::class.java).areNotificationsEnabled() &&
                            !store.prefs.getBoolean("asked", false)) {
                            store.prefs.edit().putBoolean("asked", true).apply()
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 90)
                        } else if (value) {
                            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        }
                        result.success(null)
                    }
                    "daily", "wifi" -> {
                        store.prefs.edit().putBoolean(call.method, value).apply()
                        if (call.method == "daily") UpdateWorker.schedule(this, value)
                        result.success(null)
                    }
                    "open" -> {
                        store.requireApp(id)
                        val launch = packageManager.getLaunchIntentForPackage(id)
                        startActivity(launch ?: Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$id")))
                        result.success(null)
                    }
                    "keyboard", "github" -> {
                        val tag = call.argument<String>("tag").orEmpty()
                        val path = if (tag.matches(Regex("beta-[0-9]+"))) "/tag/$tag" else ""
                        startActivity(if (call.method == "keyboard") Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)
                            else Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/${store.repository}/releases$path")))
                        result.success(null)
                    }
                    "permission" -> {
                        check(pending == null)
                        if (packageManager.canRequestPackageInstalls()) result.success(true)
                        else {
                            startActivityForResult(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")), 91)
                            pending = result
                        }
                    }
                    "snapshot", "refresh", "clear", "download", "install" -> {
                        if (call.method == "download") canceled = false
                        executor.execute {
                            try {
                                when (call.method) {
                                    "snapshot" -> result.success(store.snapshot())
                                    "install" -> {
                                        val apk = store.verifiedFile(id, code)
                                        val uri = FileProvider.getUriForFile(this, "$packageName.updates", apk)
                                        runOnUiThread {
                                            try {
                                                check(pending == null && hasWindowFocus()) { "Return to Center and tap Install." }
                                                val install = Intent(Intent.ACTION_INSTALL_PACKAGE, uri)
                                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                                    .putExtra(Intent.EXTRA_RETURN_RESULT, true)
                                                startActivityForResult(install, 92)
                                                installing = id
                                                pending = result
                                            } catch (e: Exception) { fail(e) }
                                        }
                                    }
                                    else -> {
                                        when (call.method) {
                                            "refresh" -> store.refresh()
                                            "clear" -> store.clear()
                                            "download" -> {
                                                var last = 0L
                                                store.download(id, code) { total ->
                                                    check(!canceled && !isDestroyed) { "Download canceled" }
                                                    if (total - last >= 262144) {
                                                        last = total
                                                        runOnUiThread {
                                                            if (!isDestroyed && !canceled) channel.invokeMethod("progress", total)
                                                        }
                                                    }
                                                }
                                                check(!canceled && !isDestroyed) { "Download canceled" }
                                            }
                                        }
                                        result.success(null)
                                    }
                                }
                            } catch (e: Exception) { fail(e) }
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { fail(e) }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == "updates") channel.invokeMethod("updates", null)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 92) {
            installing?.let { id -> executor.execute { store.removeInstalledDownload(id) } }
            installing = null
        }
        if (requestCode == 91 || requestCode == 92) {
            pending?.success(if (requestCode == 91) packageManager.canRequestPackageInstalls() else resultCode == Activity.RESULT_OK)
            pending = null
        }
    }

    override fun onDestroy() {
        canceled = true
        if (::channel.isInitialized) channel.setMethodCallHandler(null)
        pending?.error("closed", "Center was closed. Check the installed version.", null)
        pending = null
        executor.shutdown()
        super.onDestroy()
    }
}
