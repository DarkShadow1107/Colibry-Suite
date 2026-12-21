package com.colibry.agent

import android.content.Context

// Only inspect the end of the generated reply. Repeated headers, a shared
// sentence prefix or ordinary Markdown separators are not sufficient.
internal fun repeatedTail(text: String): Int? {
    val end = text.length
    if (end < 48) return null
    for (period in 1..minOf(640, end / 3)) {
        val copies = when {
            period < 6 -> 12
            period < 24 -> 6
            period < 48 -> 4
            else -> 3
        }
        val start = end - period * copies
        if (start < 0 || text[end - 1] != text[end - period - 1]) continue
        if (!text.regionMatches(start, text, start + period, end - start - period)) continue
        val unit = text.substring(start, start + period)
        if (unit.none(Char::isLetter) && period * copies < 160) continue
        // The last piece may extend partway into another copy.
        var first = start
        while (first > 0 && text[first - 1] == text[first - 1 + period]) first--
        val cut = first + period
        return if (text[cut - 1].isHighSurrogate()) cut + 1 else cut
    }
    return null
}

internal enum class BackendMode(val label: String) { AUTO("Auto"), CPU("CPU"), GPU("Adreno") }

internal fun Context.backendMode(): BackendMode {
    if (prefs.getBoolean("gpuRecovery", false) || !prefs.getBoolean("adreno", true)) return BackendMode.CPU
    return BackendMode.entries.firstOrNull { it.name == prefs.getString("backendMode", null) } ?: BackendMode.AUTO
}

internal fun Pack.speedKey() = "decode.${contextKey()}.${android.os.Build.VERSION.INCREMENTAL}"

// Require a meaningful win. Decoding a short text response and projecting
// photographs have very different compute and transfer costs.
internal fun preferGpu(mode: BackendMode, photos: Boolean, measuredWin: Boolean): Boolean = when (mode) {
    BackendMode.CPU -> false
    BackendMode.GPU -> true
    BackendMode.AUTO -> photos || measuredWin
}

internal fun gpuWon(cpu: Double, gpu: Double) = cpu > 0 && gpu / cpu >= 1.10
