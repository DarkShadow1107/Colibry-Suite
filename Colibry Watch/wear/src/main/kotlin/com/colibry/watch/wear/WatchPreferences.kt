package com.colibry.watch.wear

import android.content.Context
import android.content.SharedPreferences
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.shared.WatchFaceId

/** Local watch state shared by the face, the picker and the Data Layer service. */
class WatchPreferences(context: Context) {
    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences("colibry-watch", Context.MODE_PRIVATE)

    var config: WatchConfig
        get() = WatchConfig(
            face = WatchFaceId.byKey(prefs.getString(KEY_FACE, null)),
            theme = SuiteTheme.byId(prefs.getString(KEY_THEME, null)),
            revision = prefs.getLong(KEY_REVISION, 0L),
        )
        set(value) {
            prefs.edit()
                .putString(KEY_FACE, value.face.key)
                .putString(KEY_THEME, value.theme.id)
                .putLong(KEY_REVISION, value.revision)
                .apply()
        }

    var reduceMotion: Boolean
        get() = prefs.getBoolean(KEY_REDUCE_MOTION, false)
        set(value) {
            prefs.edit().putBoolean(KEY_REDUCE_MOTION, value).apply()
        }

    var lastSyncAt: Long
        get() = prefs.getLong(KEY_LAST_SYNC, 0L)
        set(value) {
            prefs.edit().putLong(KEY_LAST_SYNC, value).apply()
        }

    /** Last face installed through Watch Face Push. */
    var pushedFace: String
        get() = prefs.getString(KEY_PUSHED_FACE, "") ?: ""
        set(value) {
            prefs.edit().putString(KEY_PUSHED_FACE, value).apply()
        }

    /** Human-readable result of the last push, shown by the watch picker. */
    var lastPushStatus: String
        get() = prefs.getString(KEY_PUSH_STATUS, "") ?: ""
        set(value) {
            prefs.edit().putString(KEY_PUSH_STATUS, value).apply()
        }

    fun register(listener: SharedPreferences.OnSharedPreferenceChangeListener) =
        prefs.registerOnSharedPreferenceChangeListener(listener)

    fun unregister(listener: SharedPreferences.OnSharedPreferenceChangeListener) =
        prefs.unregisterOnSharedPreferenceChangeListener(listener)

    private companion object {
        const val KEY_FACE = "face"
        const val KEY_THEME = "theme"
        const val KEY_REVISION = "revision"
        const val KEY_REDUCE_MOTION = "reduce-motion"
        const val KEY_LAST_SYNC = "last-sync"
        const val KEY_PUSHED_FACE = "pushed-face"
        const val KEY_PUSH_STATUS = "push-status"
    }
}
