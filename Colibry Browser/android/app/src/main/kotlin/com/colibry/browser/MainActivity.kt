package com.colibry.browser

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.colibry.browser.granite.GranitePlugin
import org.mozilla.geckoview.GeckoRuntime
import org.mozilla.geckoview.StorageController

class MainActivity : FlutterActivity() {
    private val pageSharing = PageSharing(this)
    private val channelName = "zenith/refresh_rate"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Register the Granite plugin (GeckoView-backed PlatformView).
        flutterEngine.plugins.add(GranitePlugin())
        pageSharing.register(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zenith/browser/data")
            .setMethodCallHandler { call, result ->
                val flags = when (call.method) {
                    "clearCookies" -> StorageController.ClearFlags.COOKIES or StorageController.ClearFlags.DOM_STORAGES
                    "clearCache" -> StorageController.ClearFlags.ALL_CACHES
                    else -> { result.notImplemented(); return@setMethodCallHandler }
                }
                GeckoRuntime.getDefault(this).storageController.clearData(flags).accept(
                    { result.success(null) },
                    { error -> result.error("CLEAR_FAILED", error?.message ?: "Could not clear browser data", null) })
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestHighRefreshRate" -> {
                        requestHighRefreshRate()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        pageSharing.close()
        super.onDestroy()
    }

    private fun requestHighRefreshRate() {
        runOnUiThread {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val display = display ?: return@runOnUiThread
                val supported = display.supportedModes
                var bestMode = display.mode
                for (m in supported) {
                    if (m.modeId == bestMode.modeId) continue
                    if (m.refreshRate > bestMode.refreshRate) bestMode = m
                }
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                window.attributes = params
            } else {
                @Suppress("DEPRECATION")
                val supported = windowManager.defaultDisplay.supportedModes
                var bestMode = windowManager.defaultDisplay.mode
                for (m in supported) {
                    if (m.modeId == bestMode.modeId) continue
                    if (m.refreshRate > bestMode.refreshRate) bestMode = m
                }
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                window.attributes = params
            }
        }
    }
}
