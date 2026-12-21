package com.colibry.watch.wear

import android.content.Context
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.shared.WatchFaceId

class WatchPreferences(context: Context) {
    val prefs = context.getSharedPreferences("colibry-watch", Context.MODE_PRIVATE)

    // Older releases stored a preview selection separately from the installed
    // package. Those packages all used the default palette.
    val installed: WatchConfig?
        get() = prefs.getString("installed", null)?.let { WatchConfig.decode(it) }
            ?: WatchFaceId.all.find { it.key == prefs.getString("pushed-face", null) }
                ?.let { WatchConfig(it, SuiteTheme.MidnightAurora) }

    var activationUsed: Boolean
        get() = prefs.getBoolean("activation-used", false) ||
            prefs.getString("push-status", null)?.startsWith("Activated ") == true
        set(value) { prefs.edit().putBoolean("activation-used", value).apply() }

    var permissionDenied: Boolean
        get() = prefs.getBoolean("permission-denied", false)
        set(value) { prefs.edit().putBoolean("permission-denied", value).apply() }

    fun record(config: WatchConfig, result: String) {
        prefs.edit().putString("installed", config.encode()).putString("result", result).apply()
    }
}
