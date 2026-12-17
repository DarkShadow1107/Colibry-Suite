package com.colibry.island.ui

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.rules.ExternalResource
import org.junit.rules.RuleChain
import androidx.compose.ui.graphics.asAndroidBitmap
import android.graphics.Bitmap
import java.io.File
import com.colibry.island.core.IslandBus
import com.colibry.island.data.*
import org.junit.*
import org.junit.Assert.*
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class SettingsExperienceTest {
    private val compose = createAndroidComposeRule<MainActivity>()
    private val seed = object : ExternalResource() {
        override fun before() {
            val instrumentation = InstrumentationRegistry.getInstrumentation()
            instrumentation.runOnMainSync {
                SettingsRepo.init(instrumentation.targetContext)
                SettingsRepo.update { IslandSettings(language = AppLanguage.EN, reduceEffects = true) }
                SettingsRepo.finishSetup()
            }
        }
    }
    @get:Rule val rules: RuleChain = RuleChain.outerRule(seed).around(compose)
    private fun screenshot(name: String) {
        val dir = File(InstrumentationRegistry.getInstrumentation().targetContext.getExternalFilesDir(null), "settings-previews").apply { mkdirs() }
        val image = compose.onRoot().captureToImage().asAndroidBitmap()
        File(dir, "$name.png").outputStream().use { image.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    @Before fun reset() {
        // Activity launch can finish before its first Compose frame on software emulators.
        compose.waitUntil(timeoutMillis = 60_000) {
            compose.onAllNodes(isRoot()).fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty()
        }
        compose.runOnUiThread {
            SettingsRepo.update { IslandSettings(language = AppLanguage.EN, reduceEffects = true) }
            IslandBus.noticeHold.value = false
        }
        compose.waitForIdle()
    }
    @After fun cleanup() { compose.runOnUiThread { IslandBus.noticeHold.value = false } }

    private fun openColors() {
        compose.onAllNodesWithText("Appearance").onLast().performClick()
        compose.onNodeWithText("Color and border").performScrollTo().performClick()
    }

    private fun openFeature(label: String) {
        compose.onNodeWithText("Features").performClick()
        compose.onNodeWithText(label).performScrollTo().performClick()
    }

    private fun toggleSetting(label: String, setting: (IslandSettings) -> Boolean) {
        val before = compose.runOnIdle { setting(SettingsRepo.current) }
        val row = compose.onNode(hasText(label) and hasClickAction()).performScrollTo()
        if (before) row.assertIsOn() else row.assertIsOff()
        row.performClick()
        compose.runOnIdle { assertEquals(label, !before, setting(SettingsRepo.current)) }
    }

    private fun increaseSlider(slider: SemanticsNodeInteraction) {
        val info = slider.fetchSemanticsNode().config[SemanticsProperties.ProgressBarRangeInfo]
        val increment = (info.range.endInclusive - info.range.start) / (info.steps + 1)
        slider.performSemanticsAction(SemanticsActions.SetProgress) { assertTrue(it(info.current + increment)) }
    }

    @Test fun borderChoicesAreExclusiveAndPreviewStaysVisible() {
        openColors()
        compose.onNodeWithText("Custom border").performScrollTo().performClick()
        compose.onNodeWithText("Per edge").performScrollTo().performClick()
        compose.runOnIdle { assertEquals(BorderWidths.EDGES, SettingsRepo.current.borderWidths(false)) }
        screenshot("capsule-border-edges")
        compose.onNodeWithTag("appearance-preview").assertIsDisplayed()
        compose.onNodeWithText("Uniform width").performScrollTo().performClick()
        compose.runOnIdle { assertEquals(BorderWidths.UNIFORM, SettingsRepo.current.borderWidths(false)) }
        compose.onNodeWithText("No border").performScrollTo().performClick()
        compose.runOnIdle { assertFalse(SettingsRepo.current.resolveOutline(false).visible) }
    }

    @Test fun previewDoesNotReleaseOrHoldRealNotifications() {
        openColors()
        compose.runOnIdle { IslandBus.noticeHold.value = true }
        compose.onNodeWithText("Card").performClick()
        compose.onNodeWithText("Message").performClick()
        compose.onNodeWithTag("appearance-preview").assertIsDisplayed()
        compose.onNodeWithContentDescription("Back").assertIsDisplayed()
        compose.onNodeWithText("Color and border").assertIsDisplayed()
        compose.runOnIdle { assertTrue(IslandBus.noticeHold.value) }
        compose.onNodeWithTag("appearance-preview").assertHasNoClickAction()
        compose.onAllNodes(hasAnyAncestor(hasTestTag("appearance-preview")) and hasClickAction()).assertCountEquals(0)
        screenshot("expanded-message")
        compose.onNodeWithText("Shadow").performScrollTo()
        compose.onNodeWithTag("appearance-preview").assertIsDisplayed()
        compose.runOnIdle { assertTrue(IslandBus.noticeHold.value) }
    }

    @Test fun systemEventsHaveOneHomeAndHardwareReadings() {
        compose.onNodeWithText("Features").performClick()
        compose.onNodeWithText("Behavior").performScrollTo().performClick()
        compose.onNodeWithText("VPN").assertDoesNotExist()
        compose.onNodeWithContentDescription("Back").performClick()
        compose.onNodeWithText("Events").performScrollTo().performClick()
        compose.onNode(hasText("VPN") and hasClickAction()).performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("Connections").assertExists()
        screenshot("events-connections")
        compose.onNodeWithText("USB and wireless debugging").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("Developer options").assertExists()
        screenshot("events-debugging")
    }

    @Test fun eventPreviewAndTimingKeepRealEventsSeparate() {
        compose.runOnIdle { SettingsRepo.update { copy(messageSeconds = 7) } }
        openFeature("Events")
        compose.onNodeWithContentDescription("VPN, On").assertIsDisplayed()
        screenshot("events")
        val duration = compose.onNodeWithContentDescription("Time on screen").performScrollTo()
        duration.assert(SemanticsMatcher.expectValue(SemanticsProperties.StateDescription, "2.5 s"))
        increaseSlider(duration)
        compose.runOnIdle { assertEquals(3_000, SettingsRepo.current.noticeDurationMs) }
        duration.performSemanticsAction(SemanticsActions.SetProgress) { it(1.5f) }
        compose.runOnIdle { assertEquals(1_500, SettingsRepo.current.noticeDurationMs) }
        duration.performSemanticsAction(SemanticsActions.SetProgress) { it(10f) }
        val delay = compose.onNodeWithContentDescription("Delay before showing").performScrollTo()
        delay.performSemanticsAction(SemanticsActions.SetProgress) { it(2.3f) }
        increaseSlider(delay)
        compose.runOnIdle { assertEquals(2_400, SettingsRepo.current.noticeDelayMs) }
        delay.performSemanticsAction(SemanticsActions.SetProgress) { it(3f) }
        compose.runOnIdle {
            assertEquals(10_000, SettingsRepo.current.noticeDurationMs)
            assertEquals(3_000, SettingsRepo.current.noticeDelayMs)
            assertEquals(7, SettingsRepo.current.messageSeconds)
        }
        val realNotice = compose.runOnIdle { IslandBus.notice.value }
        val replay = compose.onNodeWithText("Replay")
        if (!replay.isDisplayed()) replay.performScrollTo()
        val replayId = replay.fetchSemanticsNode().id
        replay.performClick()
        assertEquals(replayId, replay.fetchSemanticsNode().id)
        compose.onNodeWithContentDescription("VPN, On").assertIsDisplayed()
        compose.onNodeWithText("75%").performScrollTo().performClick()
        compose.onNodeWithContentDescription("Headphones, Connected").assertIsDisplayed()
        compose.runOnIdle { assertEquals(realNotice, IslandBus.notice.value) }
        delay.performScrollTo().performSemanticsAction(SemanticsActions.SetProgress) { it(0f) }
        compose.runOnIdle { assertEquals(0, SettingsRepo.current.noticeDelayMs) }
    }

    @Test fun eventRowsEditExistingSettingsOnce() {
        openFeature("Events")
        toggleSetting("Charging", IslandSettings::evCharging)
        toggleSetting("Low battery", IslandSettings::evLowBattery)
        toggleSetting("Wi-Fi", IslandSettings::evWifi)
        toggleSetting("Bluetooth headphones", IslandSettings::evHeadset)
        toggleSetting("USB devices", IslandSettings::evUsb)
        toggleSetting("VPN", IslandSettings::evVpn)
        toggleSetting("Hotspot", IslandSettings::evHotspot)
        toggleSetting("Airplane mode", IslandSettings::evAirplane)
        toggleSetting("Do Not Disturb", IslandSettings::evDnd)
        toggleSetting("Ring mode", IslandSettings::evRinger)
        toggleSetting("Brightness mode", IslandSettings::evBrightness)
        toggleSetting("USB and wireless debugging", IslandSettings::evDebugging)
        toggleSetting("Hold near reader", IslandSettings::evPayReady)
        toggleSetting("Hint when opening a bank", IslandSettings::payHintOnOpen)
        toggleSetting("Paid", IslandSettings::evPaySuccess)
        toggleSetting("Alarm set", IslandSettings::evAlarmSet)
        toggleSetting("Lock on the lock screen", IslandSettings::evLock)
        toggleSetting("Device unlock", IslandSettings::evUnlock)
        compose.runOnIdle {
            assertTrue(NewFeature.WIFI_EVENT.name in SettingsRepo.featureDiscovery.seen.value)
            assertTrue(NewFeature.HEADSET_EVENT.name in SettingsRepo.featureDiscovery.seen.value)
        }
        val wifi = compose.runOnIdle { SettingsRepo.current.evWifi }
        val back = compose.onNodeWithContentDescription("Back")
        if (!back.isDisplayed()) back.performScrollTo()
        back.performClick()
        compose.onNodeWithText("Events").performScrollTo().performClick()
        val row = compose.onNode(hasText("Wi-Fi") and hasClickAction()).performScrollTo()
        if (wifi) row.assertIsOn() else row.assertIsOff()
    }

    @Test fun cardGroupsKeepTheirControlsAndMediaSelection() {
        val selected = setOf("com.android.settings")
        compose.runOnIdle {
            SettingsRepo.update { copy(cardMedia = true, mediaOnlySelectedApps = false, mediaAllowedApps = selected,
                cardCharging = true, cardProgress = true, cardLive = true) }
        }
        openFeature("Dynamic cards")
        screenshot("cards")
        toggleSetting("Only selected media apps", IslandSettings::mediaOnlySelectedApps)
        compose.onNodeWithText("Media apps").performScrollTo().performClick()
        compose.onNodeWithText("Done (1)").performClick()
        toggleSetting("Player controls", IslandSettings::cardMedia)
        compose.onNodeWithText("Media apps").assertDoesNotExist()
        toggleSetting("Player controls", IslandSettings::cardMedia)
        compose.onNodeWithText("Selected: 1").assertExists()
        compose.runOnIdle { assertEquals(selected, SettingsRepo.current.mediaAllowedApps) }
        toggleSetting("Calls", IslandSettings::cardCall)
        toggleSetting("Timer and stopwatch", IslandSettings::cardTimer)
        toggleSetting("Clock buttons", IslandSettings::clockAutoTap)
        toggleSetting("Timer from assistant", IslandSettings::timerFromAssistant)
        toggleSetting("Alarm", IslandSettings::cardAlarm)
        toggleSetting("Flashlight controls", IslandSettings::cardTorch)
        toggleSetting("Voice and screen recording", IslandSettings::cardRecording)
        toggleSetting("Only when plugged in", IslandSettings::chargingBrief)
        toggleSetting("Charging indicator", IslandSettings::cardCharging)
        toggleSetting("Battery percentage only", IslandSettings::batteryPercentOnly)
        toggleSetting("Total network speed", IslandSettings::showNetworkRate)
        toggleSetting("Progress indicator", IslandSettings::cardProgress)
        toggleSetting("Network speed in idle capsule", IslandSettings::idleNetworkRate)
        toggleSetting("Show new activity banner", IslandSettings::liveBanner)
        toggleSetting("Navigation, taxi and delivery", IslandSettings::cardLive)
        toggleSetting("Easter eggs", IslandSettings::easterEggs)
        compose.onNodeWithContentDescription("Instructions").performScrollTo().performClick()
        compose.onNodeWithText("Instructions").assertIsDisplayed()
    }

    @Test fun playerAppearanceHasOneHomeAndUpdatesExistingSettings() {
        compose.onNodeWithText("Features").performClick()
        compose.onNodeWithText("Dynamic cards").performScrollTo().performClick()
        compose.onNodeWithText("Player controls").assertIsDisplayed()
        compose.onNodeWithText("Player style").assertDoesNotExist()
        compose.onNodeWithText("Artwork").assertDoesNotExist()
        screenshot("dynamic-cards")
        compose.onNodeWithContentDescription("Back").performClick()

        compose.onAllNodesWithText("Appearance").onLast().performClick()
        compose.onNodeWithText("Player").performScrollTo().performClick()
        compose.onNodeWithText("Player style").performScrollTo().performClick()
        compose.onNodeWithText("Waves").performClick()
        compose.onNodeWithText("Artwork").performScrollTo().performClick()
        compose.onNodeWithText("Vinyl record").performClick()
        compose.runOnIdle {
            assertEquals(PlayerStyle.WAVES, SettingsRepo.current.playerStyle)
            assertTrue(SettingsRepo.current.vinylArt)
            assertEquals(VinylStyle.RECORD, SettingsRepo.current.vinylStyle)
        }
        screenshot("player-appearance")
        compose.onNodeWithText("Capsule").performClick()
        compose.onNodeWithText("Song in the capsule").performScrollTo().performClick()
        compose.onNodeWithText("Title and artist").performClick()
        compose.runOnIdle { assertEquals(CompactTrackInfo.TITLE_ARTIST, SettingsRepo.current.compactTrackInfo) }
    }

    @Test fun searchOpensTheCapsulePlayerSettings() {
        compose.onAllNodesWithText("Appearance").onLast().performClick()
        compose.onNodeWithContentDescription("Search settings").performClick()
        compose.onNode(hasSetTextAction()).performTextInput("Song in the capsule")
        compose.onNode(hasText("Song in the capsule") and hasClickAction() and !hasSetTextAction()).performScrollTo().performClick()
        compose.onNodeWithText("Player style").assertDoesNotExist()
        compose.onNodeWithText("Song in the capsule").assertIsDisplayed()
    }

    @Test fun cardPlacementIsInExpansionAndGlowDetailsStartCollapsed() {
        compose.runOnIdle { SettingsRepo.update { copy(fxGlow = true, expandBelowStatusBar = false) } }
        compose.onAllNodesWithText("Appearance").onLast().performClick()
        compose.onNodeWithText("Effects", substring = false).performScrollTo().performClick()
        compose.onNodeWithText("Cards below the status bar").assertDoesNotExist()
        compose.onNodeWithText("Softness").assertDoesNotExist()
        compose.onNodeWithText("Advanced settings").performScrollTo().performClick()
        compose.onNodeWithText("Softness").performScrollTo().assertIsDisplayed()
        screenshot("glow-controls")
        compose.onNodeWithContentDescription("Back").performClick()

        compose.onNodeWithText("Island expansion").performScrollTo().performClick()
        compose.onNodeWithText("Cards below the status bar").performScrollTo().performClick()
        compose.runOnIdle { assertTrue(SettingsRepo.current.expandBelowStatusBar) }
    }
}
