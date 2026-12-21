package com.colibry.dots

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*

class RideTileService : TileService() {
    private var listener: Job? = null
    override fun onStartListening() {
        super.onStartListening()
        listener?.cancel()
        listener = CoroutineScope(Dispatchers.Main.immediate).launch {
            Ride.state.map { it.phase }.distinctUntilChanged().collect { phase ->
                qsTile?.apply {
                    state = if (Ride.state.value.running) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
                    label = "Dots"
                    subtitle = if (Ride.state.value.running) "${phase.title} · Stop" else "Start ride"
                    updateTile()
                }
            }
        }
    }

    override fun onStopListening() { listener?.cancel(); super.onStopListening() }
    override fun onDestroy() { listener?.cancel(); super.onDestroy() }

    override fun onClick() {
        if (Ride.state.value.running) {
            Ride.send(this, STOP)
            return
        }
        val open = Intent(this, MainActivity::class.java).setAction(CONFIRM)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(PendingIntent.getActivity(this, 2, open, PendingIntent.FLAG_IMMUTABLE))
        } else openLegacy(open)
    }

    // Android 12–13 do not have the PendingIntent overload.
    @android.annotation.SuppressLint("StartActivityAndCollapseDeprecated")
    @Suppress("DEPRECATION")
    private fun openLegacy(open: Intent) {
        if (Build.VERSION.SDK_INT < 34) startActivityAndCollapse(open)
    }
}
