package com.colibry.phone

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import android.view.Display

/** Main-thread lifetime: one ringing call, until Telecom silences or ends it. */
internal class IncomingCallWake(context: Context) : SensorEventListener, DisplayManager.DisplayListener {
    private val power = context.getSystemService(PowerManager::class.java)
    private val displays = context.getSystemService(DisplayManager::class.java)
    private val sensors = context.getSystemService(SensorManager::class.java)
    private val handler = Handler(Looper.getMainLooper())
    private var cpu: PowerManager.WakeLock? = null
    private var screen: PowerManager.WakeLock? = null
    var covered = false
        private set
    private var onCover: ((Boolean) -> Unit)? = null
    private var retry: (() -> Unit)? = null
    private var retriesLeft = 0
    private var waitingForUncover = false
    private var lastState = Display.STATE_UNKNOWN

    private fun displayState() = displays?.getDisplay(Display.DEFAULT_DISPLAY)?.state ?: Display.STATE_UNKNOWN

    // A pocket sensor can blank the panel while PowerManager is still interactive.
    fun isDark(): Boolean {
        if (power?.isInteractive == false) return true
        val state = displayState()
        return state != Display.STATE_ON && state != Display.STATE_UNKNOWN
    }

    @Suppress("DEPRECATION")
    fun begin(dark: Boolean, monitorCover: Boolean, onCover: (Boolean) -> Unit, reopen: () -> Unit) {
        end()
        // A display wake request can be deferred by pocket protection. Keep
        // audio preparation and the sensor callback running independently.
        cpu = acquire(PowerManager.PARTIAL_WAKE_LOCK, "Ringing")
        if (monitorCover) this.onCover = onCover
        if (dark || monitorCover) handler.post {
            runCatching {
                val sm = sensors ?: return@runCatching
                (sm.getDefaultSensor(Sensor.TYPE_PROXIMITY, true) ?: sm.getDefaultSensor(Sensor.TYPE_PROXIMITY))?.let {
                    sm.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL, handler)
                }
            }.onFailure { Log.w(TAG, "Incoming proximity sensor unavailable", it) }
        }
        if (!dark) {
            // Keep an existing heads-up alert visible without waking the
            // display again if the user subsequently presses the power key.
            screen = acquire(PowerManager.SCREEN_BRIGHT_WAKE_LOCK, "Display")
            return
        }
        lastState = displayState()
        // Let Telecom deliver the full-screen intent while the display is
        // still off. Waking first can turn it into a second heads-up alert.
        retry = reopen
        retriesLeft = 4
        handler.postDelayed(checkDisplay, 450L)
        handler.postDelayed(checkDisplay, 1400L)
        handler.postDelayed(checkDisplay, 2600L)
        handler.postDelayed(checkDisplay, 5000L)
        handler.postDelayed({ stopWatching() }, TIMEOUT_MS)
        // Queue optional listeners behind the initial ring and launch requests.
        // Never take the handset proximity screen-off lock for an unanswered call.
        handler.post {
            runCatching { displays?.registerDisplayListener(this, handler) }
                .onFailure { Log.w(TAG, "Display listener unavailable", it) }
        }
    }

    private val checkDisplay = Runnable {
        if (retry == null || retriesLeft <= 0) return@Runnable
        // AOD can appear interactive, and an activity can be resumed behind
        // the keyguard. Require the actual call window to have input focus.
        if (!isDark() && CallManager.callWindowFocused) {
            stopWatching()
            return@Runnable
        }
        retry?.invoke()
        // A near reading must never suppress launch. Some Xiaomi firmware
        // keeps reporting near until the call window has already been drawn.
        if (--retriesLeft <= 0) {
            if (covered) waitingForUncover = true else stopWatching()
        }
    }

    override fun onDisplayAdded(displayId: Int) = Unit
    override fun onDisplayRemoved(displayId: Int) = Unit

    override fun onDisplayChanged(displayId: Int) {
        if (retry == null || displayId != Display.DEFAULT_DISPLAY) return
        val state = displayState()
        // Some devices only expose the return of AOD when uncovered.
        if (!covered && lastState == Display.STATE_OFF &&
            (state == Display.STATE_DOZE || state == Display.STATE_DOZE_SUSPEND || state == Display.STATE_ON)
        ) scheduleUncoverCheck()
        lastState = state
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (retry == null && onCover == null) return
        val distance = event.values[0]
        val near = distance >= 0f && distance < minOf(5f, event.sensor.maximumRange)
        if (near != covered) onCover?.invoke(near)
        if (covered && !near && retry != null) scheduleUncoverCheck()
        covered = near
    }

    private fun scheduleUncoverCheck() {
        // Let System UI clear pocket protection. Sensor and display events
        // can arrive together; coalesce them into one bounded pair of checks.
        if (waitingForUncover || retriesLeft < 2) {
            if (uncoverBudgetUsed) return
            uncoverBudgetUsed = true
            waitingForUncover = false
            retriesLeft = 2
        }
        handler.removeCallbacks(uncoverCheck)
        handler.postDelayed(uncoverCheck, 200L)
        handler.postDelayed(uncoverCheck, 1200L)
    }

    private var uncoverBudgetUsed = false
    private val uncoverCheck = Runnable { checkDisplay.run() }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    @Suppress("DEPRECATION")
    fun wakeDisplay() {
        // Each attempt needs a fresh acquisition for ACQUIRE_CAUSES_WAKEUP.
        release(screen)
        screen = acquire(PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP, "Display")
    }

    private fun acquire(flags: Int, name: String) = runCatching {
        power?.newWakeLock(flags, "ColibryPhone::$name")?.apply {
            setReferenceCounted(false)
            acquire(TIMEOUT_MS)
        }
    }.onFailure { Log.w(TAG, "$name wake lock unavailable", it) }.getOrNull()

    private fun release(lock: PowerManager.WakeLock?) {
        runCatching { if (lock?.isHeld == true) lock.release() }
    }

    private fun stopWatching() {
        handler.removeCallbacksAndMessages(null)
        if (onCover == null) {
            runCatching { sensors?.unregisterListener(this) }
            covered = false
        }
        if (retry != null) runCatching { displays?.unregisterDisplayListener(this) }
        retry = null
        waitingForUncover = false
        uncoverBudgetUsed = false
    }

    fun end() {
        onCover = null
        stopWatching()
        release(screen)
        screen = null
        release(cpu)
        cpu = null
    }

    private companion object {
        const val TIMEOUT_MS = 5 * 60 * 1000L
        const val TAG = "ColibryPhone"
    }
}
