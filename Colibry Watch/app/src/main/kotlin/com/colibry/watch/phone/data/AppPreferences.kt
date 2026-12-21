package com.colibry.watch.phone.data

import android.content.Context
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.WatchFaceId

/** Small persisted UI preferences for the phone companion. */
class AppPreferences(context: Context) {
    private val prefs = context.applicationContext
        .getSharedPreferences("colibry-watch-phone", Context.MODE_PRIVATE)

    var themeId: String
        get() = prefs.getString(KEY_THEME, null) ?: "midnight"
        set(value) = prefs.edit().putString(KEY_THEME, value).apply()

    // Preserve the old catalog palette on upgrade, independently of later app changes.
    val defaultFaceTheme = SuiteTheme.byId(prefs.getString("face-default", null) ?: themeId.also {
        prefs.edit().putString("face-default", it).apply()
    })
    fun faceTheme(face: WatchFaceId) =
        prefs.getString("face.${face.key}", null)?.let { SuiteTheme.byId(it) }
    fun setFaceTheme(face: WatchFaceId, theme: SuiteTheme) {
        prefs.edit().putString("face.${face.key}", theme.id).apply()
    }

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
