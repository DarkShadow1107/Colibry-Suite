package com.colibry.dots

import android.app.NotificationManager
import android.content.Intent
import android.os.SystemClock
import android.provider.Settings
import android.view.inspector.WindowInspector
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Opt in on an unlocked test device with both grants. Never changes special access. */
@RunWith(AndroidJUnit4::class)
class RideLifecycleTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val notifications = context.getSystemService(NotificationManager::class.java)

    private fun await(label: String, condition: () -> Boolean) {
        val end = SystemClock.elapsedRealtime() + 10_000
        while (!condition()) {
            if (SystemClock.elapsedRealtime() >= end) fail("$label: ${Ride.state.value}")
            SystemClock.sleep(40)
        }
    }

    private fun windows() = WindowInspector.getGlobalWindowViews().count { it is CueView }
    private fun notices() = notifications.activeNotifications.count { it.notification.channelId == CHANNEL }
    private fun workers() = Thread.getAllStackTraces().keys.count { it.isAlive && it.name == "Dots sensors" }

    @Test fun startPauseResumeStop() {
        val cycles = InstrumentationRegistry.getArguments().getString("rideCycles")?.toInt() ?: 0
        assumeTrue(cycles > 0)
        val activity = instrumentation.startActivitySync(
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        try {
            assertTrue(Settings.canDrawOverlays(context) && context.canNotify())
            await("activity focus") { activity.hasWindowFocus() }
            var previous = ""
            repeat(cycles) {
                instrumentation.runOnMainSync {
                    Ride.start(activity)
                    Ride.start(activity)
                }
                await("start $it") {
                    Ride.state.value.phase in listOf(Phase.ACTIVE, Phase.CALIBRATING) &&
                        windows() == 1 && workers() == 1 && notices() == 1
                }
                val id = Ride.state.value.id
                assertNotEquals(previous, id)
                if (previous.isNotEmpty()) context.startService(context.command(STOP, previous))
                Ride.send(context, PAUSE)
                await("pause $it") {
                    Ride.state.value.manual && windows() == 0 && workers() == 0 && notices() == 1
                }
                Ride.send(context, RESUME)
                await("resume $it") {
                    !Ride.state.value.manual && windows() == 1 && workers() == 1 && notices() == 1
                }
                assertEquals(id, Ride.state.value.id)
                Ride.send(context, STOP)
                Ride.send(context, STOP)
                await("stop $it") {
                    Ride.state.value.phase == Phase.OFF && windows() == 0 && workers() == 0 && notices() == 0
                }
                previous = id
            }
        } finally {
            context.stopService(Intent(context, RideService::class.java))
            instrumentation.runOnMainSync { activity.finish() }
        }
    }
}
