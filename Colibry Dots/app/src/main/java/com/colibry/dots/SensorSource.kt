package com.colibry.dots

import android.content.Context
import android.hardware.*
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.SystemClock
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.*

internal data class Reading(val cue: Cue = Cue(), val hz: Int = 0)

internal class SensorSource(
    context: Context,
    rotation: Int,
    private val publish: (Reading) -> Unit,
    private val failure: () -> Unit
) : SensorEventListener, AutoCloseable {
    private val sensors = context.getSystemService(SensorManager::class.java)
    private val gravitySensor = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY)
    private val attitude = sensors.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
    private val raw = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val linear = sensors.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION)
        ?.takeIf { gravitySensor != null || attitude != null }
    private val thread = HandlerThread("Dots sensors")
    private val main = Handler(Looper.getMainLooper())
    private val scheduled = AtomicBoolean()
    private val estimator = MotionEstimator()
    private val quaternion = FloatArray(4)
    private val matrix = FloatArray(9)
    private val previous = FloatArray(4)
    private var gravity: Vec? = null
    private var tilt: Vec? = null
    private var speed = 0f
    private var lastAngle = 0L
    private var lastGravity = 0L
    private var last = 0L
    private var count = 0
    private var startNs = 0L
    private var hz = 0
    private var lastGood = SystemClock.elapsedRealtime()
    @Volatile private var closed = false
    @Volatile private var latest = Reading()
    @Volatile var displayRotation = rotation

    companion object {
        fun supported(context: Context): Boolean {
            val sm = context.getSystemService(SensorManager::class.java)
            return sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null ||
                (sm.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION) != null &&
                    (sm.getDefaultSensor(Sensor.TYPE_GRAVITY) != null ||
                        sm.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR) != null))
        }
    }

    fun start(): Boolean {
        thread.start()
        val worker = Handler(thread.looper)
        fun listen(sensor: Sensor?) = sensor != null && sensors.registerListener(this, sensor, 20_000, 0, worker)
        val orientation = listen(attitude)
        val fusedGravity = listen(gravitySensor)
        if (!((orientation || fusedGravity) && listen(linear)) && !listen(raw)) {
            close()
            return false
        }
        worker.post(object : Runnable {
            override fun run() {
                if (closed) return
                val gap = SystemClock.elapsedRealtime() - lastGood
                if (gap > 5000) {
                    main.post { if (!closed) failure() }
                    return
                }
                if (gap > 250) offer(Reading(estimator.reset("Waiting for motion sensors")))
                worker.postDelayed(this, 125)
            }
        })
        return true
    }

    private fun offer(value: Reading) {
        if (closed || latest == value) return
        latest = value
        if (scheduled.compareAndSet(false, true)) main.post {
            scheduled.set(false)
            if (!closed) publish(latest)
        }
    }

    override fun onSensorChanged(e: SensorEvent) {
        if (closed) return
        val now = e.timestamp
        // A stalled worker can receive a backlog with regular timestamp gaps.
        // Never replay old acceleration after the passenger has stopped moving.
        if (SystemClock.elapsedRealtimeNanos() - now > 250_000_000L) return
        val v = e.values
        if (e.sensor.type == Sensor.TYPE_GAME_ROTATION_VECTOR) {
            if (now <= lastAngle) return
            SensorManager.getQuaternionFromVector(quaternion, v)
            if (quaternion.any { !it.isFinite() }) return
            SensorManager.getRotationMatrixFromVector(matrix, v)
            tilt = Vec(matrix[6], matrix[7], matrix[8]) * SensorManager.GRAVITY_EARTH
            if (lastAngle > 0) {
                var dot = 0f
                for (i in 0..3) dot += quaternion[i] * previous[i]
                speed = 2f * acos(abs(dot).coerceIn(0f, 1f)) / ((now - lastAngle) * 1e-9f)
            }
            quaternion.copyInto(previous)
            lastAngle = now
            return
        }
        val vector = Vec(v[0], v[1], v[2])
        if (!vector.length.isFinite()) return
        if (e.sensor.type == Sensor.TYPE_GRAVITY) {
            if (now > lastGravity) { gravity = vector; lastGravity = now }
            return
        }
        if (now <= last) return
        val dt = (now - last) * 1e-9f
        last = now
        val rotationFresh = abs(now - lastAngle) < 250_000_000L
        val pose = tilt?.takeIf { rotationFresh }
        val fused = gravity?.takeIf { abs(now - lastGravity) < 250_000_000L } ?: pose
        // On accelerometer-only devices, estimate gravity with a slow filter.
        // Do not feed stale orientation back into the fused linear stream.
        val rawSample = e.sensor.type == Sensor.TYPE_ACCELEROMETER
        val g = fused ?: if (rawSample) {
            val old = gravity
            (if (old == null || dt > .25f) vector else old + (vector - old) * (1f - exp(-dt / 1.4f)))
                .also { gravity = it }
        } else return
        lastGood = SystemClock.elapsedRealtime()
        if (startNs == 0L) startNs = now
        count++
        if (now - startNs >= 1_000_000_000L) {
            hz = (count * 1e9 / (now - startNs)).roundToInt()
            startNs = now
            count = 0
        }
        val a = if (rawSample) vector - g else vector
        // Use the rotation vector for the current reading axes, and measured
        // gravity for removing the stationary component of raw acceleration.
        offer(Reading(estimator.sample(now, displayRotation, pose ?: g, a, if (rotationFresh) speed else 0f), hz))
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun close() {
        if (closed) return
        closed = true
        sensors.unregisterListener(this)
        thread.quitSafely()
        main.removeCallbacksAndMessages(null)
        latest = Reading()
    }
}
