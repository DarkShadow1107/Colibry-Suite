package com.colibry.dots

internal enum class Phase(val title: String) {
    OFF("Off"), STARTING("Starting"), CALIBRATING("Calibrating"), ACTIVE("Active"),
    PAUSED("Paused"), STOPPING("Stopping"), PERMISSION("Needs permission")
}

internal data class RideState(
    val id: String = "",
    val phase: Phase = Phase.OFF,
    val detail: String = "",
    val manual: Boolean = false,
    val hz: Int = 0,
    val confidence: Int = 0,
    val frameMs: Int = 0
) {
    val running get() = id.isNotEmpty()
}

internal enum class Decision { RUN, PAUSE, LOCK, COOL, REVOKED }

internal class RideCycle {
    var manual = false

    fun evaluate(allowed: Boolean, locked: Boolean, hot: Boolean): Decision {
        if (!allowed) return Decision.REVOKED
        return when {
            manual -> Decision.PAUSE
            locked -> Decision.LOCK
            hot -> Decision.COOL
            else -> Decision.RUN
        }
    }
}
