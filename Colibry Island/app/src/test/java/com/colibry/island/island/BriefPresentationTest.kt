package com.colibry.island.island

import com.colibry.island.data.BriefClockStyle
import com.colibry.island.data.ExtraSettings
import kotlinx.serialization.json.Json
import org.junit.Assert.*
import org.junit.Test

class BriefPresentationTest {
    private val extras = ExtraSettings(briefEnabled = true, steps = true)

    @Test fun oldExtrasKeepTheirSourcesAndDoNotOptIntoBrief() {
        val old = Json { ignoreUnknownKeys = true }.decodeFromString<ExtraSettings>("""{"steps":true,"analogClock":true,"weatherEnabled":true,"weatherCity":"Test city","latitude":50.0,"longitude":30.0,"apps":["example.app"]}""")
        assertFalse(old.briefEnabled)
        assertEquals(BriefClockStyle.DIGITAL, old.briefClockStyle)
        assertTrue(old.steps); assertTrue(old.analogClock)
        assertEquals(listOf("example.app"), old.apps)
    }

    @Test fun briefStyleSurvivesSavingWithoutEnablingSourcesOrControls() {
        val chosen = ExtraSettings(briefEnabled = true, briefClockStyle = BriefClockStyle.ANALOG)
        val encoded = Json.encodeToString(ExtraSettings.serializer(), chosen)
        val restored = Json.decodeFromString<ExtraSettings>(encoded)
        assertEquals(chosen, restored)
        assertFalse(restored.steps); assertFalse(restored.controls)
    }

    @Test fun lockRemovesValuesBeforeRendering() {
        val hidden = briefDetails(extras, locked = true, steps = 2_345)
        assertEquals(BriefDataStatus.HIDDEN, hidden.stepsStatus)
        assertNull(hidden.steps)
    }

    @Test fun disabledSourcesCannotExposeTheirPreviousReadings() {
        val disabled = briefDetails(extras.copy(steps = false), false, 2_345)
        assertEquals(BriefDataStatus.DISABLED, disabled.stepsStatus)
        assertNull(disabled.steps)
    }

    @Test fun zeroStepsAreAReadingButMissingOrNegativeStepsAreNot() {
        assertEquals(0L, briefDetails(extras, false, 0).steps)
        for (count in listOf(null, -1L)) {
            val result = briefDetails(extras, false, count)
            assertEquals(BriefDataStatus.UNAVAILABLE, result.stepsStatus)
            assertNull(result.steps)
        }
    }
}
