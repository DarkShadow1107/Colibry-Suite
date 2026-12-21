package com.colibry.dots

import android.app.*
import android.content.*
import android.content.pm.ServiceInfo
import android.hardware.display.DisplayManager
import android.os.*
import android.provider.Settings
import android.view.Display
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*
import java.util.UUID
import kotlin.math.roundToInt

internal const val CHANNEL = "ride"
private const val NOTICE = 23
internal const val START = "ride.start"
internal const val PAUSE = "ride.pause"
internal const val RESUME = "ride.resume"
internal const val RECENTER = "ride.recenter"
internal const val STOP = "ride.stop"
internal const val CONFIRM = "ride.confirm"

internal fun Context.createChannel() {
    getSystemService(NotificationManager::class.java).createNotificationChannel(
        NotificationChannel(CHANNEL, "Ride controls", NotificationManager.IMPORTANCE_LOW).apply {
            description = "Pause, resume or stop the dots during a ride."
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        })
}

internal fun Context.canNotify(): Boolean {
    val manager = getSystemService(NotificationManager::class.java)
    return manager.areNotificationsEnabled() &&
        (manager.getNotificationChannel(CHANNEL)?.importance ?: 0) > NotificationManager.IMPORTANCE_NONE
}

internal fun Context.command(action: String, id: String) =
    Intent(this, RideService::class.java).setAction(action)
        .setIdentifier("$id:$action").putExtra("ride", id)

internal object Ride {
    val state = MutableStateFlow(RideState())

    fun start(activity: Activity) {
        if (state.value.running || activity.isFinishing || !activity.hasWindowFocus()) return
        if (!Settings.canDrawOverlays(activity) || !activity.canNotify()) {
            state.value = RideState(phase = Phase.PERMISSION, detail = "Enable both ride permissions first.")
            return
        }
        val id = UUID.randomUUID().toString()
        state.value = RideState(id, Phase.STARTING)
        try {
            activity.startForegroundService(activity.command(START, id))
        } catch (_: RuntimeException) {
            state.value = RideState(detail = "Android could not start a ride. Open Dots and try again.")
        }
    }

    fun send(context: Context, action: String) {
        val id = state.value.id
        if (id.isEmpty()) return
        try {
            context.startService(context.command(action, id))
        } catch (_: IllegalStateException) {
            if (action == STOP) context.stopService(Intent(context, RideService::class.java))
        }
    }
}

class RideService : Service(), DisplayManager.DisplayListener {
    private val handler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val power by lazy { getSystemService(PowerManager::class.java) }
    private val displays by lazy { getSystemService(DisplayManager::class.java) }
    private val manager by lazy { getSystemService(NotificationManager::class.java) }
    private val ops by lazy { getSystemService(AppOpsManager::class.java) }
    private val keyguard by lazy { getSystemService(KeyguardManager::class.java) }
    private var window: CueWindow? = null
    private var source: SensorSource? = null
    private var started = 0L
    private var id = ""
    private var options: Options? = null
    private val cycle = RideCycle()
    private var lastReading = Reading()
    private var screenOff = false
    private var stopping = false
    private var rotation = -1
    private var lastNotice: Phase? = null
    private var lastManual = false
    private val thermal = PowerManager.OnThermalStatusChangedListener { reconcile() }
    private val access = AppOpsManager.OnOpChangedListener { _, _ -> handler.post { reconcile() } }
    private val events = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> screenOff = true
                Intent.ACTION_SCREEN_ON, Intent.ACTION_USER_PRESENT -> screenOff = false
            }
            reconcile()
        }
    }
    private val tick = object : Runnable {
        override fun run() {
            reconcile()
            if (stopping) return
            if (window?.safeForTouch() == false) {
                finish("Android can no longer display the dots safely.")
                return
            }
            if (SystemClock.elapsedRealtime() - started > 5000 && manager.activeNotifications.none { it.id == NOTICE }) {
                finish("Ride controls disappeared. Start a new ride to continue.")
                return
            }
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val key = intent?.getStringExtra("ride")
        val action = intent?.action
        if (id.isEmpty()) {
            if (action != START || key.isNullOrEmpty() || Ride.state.value.id != key) {
                stopSelfResult(startId)
                return START_NOT_STICKY
            }
            id = key
            started = SystemClock.elapsedRealtime()
            try {
                createChannel()
                val notification = notice(Phase.STARTING)
                if (Build.VERSION.SDK_INT >= 34) {
                    startForeground(NOTICE, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
                } else startForeground(NOTICE, notification)
                lastNotice = Phase.STARTING
                observe()
            } catch (_: RuntimeException) {
                finish("Android could not show ride controls. Check permissions and battery restrictions.")
            }
        } else if (key == id && !stopping) {
            when (action) {
                STOP -> finish("Ride stopped.")
                PAUSE -> { cycle.manual = true; reconcile() }
                RESUME -> { cycle.manual = false; reconcile() }
                RECENTER -> { releaseCues(); reconcile() }
            }
        }
        return START_NOT_STICKY
    }

    private fun observe() {
        ContextCompat.registerReceiver(this, events, IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)
            addAction(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
            addAction(NotificationManager.ACTION_NOTIFICATION_CHANNEL_BLOCK_STATE_CHANGED)
        }, ContextCompat.RECEIVER_NOT_EXPORTED)
        displays.registerDisplayListener(this, handler)
        power.addThermalStatusListener(mainExecutor, thermal)
        ops.startWatchingMode(AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, packageName, access)
        handler.post(tick)
        scope.launch {
            settingsStore.data.catch { finish("Unable to read Dots settings.") }.collect {
                options = it
                window?.view?.options = it
                reconcile()
            }
        }
    }

    private fun reconcile() {
        if (stopping || id.isEmpty()) return
        val display = displays.getDisplay(Display.DEFAULT_DISPLAY)
        val locked = screenOff || !power.isInteractive || keyguard.isKeyguardLocked ||
            display == null || display.state != Display.STATE_ON
        val decision = cycle.evaluate(Settings.canDrawOverlays(this) && canNotify(),
            locked, power.currentThermalStatus >= PowerManager.THERMAL_STATUS_SEVERE)
        when (decision) {
            Decision.REVOKED -> finish("Restore overlay and notification access to start again.", true)
            Decision.RUN -> {
                val settings = options ?: return
                try {
                    if (rotation != display.rotation) {
                        releaseCues()
                        rotation = display.rotation
                    }
                    if (source == null) {
                        val layer = CueWindow(this)
                        window = layer
                        layer.view.options = settings
                        layer.attach()
                        val reader = SensorSource(this, rotation, { sample ->
                            lastReading = sample
                            layer.view.show(sample.cue)
                            val phase = if (sample.cue.ready) Phase.ACTIVE else Phase.CALIBRATING
                            if (Ride.state.value.phase != phase || Ride.state.value.detail != sample.cue.hint)
                                report(phase, sample.cue.hint)
                        }, { finish("Sensor data stopped. Try a new ride.") })
                        source = reader
                        if (!reader.start()) return finish("Motion sensors unavailable. You can still try the demo.")
                    }
                    window?.view?.batterySaver = power.isPowerSaveMode
                    report(if (lastReading.cue.ready) Phase.ACTIVE else Phase.CALIBRATING, lastReading.cue.hint)
                } catch (_: RuntimeException) {
                    finish("Could not display touch-through dots safely. Check overlay access.")
                }
            }
            else -> {
                releaseCues()
                report(Phase.PAUSED, when (decision) {
                    Decision.LOCK -> "Waiting for unlock"
                    Decision.COOL -> "Waiting for the phone to cool"
                    else -> "Resume when you’re ready."
                })
            }
        }
    }

    private fun report(phase: Phase, detail: String) {
        if (stopping) return
        Ride.state.value = RideState(id, phase, detail, cycle.manual,
            lastReading.hz, (100 * lastReading.cue.confidence).roundToInt(), window?.view?.frameMs ?: 0)
        if (phase != lastNotice || cycle.manual != lastManual) {
            lastNotice = phase
            lastManual = cycle.manual
            try { manager.notify(NOTICE, notice(phase)) }
            catch (_: RuntimeException) { finish("Could not update ride controls.") }
        }
    }

    private fun notice(phase: Phase): Notification {
        val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        fun action(name: String) = PendingIntent.getService(this, 0, command(name, id), flags)
        val open = PendingIntent.getActivity(this, 1, Intent(this, MainActivity::class.java), flags)
        return NotificationCompat.Builder(this, CHANNEL)
            .setContentTitle("Dots · ${phase.title}")
            .setContentText(if (phase == Phase.CALIBRATING) "Hold your phone steady and upright" else "Passenger motion cues")
            .setSmallIcon(R.drawable.ic_dots).setOngoing(true).setOnlyAlertOnce(true).setSilent(true)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setVisibility(NotificationCompat.VISIBILITY_SECRET)
            .setShowWhen(false)
            .setContentIntent(open).setDeleteIntent(action(STOP))
            .addAction(0, if (cycle.manual) "Resume" else "Pause", action(if (cycle.manual) RESUME else PAUSE))
            .addAction(0, "Stop", action(STOP)).build()
    }

    private fun releaseCues() {
        source?.close()
        source = null
        window?.close()
        window = null
        lastReading = Reading()
    }

    private fun finish(reason: String, permission: Boolean = false) {
        if (stopping) return
        stopping = true
        if (id.isNotEmpty() && Ride.state.value.id == id) Ride.state.value = RideState(id, Phase.STOPPING)
        handler.removeCallbacksAndMessages(null)
        scope.cancel()
        runCatching { unregisterReceiver(events) }
        runCatching { power.removeThermalStatusListener(thermal) }
        runCatching { ops.stopWatchingMode(access) }
        displays.unregisterDisplayListener(this)
        releaseCues()
        stopForeground(STOP_FOREGROUND_REMOVE)
        if (id.isNotEmpty() && Ride.state.value.id == id) {
            Ride.state.value = RideState(phase = if (permission) Phase.PERMISSION else Phase.OFF, detail = reason)
        }
        stopSelf()
    }

    override fun onDisplayChanged(displayId: Int) { if (displayId == Display.DEFAULT_DISPLAY) reconcile() }
    override fun onDisplayRemoved(displayId: Int) { if (displayId == Display.DEFAULT_DISPLAY) finish("Display disconnected.") }
    override fun onDisplayAdded(displayId: Int) = Unit
    override fun onTaskRemoved(rootIntent: Intent?) = finish("Ride stopped.")
    override fun onDestroy() {
        finish("Ride stopped.")
        super.onDestroy()
    }
    override fun onTimeout(startId: Int, fgsType: Int) = finish("Android ended this ride.")
}
