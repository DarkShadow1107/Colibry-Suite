package com.colibry.desktop.display

import android.content.Context
import android.hardware.display.DisplayManager
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map

class DisplayObserver(private val context: Context) {

    private val dm = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager

    fun observe(): Flow<List<TargetDisplayInfo>> = callbackFlow<Unit> {
        val listener = object : DisplayManager.DisplayListener {
            override fun onDisplayAdded(displayId: Int) { trySend(Unit) }
            override fun onDisplayRemoved(displayId: Int) { trySend(Unit) }
            override fun onDisplayChanged(displayId: Int) { trySend(Unit) }
        }
        dm.registerDisplayListener(listener, null)
        trySend(Unit)
        awaitClose { dm.unregisterDisplayListener(listener) }
    }.buffer(Channel.CONFLATED)
        .map { ResolutionProbe.probeAll(context) }
        .distinctUntilChanged()

    fun currentPresentationDisplays(): List<TargetDisplayInfo> {
        val displays = dm.getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION)
        return displays.mapNotNull { try { ResolutionProbe.probe(context, it, TargetType.WIRELESS_DISPLAY) } catch (_: Exception) { null } }
    }
}
