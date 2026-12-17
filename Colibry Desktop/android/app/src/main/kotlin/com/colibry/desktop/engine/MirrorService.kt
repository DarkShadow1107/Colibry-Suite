package com.colibry.desktop.engine

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Binder
import android.os.IBinder
import androidx.core.app.NotificationCompat
import com.colibry.desktop.MainActivity
import com.colibry.desktop.R
import com.colibry.desktop.ColibryDesktopApp
import com.colibry.desktop.linux.FedoraEnvironment
import com.colibry.desktop.linux.LinuxDistro

/** The only owner of capture tokens, virtual displays and presentations. */
class MirrorService : Service() {
    lateinit var engine: MirrorEngine
        private set
    inner class LocalBinder : Binder() {
        val service: MirrorService get() = this@MirrorService
    }
    private val binder = LocalBinder()
    private var foreground = false
    private var installing: FedoraEnvironment? = null

    override fun onCreate() {
        super.onCreate()
        engine = MirrorEngine(this, ::finishForeground)
    }
    override fun onBind(intent: Intent?): IBinder = binder

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_INSTALL, ACTION_CAPTURE, ACTION_DESKTOP, ACTION_FEDORA -> {
                if (foreground) return START_NOT_STICKY
                val capture = intent.action == ACTION_CAPTURE
                try {
                    // Meet Android's foreground deadline even if a recovery
                    // operation started just before this request arrived.
                    startForeground(ColibryDesktopApp.NOTIFICATION_ID, notification(),
                        if (capture) ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                        else ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
                    foreground = true
                    val targetId = intent.getIntExtra("displayId", -1)
                    when (intent.action) {
                        ACTION_INSTALL, ACTION_FEDORA -> {
                            val app = application as ColibryDesktopApp
                            check(app.busyDistro.value == null) { "Finish the current Linux operation first." }
                            val guest = app.environments.getValue(LinuxDistro.fromId(intent.getStringExtra(EXTRA_DISTRO)))
                            if (intent.action == ACTION_INSTALL) {
                                installing = guest
                                check(guest.prepareDesktop(complete = {
                                    if (installing === guest) finishForeground()
                                })) { "Could not start ${guest.distro.title} setup." }
                            } else {
                                engine.startLinux(targetId, guest, intent.getBooleanExtra(EXTRA_LOWER_DISPLAY_LOAD, false))
                            }
                        }
                        ACTION_CAPTURE -> {
                            val token = intent.getParcelableExtra("data", Intent::class.java)
                                ?: throw IllegalArgumentException("Screen capture permission was cancelled")
                            engine.startCapture(intent.getIntExtra("resultCode", 0), token, targetId)
                        }
                        ACTION_DESKTOP -> engine.startDesktop(targetId)
                    }
                    updateNotification()
                } catch (error: Exception) {
                    engine.reportFailure(error.message ?: "The display session could not start")
                    finishForeground()
                }
            }
            ACTION_PAUSE -> { engine.pause(); updateNotification() }
            ACTION_RESUME -> { engine.resume(); updateNotification() }
            ACTION_STOP -> {
                if (engine.state.value != EngineState.IDLE) engine.stop()
                else installing?.stop()
            }
        }
        return START_NOT_STICKY // Projection tokens must never be replayed after process death.
    }

    private fun finishForeground() {
        installing = null
        if (foreground) stopForeground(STOP_FOREGROUND_REMOVE)
        foreground = false
        stopSelf()
    }

    private fun notification(): Notification {
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        fun action(name: String, code: Int) = PendingIntent.getService(this, code,
            Intent(this, MirrorService::class.java).setAction(name), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val paused = engine.state.value == EngineState.PAUSED
        val builder = NotificationCompat.Builder(this, ColibryDesktopApp.CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_launcher_monochrome)
            .setContentTitle("Desktop · external display")
            .setContentText(installing?.let { "Preparing ${it.distro.title} · tap for progress" }
                ?: "Tap for desktop, touchpad and display controls")
            .setContentIntent(open).setOngoing(true).setOnlyAlertOnce(true)
            .addAction(R.drawable.ic_launcher_monochrome, "Stop", action(ACTION_STOP, 1))
        if (engine.state.value in setOf(EngineState.MIRRORING, EngineState.PAUSED)) builder.addAction(R.drawable.ic_launcher_monochrome,
            if (paused) "Resume" else "Pause", action(if (paused) ACTION_RESUME else ACTION_PAUSE, 2))
        return builder.build()
    }
    fun updateNotification() {
        if (!foreground) return
        (getSystemService(NOTIFICATION_SERVICE) as android.app.NotificationManager)
            .notify(ColibryDesktopApp.NOTIFICATION_ID, notification())
    }
    override fun onDestroy() {
        installing?.stop()
        installing = null
        foreground = false
        engine.dispose()
        super.onDestroy()
    }

    companion object {
        const val ACTION_CAPTURE = "mirror_capture"
        const val ACTION_DESKTOP = "mirror_desktop"
        const val ACTION_FEDORA = "mirror_fedora"
        const val ACTION_INSTALL = "fedora_install"
        const val EXTRA_DISTRO = "linuxDistro"
        const val EXTRA_LOWER_DISPLAY_LOAD = "lowerDisplayLoad"
        const val ACTION_PAUSE = "mirror_pause"
        const val ACTION_RESUME = "mirror_resume"
        const val ACTION_STOP = "mirror_stop"
    }
}
