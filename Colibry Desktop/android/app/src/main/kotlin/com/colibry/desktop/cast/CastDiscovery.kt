package com.colibry.desktop.cast

import android.content.Context
import com.google.android.gms.cast.framework.CastContext
import com.google.android.gms.cast.framework.CastState
import com.google.android.gms.cast.framework.CastStateListener
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.callbackFlow
import com.colibry.desktop.display.TargetDisplayInfo
import com.colibry.desktop.display.TargetType

data class CastDeviceInfo(
    val deviceId: String,
    val friendlyName: String,
    val modelName: String?
) {
    fun toTarget(): TargetDisplayInfo = TargetDisplayInfo(
        displayId = deviceId.hashCode(),
        name = friendlyName,
        width = 1920, // Cast reports via receiver; assume 1080p until handshake
        height = 1080,
        densityDpi = 320,
        refreshRate = 60f,
        supportedModes = emptyList(),
        currentMode = null,
        flags = 0,
        isWireless = true,
        type = TargetType.CHROMECAST
    )
}

class CastDiscovery(private val context: Context) {

    fun observeCastState(): Flow<Int> = callbackFlow {
        val castContext = try { CastContext.getSharedInstance(context) } catch (_: Exception) { null }
        if (castContext == null) {
            trySend(CastState.NO_DEVICES_AVAILABLE)
            close()
            return@callbackFlow
        }
        val listener = CastStateListener { state -> trySend(state) }
        castContext.addCastStateListener(listener)
        trySend(castContext.castState)
        awaitClose { castContext.removeCastStateListener(listener) }
    }

    // For richer discovery, MediaRouter can list routes. Simplified here to CastState.
    // Full route discovery can be added via MediaRouter.Callback if needed.
}
