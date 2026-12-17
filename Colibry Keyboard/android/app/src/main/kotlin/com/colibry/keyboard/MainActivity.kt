package com.colibry.keyboard

import android.content.Context
import android.content.Intent

import android.provider.Settings
import androidx.core.net.toUri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "zenith_keyboard/settings"
        const val PREFS_NAME = "zenith_prefs"

        private val ALLOWED_BOOLEAN_KEYS = setOf(
            "vibrate_on_press",
            "sound_on_press",
            "auto_capitalize",
            "popup_on_key_press",
            "show_number_row",
            "prediction_enabled",
            "overlay_prompt_shown",
            "gradient_enabled",
        )
        private val ALLOWED_STRING_KEYS = setOf(
            "theme_id",
            "one_handed_mode",
            "autocorrect_mode",
            "custom_accent",
        )
        private val ALLOWED_INT_KEYS = setOf("gradient_angle")
        private val ALLOWED_PREFERENCE_KEYS =
            ALLOWED_BOOLEAN_KEYS + ALLOWED_STRING_KEYS + ALLOWED_INT_KEYS +
                "keyboard_vertical_offset"
        private val ALLOWED_THEME_KEYS = setOf(
            "bg",
            "keyBg",
            "keyBgPressed",
            "popupBg",
            "popupText",
            "keyBorder",
            "text",
            "suggestionText",
            "suggestBg",
            "accent",
            "funcBg",
            "funcText",
            "gradientStart",
            "gradientEnd",
            "gradientHighlight",
            "gradientHighlight2",
        )

        fun normalizedOneHandedMode(value: String?): String =
            when (value) {
                "left" -> "left"
                "right" -> "right"
                else -> "none"
            }

        fun normalizedAutocorrectMode(value: String?): String =
            if (value == "suggestions") "suggestions" else "apply"

        fun normalizedOffset(value: Int): Int =
            (value.coerceIn(0, 160) / 5) * 5

        fun isSafeColor(value: String): Boolean {
            val normalized = value
                .removePrefix("#")
                .removePrefix("0x")
                .removePrefix("0X")
            return (normalized.length == 6 || normalized.length == 8) &&
                normalized.all { it in "0123456789abcdefABCDEF" }
        }
    }

    private val preferences by lazy {
        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    private val inputMethodId: String
        get() = "$packageName/.ColibryKeyboardService"
    private fun preferenceBoolean(key: String, fallback: Boolean): Boolean =
        runCatching { preferences.getBoolean(key, fallback) }.getOrDefault(fallback)

    private fun preferenceString(key: String, fallback: String?): String? =
        runCatching { preferences.getString(key, fallback) }.getOrDefault(fallback)

    private fun preferenceInt(key: String, fallback: Int): Int =
        runCatching { preferences.getInt(key, fallback) }.getOrDefault(fallback)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "zenith_keyboard_preview",
            ColibryKeyboardPreviewFactory(flutterEngine.dartExecutor.binaryMessenger),
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isKeyboardEnabled" -> {
                        result.success(isKeyboardEnabled())
                    }
                    "isDefaultKeyboard" -> {
                        result.success(isDefaultKeyboard())
                    }
                    "openKeyboardSettings" -> {
                        result.success(
                            openSettingsActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)),
                        )
                    }
                    "openLanguageSettings" -> {
                        result.success(
                            openSettingsActivity(
                                Intent(Settings.ACTION_INPUT_METHOD_SUBTYPE_SETTINGS),
                            ),
                        )
                    }
                    "canDrawOverlays" -> {
                        result.success(Settings.canDrawOverlays(this))
                    }
                    "openOverlaySettings" -> {
                        result.success(openOverlaySettings())
                    }
                    "openInputMethodPicker" -> {
                        val opened = runCatching {
                            val imm = getSystemService(Context.INPUT_METHOD_SERVICE)
                                as? android.view.inputmethod.InputMethodManager
                            if (imm == null) {
                                false
                            } else {
                                imm.showInputMethodPicker()
                                true
                            }
                        }.getOrDefault(false)
                        result.success(opened)
                    }
                    "getAllPreferences" -> {
                        result.success(mapOf(
                            "theme_id" to (preferenceString("theme_id", "dark_clean")
                                ?: "dark_clean"),
                            "vibrate_on_press" to preferenceBoolean("vibrate_on_press", true),
                            "sound_on_press" to preferenceBoolean("sound_on_press", false),
                            "auto_capitalize" to preferenceBoolean("auto_capitalize", true),
                            "popup_on_key_press" to preferenceBoolean("popup_on_key_press", true),
                            "show_number_row" to preferenceBoolean("show_number_row", true),
                            "one_handed_mode" to normalizedOneHandedMode(
                                preferenceString("one_handed_mode", "none"),
                            ),
                            "keyboard_vertical_offset" to normalizedOffset(
                                preferenceInt("keyboard_vertical_offset", 0),
                            ),
                            "prediction_enabled" to preferenceBoolean("prediction_enabled", true),
                             "autocorrect_mode" to normalizedAutocorrectMode(
                                 preferenceString("autocorrect_mode", "apply"),
                             ),
                             "custom_accent" to preferenceString("custom_accent", null),
                             "gradient_enabled" to preferenceBoolean("gradient_enabled", true),
                             "gradient_angle" to normalizedGradientAngle(
                                 preferenceInt("gradient_angle", 135),
                             ),
                             "overlay_prompt_shown" to preferenceBoolean("overlay_prompt_shown", false),
                        ))
                    }
                    "setPreference" -> {
                        val key = call.argument<String>("key") ?: run {
                            result.error("INVALID_KEY", "Key is null", null)
                            return@setMethodCallHandler
                        }
                        if (key !in ALLOWED_PREFERENCE_KEYS) {
                            result.error("INVALID_KEY", "Preference is not writable", null)
                            return@setMethodCallHandler
                        }

                        val value = call.argument<Any?>("value")
                        val editor = preferences.edit()
                        when {
                            key in ALLOWED_BOOLEAN_KEYS && value is Boolean -> {
                                editor.putBoolean(key, value)
                            }
                            key in ALLOWED_STRING_KEYS && value is String -> {
                                val normalized = when (key) {
                                    "one_handed_mode" -> normalizedOneHandedMode(value)
                                    "autocorrect_mode" -> normalizedAutocorrectMode(value)
                                    "theme_id" -> value.takeIf {
                                        it.length in 1..64 &&
                                            it.all { char ->
                                                char.isLetterOrDigit() ||
                                                    char == '_' ||
                                                    char == '-'
                                            }
                                    } ?: "dark_clean"
                                    else -> value
                                }
                                editor.putString(key, normalized)
                            }
                            key in ALLOWED_INT_KEYS && value is Number -> {
                                editor.putInt(key, normalizedGradientAngle(value.toInt()))
                            }
                            key == "keyboard_vertical_offset" && value is Number -> {
                                editor.putInt(key, normalizedOffset(value.toInt()))
                            }
                            else -> {
                                result.error("INVALID_TYPE", "Unsupported value for $key", null)
                                return@setMethodCallHandler
                            }
                        }
                        editor.apply()
                        result.success(true)
                    }
                    "setClipboardSettings" -> {
                        val enabled = call.argument<Boolean>("enabled")
                        val expiryMinutes = call.argument<Number>("expiryMinutes")?.toInt()
                        if (enabled == null || expiryMinutes == null) {
                            result.error("INVALID_CLIPBOARD_SETTINGS", "Clipboard settings are invalid", null)
                            return@setMethodCallHandler
                        }
                        preferences.edit()
                            .putBoolean("clipboard_enabled", enabled)
                            .putInt("clipboard_expiry_minutes", expiryMinutes.coerceIn(0, 10080))
                            .apply()
                        result.success(true)
                    }
                    "setThemeColors" -> {
                        val colors = call.arguments as? Map<*, *> ?: run {
                            result.error("INVALID_COLORS", "Theme colors are missing", null)
                            return@setMethodCallHandler
                        }
                        val invalid = colors.entries.firstOrNull { entry ->
                            val key = entry.key as? String
                            val value = entry.value as? String
                            key == null ||
                                key !in ALLOWED_THEME_KEYS ||
                                value == null ||
                                !isSafeColor(value)
                        }
                        if (invalid != null) {
                            result.error("INVALID_COLORS", "Theme colors are invalid", null)
                            return@setMethodCallHandler
                        }
                        val editor = preferences.edit()
                        colors.forEach { (key, value) ->
                            editor.putString("theme_$key", value as String)
                        }
                        editor.apply()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openOverlaySettings(): Boolean {
        val intents = listOf(
            Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                "package:$packageName".toUri(),
            ),
            Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in intents) {
            if (intent.resolveActivity(packageManager) == null) continue
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                return true
            } catch (_: Exception) {
                // Try the next Android settings intent.
            }
        }
        return false
    }

    private fun openSettingsActivity(intent: Intent): Boolean {
        if (intent.resolveActivity(packageManager) == null) return false
        return try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
    private fun isKeyboardEnabled(): Boolean {
        val id = inputMethodId
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_INPUT_METHODS) ?: return false
        return enabled.contains(id)
    }

    private fun isDefaultKeyboard(): Boolean {
        val id = inputMethodId
        val current = Settings.Secure.getString(contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD) ?: return false
        return current == id
    }

    private fun normalizedGradientAngle(value: Int): Int = value.coerceIn(0, 360)
}
