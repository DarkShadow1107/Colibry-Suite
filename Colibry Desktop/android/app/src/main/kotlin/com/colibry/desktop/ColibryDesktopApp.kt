package com.colibry.desktop

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import com.google.android.gms.cast.framework.CastContext
import com.colibry.desktop.linux.FedoraEnvironment
import com.colibry.desktop.linux.LinuxDistro
import kotlinx.coroutines.flow.MutableStateFlow

class ColibryDesktopApp : Application() {
    internal val busyDistro = MutableStateFlow<LinuxDistro?>(null)
    internal val environments by lazy { LinuxDistro.entries.associateWith { FedoraEnvironment(this, it, busyDistro) } }
    internal val fedora get() = environments.getValue(LinuxDistro.FEDORA)
    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        // Lazily init CastContext so discovery is ready when UI asks.
        try {
            CastContext.getSharedInstance(this)
        } catch (_: Exception) {
            // Cast not available on this device / no Play Services - not fatal.
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                getString(R.string.mirror_notification_channel),
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Screen mirroring status"
                setShowBadge(false)
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }
    }

    companion object {
        const val CHANNEL_ID = "mirror_active"
        const val NOTIFICATION_ID = 1001
    }
}
