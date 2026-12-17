package com.colibry.watch.shared

/** A face and theme selection, small enough to travel over the Wear Data Layer. */
data class WatchConfig(
    val face: WatchFaceId = WatchFaceId.TETRIS,
    val theme: SuiteTheme = SuiteTheme.MidnightAurora,
    val revision: Long = 0L,
) {
    /** Stable wire form: `face|theme|revision`. */
    fun encode(): String = "${face.key}|${theme.id}|$revision"

    companion object {
        fun decode(value: String?): WatchConfig {
            val parts = value?.split('|') ?: return WatchConfig()
            return WatchConfig(
                face = WatchFaceId.byKey(parts.getOrNull(0)),
                theme = SuiteTheme.byId(parts.getOrNull(1)),
                revision = parts.getOrNull(2)?.toLongOrNull() ?: 0L,
            )
        }
    }
}

/** Paths and keys shared by the phone companion and the Wear OS app. */
object SyncContract {
    const val CAPABILITY = "colibry_watch"

    const val PATH_CONFIG = "/colibry/watch/config"
    const val PATH_STATUS = "/colibry/watch/status"
    const val PATH_REQUEST_STATUS = "/colibry/watch/request-status"
    const val PATH_APPLIED = "/colibry/watch/applied"

    /** Watch Face Push package transfer; the face key is part of the payload. */
    const val PATH_WATCHFACE_INSTALL = "/colibry/watchface/install"
    const val PATH_WATCHFACE_ACTIVATE = "/colibry/watchface/activate"
    const val PATH_WATCHFACE_STATUS = "/colibry/watchface/status"

    const val KEY_FACE = "face"
    const val KEY_THEME = "theme"
    const val KEY_REVISION = "revision"
    const val KEY_SENT_AT = "sentAt"
    const val KEY_ACK = "ack"
    const val KEY_BATTERY = "battery"
    const val KEY_VERSION = "wearVersion"

    /** Wear OS watches are round today; keep a flag so layouts can adapt later. */
    const val WEAR_APP_VERSION = "1.0.0"
}
