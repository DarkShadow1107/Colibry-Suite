package com.colibry.watch.phone.data

import android.content.Context

/** Small persisted UI preferences for the phone companion. */
class AppPreferences(context: Context) {
    private val prefs = context.applicationContext
        .getSharedPreferences("colibry-watch-phone", Context.MODE_PRIVATE)

    var themeId: String
        get() = prefs.getString(KEY_THEME, null) ?: "midnight"
        set(value) = prefs.edit().putString(KEY_THEME, value).apply()

    var autoPush: Boolean
        get() = prefs.getBoolean(KEY_AUTO_PUSH, false)
        set(value) = prefs.edit().putBoolean(KEY_AUTO_PUSH, value).apply()

    var livePreviews: Boolean
        get() = prefs.getBoolean(KEY_LIVE_PREVIEWS, true)
        set(value) = prefs.edit().putBoolean(KEY_LIVE_PREVIEWS, value).apply()

    var reduceMotion: Boolean
        get() = prefs.getBoolean(KEY_REDUCE_MOTION, false)
        set(value) = prefs.edit().putBoolean(KEY_REDUCE_MOTION, value).apply()

    private companion object {
        const val KEY_THEME = "theme"
        const val KEY_AUTO_PUSH = "auto-push"
        const val KEY_LIVE_PREVIEWS = "live-previews"
        const val KEY_REDUCE_MOTION = "reduce-motion"
    }
}
