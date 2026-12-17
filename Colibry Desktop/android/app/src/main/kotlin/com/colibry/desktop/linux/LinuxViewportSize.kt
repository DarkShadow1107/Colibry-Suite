package com.colibry.desktop.linux

import kotlin.math.roundToInt
import kotlin.math.sqrt

internal data class LinuxViewportSize(val width: Int, val height: Int) {
    val isSupported: Boolean
        get() = width in 1..MAX_EDGE && height in 1..MAX_EDGE && width.toLong() * height <= MAX_PIXELS

    companion object {
        const val MAX_EDGE = 3840
        private const val MAX_PIXELS = 8_294_400L

        fun forOnDeviceViewport(width: Int, height: Int, lowerLoad: Boolean): LinuxViewportSize {
            require(width > 0 && height > 0)
            val shortEdgeLimit = if (lowerLoad) 720.0 / minOf(width, height) else 1.0
            val scale = minOf(
                1.0, shortEdgeLimit, MAX_EDGE.toDouble() / maxOf(width, height),
                sqrt(MAX_PIXELS.toDouble() / (width.toLong() * height)),
            )
            val size = LinuxViewportSize((width * scale).roundToInt().coerceAtLeast(1),
                (height * scale).roundToInt().coerceAtLeast(1))
            return if (size.isSupported) size
                else LinuxViewportSize((width * scale).toInt().coerceAtLeast(1), (height * scale).toInt().coerceAtLeast(1))
        }
    }
}
