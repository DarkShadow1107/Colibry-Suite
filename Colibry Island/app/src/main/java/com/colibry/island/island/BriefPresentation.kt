package com.colibry.island.island

import com.colibry.island.data.ExtraSettings

internal enum class BriefDataStatus { HIDDEN, DISABLED, UNAVAILABLE, READY }

/** Values are removed here, before either visible text or accessibility semantics are composed. */
internal data class BriefDetails(
    val stepsStatus: BriefDataStatus,
    val steps: Long?,
)

internal fun briefDetails(
    extras: ExtraSettings,
    locked: Boolean,
    steps: Long?,
): BriefDetails {
    if (locked) return BriefDetails(BriefDataStatus.HIDDEN, null)
    val visibleSteps = steps?.takeIf { extras.steps && it >= 0 }
    val stepsStatus = when {
        !extras.steps -> BriefDataStatus.DISABLED
        visibleSteps == null -> BriefDataStatus.UNAVAILABLE
        else -> BriefDataStatus.READY
    }
    return BriefDetails(stepsStatus, visibleSteps)
}
