package com.colibry.desktop.display

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlin.math.abs

/**
 * Monitors encoder/receiver latency and decides when to downscale.
 * Target <100ms, hard threshold >300ms -> downscale.
 * Keeps EWMA smoothing to avoid flapping.
 */
class AdaptiveResolutionController {

    private var ewmaLatency: Double = 0.0
    private var stableLowCount: Int = 0
    private val alpha = 0.3

    private val _currentResolution = MutableStateFlow<ResolutionTier>(ResolutionTier.NATIVE)
    val currentResolution: StateFlow<ResolutionTier> = _currentResolution

    private val _latency = MutableStateFlow(0L)
    val latency: StateFlow<Long> = _latency

    enum class ResolutionTier(val label: String, val scale: Float) {
        NATIVE("Native", 1.0f),
        HD("720p", 0.66f),
        SD("480p", 0.44f)
    }

    fun onLatencySample(sampleMs: Long) {
        _latency.value = sampleMs
        ewmaLatency = if (ewmaLatency == 0.0) sampleMs.toDouble() else alpha * sampleMs + (1 - alpha) * ewmaLatency

        when {
            ewmaLatency > 300 -> {
                // Aggressively downscale
                when (_currentResolution.value) {
                    ResolutionTier.NATIVE -> _currentResolution.value = ResolutionTier.HD
                    ResolutionTier.HD -> _currentResolution.value = ResolutionTier.SD
                    ResolutionTier.SD -> Unit
                }
                stableLowCount = 0
            }
            ewmaLatency < 80 -> {
                stableLowCount++
                if (stableLowCount >= 20) { // ~10s at 500ms samples
                    when (_currentResolution.value) {
                        ResolutionTier.SD -> _currentResolution.value = ResolutionTier.HD
                        ResolutionTier.HD -> _currentResolution.value = ResolutionTier.NATIVE
                        ResolutionTier.NATIVE -> Unit
                    }
                    stableLowCount = 0
                }
            }
            else -> stableLowCount = 0
        }
    }

    fun scaledSize(baseW: Int, baseH: Int): Pair<Int, Int> {
        val s = _currentResolution.value.scale
        // Ensure even dimensions for encoder
        val w = ((baseW * s).toInt() / 2 * 2).coerceAtLeast(320)
        val h = ((baseH * s).toInt() / 2 * 2).coerceAtLeast(240)
        return w to h
    }

    fun reset() {
        ewmaLatency = 0.0
        stableLowCount = 0
        _currentResolution.value = ResolutionTier.NATIVE
    }
}
