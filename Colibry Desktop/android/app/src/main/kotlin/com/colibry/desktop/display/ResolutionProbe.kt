package com.colibry.desktop.display

import android.content.Context
import android.hardware.display.DisplayManager
import android.util.DisplayMetrics
import android.view.Display

object ResolutionProbe {

    fun probe(context: Context, display: Display, type: TargetType = TargetType.UNKNOWN): TargetDisplayInfo {
        val metrics = DisplayMetrics()
        display.getRealMetrics(metrics)

        val mode = try { display.mode } catch (_: Exception) { null }
        val supported = try { display.supportedModes.toList() } catch (_: Exception) { emptyList() }

        // Prefer mode physical size when available (more accurate than metrics)
        val w = mode?.physicalWidth ?: metrics.widthPixels
        val h = mode?.physicalHeight ?: metrics.heightPixels

        // FLAG_PRESENTATION describes eligibility, not the transport. Public
        // Display APIs do not reliably identify HDMI versus Miracast.
        val isWireless = type == TargetType.WIRELESS_DISPLAY

        return TargetDisplayInfo(
            displayId = display.displayId,
            name = display.name ?: "Display ${display.displayId}",
            width = w,
            height = h,
            densityDpi = metrics.densityDpi,
            refreshRate = display.refreshRate,
            supportedModes = supported,
            currentMode = mode,
            flags = display.flags,
            isWireless = isWireless,
            type = when {
                type != TargetType.UNKNOWN -> type
                isWireless -> TargetType.WIRELESS_DISPLAY
                else -> TargetType.UNKNOWN
            }
        )
    }

    fun probeAll(context: Context): List<TargetDisplayInfo> {
        val dm = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        return dm.displays.filter {
            it.isValid && it.displayId != Display.DEFAULT_DISPLAY &&
                (it.flags and Display.FLAG_PRIVATE == 0 || it.flags and Display.FLAG_PRESENTATION != 0)
        }.mapNotNull { display ->
            try { probe(context, display) } catch (_: Exception) { null }
        }
    }

    fun bestModeForLatency(current: TargetDisplayInfo, latencyMs: Long): Display.Mode? {
        // Called by AdaptiveResolutionController - pick smaller mode if latency high.
        val modes = current.supportedModes.sortedByDescending { it.physicalWidth * it.physicalHeight }
        if (modes.isEmpty()) return null
        return when {
            latencyMs > 300 -> modes.minByOrNull { it.physicalWidth * it.physicalHeight } // smallest
            latencyMs > 150 -> modes.getOrNull(modes.size / 2) // middle
            else -> current.currentMode // keep native
        }
    }
}
