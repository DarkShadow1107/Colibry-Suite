package com.colibry.watch.shared

/** A face and theme selection, small enough to travel over the Wear Data Layer. */
data class WatchConfig(
    val face: WatchFaceId = WatchFaceId.TETRIS,
    val theme: SuiteTheme = SuiteTheme.MidnightAurora,
    val revision: Long = 0L,
) {
    val assetKey: String
        get() = face.key + if (theme == SuiteTheme.MidnightAurora) "" else theme.id

    /** Stable wire form: `face|theme|revision`. */
    fun encode(): String = "${face.key}|${theme.id}|$revision"

    companion object {
        fun selection(value: String): WatchConfig? {
            val config = decode(value)
            return config.takeIf { it.revision > 0 && it.encode() == value }
        }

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

    const val PATH_STATUS = "/colibry/watch/status"
    // Keep requests below the Data Layer's 100 KB message limit, including metadata.
    const val PATH_PACKAGE = "/colibry/watchface/package"
    const val CHUNK_BYTES = 80 * 1024
    const val MAX_PACKAGE_BYTES = 2 * 1024 * 1024

    const val KEY_FACE = "face"
    const val KEY_THEME = "theme"
    const val KEY_REVISION = "revision"
    const val KEY_SENT_AT = "sentAt"
    const val KEY_ACK = "ack"
    const val KEY_BATTERY = "battery"
    const val KEY_VERSION = "wearVersion"
}
