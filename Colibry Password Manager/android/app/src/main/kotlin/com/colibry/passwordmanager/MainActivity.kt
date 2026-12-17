package com.colibry.passwordmanager

import android.content.ClipData
import android.content.ClipboardManager
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val ownershipKey = "com.colibry.passwordmanager.clipboard_owner"
    private var deferredClear: String? = null
    override fun onCreate(savedInstanceState: Bundle?) {
        // Vault screens must not appear in screenshots or recent-task previews.
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zenith/vault/clipboard")
            .setMethodCallHandler { call, result ->
                val value = call.arguments as? String
                val clipboard = getSystemService(ClipboardManager::class.java)
                if (value == null || clipboard == null) {
                    result.error("CLIPBOARD", "Clipboard is unavailable", null)
                    return@setMethodCallHandler
                }
                try {
                    when (call.method) {
                        "copy" -> {
                            val token = UUID.randomUUID().toString()
                            val clip = ClipData.newPlainText("Password Manager", value)
                            clip.description.extras = PersistableBundle().apply {
                                putBoolean("android.content.extra.IS_SENSITIVE", true)
                                putString(ownershipKey, token)
                            }
                            clipboard.setPrimaryClip(clip)
                            deferredClear = null
                            result.success(token)
                        }
                        "clearIfOwned" -> {
                            if (hasWindowFocus()) clearOwnedClip(clipboard, value)
                            else deferredClear = value
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: SecurityException) {
                    result.error("CLIPBOARD", "Android restricted clipboard access", null)
                }
            }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus) return
        val token = deferredClear ?: return
        deferredClear = null
        getSystemService(ClipboardManager::class.java)?.let { clipboard ->
            runCatching { clearOwnedClip(clipboard, token) }
        }
    }

    private fun clearOwnedClip(clipboard: ClipboardManager, token: String) {
        if (clipboard.primaryClipDescription?.extras?.getString(ownershipKey) != token) return
        if (Build.VERSION.SDK_INT >= 28) clipboard.clearPrimaryClip()
        else clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
    }
}
