package com.colibry.desktop.linux

/** A coarse suggestion for running a Linux desktop alongside Android. */
internal object DeviceRecommendation {
    data class Result(val suggestion: String, val explanation: String)

    fun assess(totalBytes: Long, cpuMillionsPerSecond: Double? = null): Result {
        val gib = 1024L * 1024 * 1024
        if (totalBytes <= 0) return Result("Unavailable", "Android did not report total memory.")
        return when {
            totalBytes < 4 * gib -> Result(
                "Alpine with Xfce",
                "A lighter base may leave more memory for Android and desktop applications."
            )
            cpuMillionsPerSecond != null && cpuMillionsPerSecond < 200 -> Result(
                "Debian or Alpine with Xfce",
                "The short CPU sample was slow. A lighter base may help, but repeat the test if Android was busy."
            )
            totalBytes < 8 * gib -> Result(
                "Debian or Alpine with Xfce",
                "These are reasonable starting points when memory is limited."
            )
            else -> Result(
                "Any of the listed Linux desktops",
                "RAM is sufficient for trying all four. Application performance and graphics support can still vary."
            )
        }
    }
}
