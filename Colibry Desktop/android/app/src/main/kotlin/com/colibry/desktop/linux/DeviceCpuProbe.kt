package com.colibry.desktop.linux

import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

/** Brief single-thread integer throughput sample. It is not a full device benchmark. */
internal object DeviceCpuProbe {
    data class Result(val millionsPerSecond: Double, val checksum: Long)

    suspend fun measure(): Result {
        val context = currentCoroutineContext()
        var state = 0x12345678L
        var rounds = 0L
        // Warm up the same workload before timing.
        repeat(50_000) { state = (state xor (state shl 13)) * 0x5deece66dL + 11 }
        val start = System.nanoTime()
        val duration = 750_000_000L
        do {
            repeat(1024) { state = (state xor (state shl 13)) * 0x5deece66dL + 11 }
            rounds += 1024
            context.ensureActive()
        } while (System.nanoTime() - start < duration)
        val elapsed = (System.nanoTime() - start).coerceAtLeast(1L)
        return Result(rounds * 1_000.0 / elapsed, state)
    }
}
