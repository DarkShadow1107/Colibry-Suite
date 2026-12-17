package com.colibry.desktop.display

import android.view.Display

data class TargetDisplayInfo(
    val displayId: Int,
    val name: String,
    val width: Int,
    val height: Int,
    val densityDpi: Int,
    val refreshRate: Float,
    val supportedModes: List<Display.Mode>,
    val currentMode: Display.Mode?,
    val flags: Int,
    val isWireless: Boolean,
    val type: TargetType
) {
    val aspectRatio: Float
        get() = if (height == 0) 0f else width.toFloat() / height

    val aspectLabel: String
        get() = when {
            aspectRatio == 0f -> "?"
            kotlin.math.abs(aspectRatio - 16f/9f) < 0.05f -> "16:9"
            kotlin.math.abs(aspectRatio - 4f/3f) < 0.05f -> "4:3"
            kotlin.math.abs(aspectRatio - 21f/9f) < 0.08f -> "21:9"
            kotlin.math.abs(aspectRatio - 18f/9f) < 0.05f -> "18:9"
            kotlin.math.abs(aspectRatio - 1f) < 0.05f -> "1:1"
            else -> String.format("%.2f:1", aspectRatio)
        }

    val resolutionLabel: String
        get() = "${width}x$height"

    val summary: String
        get() = "$resolutionLabel | $aspectLabel | ${refreshRate.toInt()}Hz"
}

enum class TargetType {
    WIRELESS_DISPLAY, // Miracast / WifiDisplay via DisplayManager
    CHROMECAST,       // Google Cast device
    UNKNOWN
}

enum class MirrorMode {
    FULL_SCREEN,
    SINGLE_APP
}
