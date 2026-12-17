package com.colibry.island.island

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Info
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.colibry.island.core.*
import com.colibry.island.data.*
import com.colibry.island.ui.MainActivity
import com.colibry.island.ui.IslandTheme
import kotlinx.coroutines.runBlocking
import org.junit.*
import org.junit.Assert.*
import org.junit.rules.ExternalResource
import org.junit.rules.RuleChain
import org.junit.runner.RunWith
import java.io.File
import java.util.concurrent.atomic.AtomicInteger

@RunWith(AndroidJUnit4::class)
class FollowupRegressionTest {
    private val compose = createAndroidComposeRule<MainActivity>()
    private val seed = object : ExternalResource() {
        override fun before() {
            val context = InstrumentationRegistry.getInstrumentation().targetContext
            InstrumentationRegistry.getInstrumentation().runOnMainSync {
                SettingsRepo.init(context); ExtrasRepo.init(context)
                SettingsRepo.update { IslandSettings(language = AppLanguage.EN, reduceEffects = true,
                    ) }
                ExtrasRepo.update { ExtraSettings() }
                IslandBus.media.value = null; IslandBus.chrono.value = emptyMap(); IslandBus.progress.value = emptyMap()
                IslandBus.calls.value = emptyMap(); IslandBus.live.value = emptyMap(); IslandBus.notice.value = null
                IslandBus.timer.value = null; IslandBus.stopwatch.value = null; IslandBus.payReady.value = null
                IslandBus.inbox.value = emptyList(); IslandBus.expanded.value = false; IslandBus.focus.value = null
                IslandBus.calibrating.value = false; IslandBus.keyguard.value = false; IslandBus.locked.value = false
                IslandBus.screenOn.value = true; IslandBus.shadeOpen.value = false; IslandBus.widthPreviewUntil.value = 0
            }
        }
    }
    @get:Rule val rules: RuleChain = RuleChain.outerRule(seed).around(compose)
    private fun render(content: @Composable () -> Unit) {
        compose.runOnUiThread { compose.activity.setContent { IslandTheme {
            Box(Modifier.fillMaxSize().background(Color.Black).padding(top = 32.dp), contentAlignment = Alignment.TopCenter) { content() }
        } } }
        compose.waitForIdle()
    }
    private fun screenshot(name: String) {
        val folder = File(compose.activity.getExternalFilesDir(null), "followup-previews").apply { mkdirs() }
        File(folder, "$name.png").outputStream().use { compose.onRoot().captureToImage().asAndroidBitmap().compress(Bitmap.CompressFormat.PNG, 100, it) }
    }
    private fun textColor(text: String): Color {
        var color = Color.Unspecified
        compose.onNodeWithText(text, useUnmergedTree = true).performSemanticsAction(SemanticsActions.GetTextLayoutResult) { get ->
            val results = mutableListOf<TextLayoutResult>(); assertTrue(get(results))
            color = results.single().layoutInput.style.color
        }
        return color
    }
    @After fun cleanup() = compose.runOnUiThread {
        IslandBus.chrono.value = emptyMap(); IslandBus.expanded.value = false; IslandBus.focus.value = null
        ExtrasRepo.update { ExtraSettings() }
    }

    @Test fun customTextReachesBothRenderersAndCanBeTurnedOff() {
        val custom = Color(0xFF47D5F0)
        val s = SettingsRepo.current.copy(textColorEnabled = true, textColor = 0xFF47D5F0)
        val notice = Notice("Text sample", icon = Icons.Rounded.Info, tint = Tints.Blue)
        render { CompactContent(Act.NoticeA(notice), s, 338.dp) }
        assertEquals(custom, textColor("Text sample"))
        val media = MediaInfo("text", "test.player", "Test track", "Artist", null, null, Tints.Lavender,
            180_000, 40_000, 0, 1f, false, true)
        render { ExpandedContent(Act.MediaA(media), s, null, BatteryInfo(70), 320.dp) }
        assertEquals(custom, textColor("Test track"))
        assertEquals(custom.copy(alpha = Tints.Gray.red), textColor("Artist"))
        screenshot("custom-text")
        render { ExpandedContent(Act.MediaA(media), s.copy(textColorEnabled = false), null, BatteryInfo(70), 320.dp) }
        assertEquals(Color.White, textColor("Test track"))
    }

    @Test fun recorderRemainsVisibleWhileItsAppIsInTheForeground() {
        val c = ChronoInfo("recorder", "com.google.android.apps.recorder", "Recording", null,
            System.currentTimeMillis() - 12_000, false, System.currentTimeMillis(), pausedMs = 12_000,
            recordingKind = RecordingKind.VOICE)
        val foreground = IslandBus.foregroundPackage.value
        val shadeOpen = IslandBus.shadeOpen.value
        try {
            compose.runOnUiThread {
                SettingsRepo.update { copy(cardTimer = false, cardRecording = true, hideWhenSourceOpen = true, collapseOnShade = false) }
                IslandBus.foregroundPackage.value = c.pkg
                IslandBus.shadeOpen.value = true
                IslandBus.chrono.value = mapOf(c.key to c)
            }
            render { IslandOverlay() }
            compose.onNodeWithText("0:12").assertIsDisplayed()
        } finally {
            compose.runOnUiThread {
                IslandBus.foregroundPackage.value = foreground
                IslandBus.shadeOpen.value = shadeOpen
            }
        }
    }

    @Test fun narrowRecorderSendsActualPauseResumeAndStopActions() {
        val context = compose.activity
        val received = AtomicInteger(0)
        val action = "com.colibry.island.TEST_RECORDER_CONTROL"
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent) { received.incrementAndGet() }
        }
        ContextCompat.registerReceiver(context, receiver, IntentFilter(action), ContextCompat.RECEIVER_NOT_EXPORTED)
        try {
            val pending = PendingIntent.getBroadcast(context, 411, Intent(action).setPackage(context.packageName), PendingIntent.FLAG_IMMUTABLE)
            val c = ChronoInfo("recorder", "com.google.android.apps.recorder", "Recording", null,
                System.currentTimeMillis() - 12_000, false, System.currentTimeMillis(), stop = pending, pause = pending,
                recordingKind = RecordingKind.VOICE)
            render { ExpandedContent(Act.ChronoA(c), SettingsRepo.current, null, BatteryInfo(70), 216.dp) }
            compose.onNodeWithContentDescription("Pause recording").assertIsDisplayed().performClick()
            compose.waitUntil(10_000) { received.get() == 1 }
            assertNull("The island waits for confirmation from the real recorder", c.pausedMs)
            render { ExpandedContent(Act.ChronoA(c.copy(pausedMs = 12_000, resume = pending)), SettingsRepo.current, null, BatteryInfo(70), 216.dp) }
            compose.onNodeWithContentDescription("Resume recording").assertIsDisplayed().performClick()
            compose.waitUntil(10_000) { received.get() == 2 }
            compose.onNodeWithContentDescription("Stop recording").performClick()
            compose.waitUntil(10_000) { received.get() == 3 }
            screenshot("recorder-controls")
        } finally { context.unregisterReceiver(receiver) }
    }

}
