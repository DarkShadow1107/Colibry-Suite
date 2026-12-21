package com.colibry.watch.shared

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class WatchConfigTest {
    @Test
    fun roundTripsEveryFaceAndTheme() {
        for (face in WatchFaceId.all) {
            for (theme in SuiteTheme.all) {
                val config = WatchConfig(face, theme, 42)
                assertEquals(config, WatchConfig.decode(config.encode()))
            }
        }
    }

    @Test
    fun unknownKeysFallBackToTheDefault() {
        val config = WatchConfig.decode("does-not-exist|also-missing|nope")
        assertEquals(WatchFaceId.TETRIS, config.face)
        assertEquals(SuiteTheme.MidnightAurora, config.theme)
        assertEquals(0L, config.revision)
    }

    @Test
    fun decodeToleratesMissingParts() {
        assertEquals(WatchFaceId.FLIP, WatchConfig.decode("flip").face)
        assertEquals(SuiteTheme.SolarFlare, WatchConfig.decode("flip|solar").theme)
    }
}

class WatchFaceCatalogTest {
    @Test
    fun allFaceAndThemePackagesAreDistinct() {
        assertEquals(26, WatchFaceId.all.size)
        assertEquals(26, WatchFaceId.all.map { it.title }.toSet().size)
        val keys = WatchFaceId.all.flatMap { face -> SuiteTheme.all.map { WatchConfig(face, it).assetKey } }
        assertEquals(130, keys.toSet().size)
    }

    @Test
    fun includesTheTwoReferenceFacesAndEnoughAnimatedOnes() {
        assertEquals(WatchFaceId.TETRIS, WatchFaceId.byKey("tetris"))
        assertEquals(WatchFaceId.FLIP, WatchFaceId.byKey("flip"))
        assertTrue(WatchFaceId.all.count { it.animated } >= 8)
        assertTrue(WatchFaceId.all.count { it.category == FaceCategory.GAME } >= 2)
    }

    @Test
    fun everyFaceHasCopyAndAFallback() {
        for (face in WatchFaceId.all) {
            assertTrue(face.title.isNotBlank())
            assertTrue(face.tagline.isNotBlank())
            assertEquals(face, WatchFaceId.byKey(face.key))
        }
        assertEquals(WatchFaceId.TETRIS, WatchFaceId.byKey("missing"))
    }

    @Test
    fun themesKeepDistinctIdentities() {
        assertEquals(5, SuiteTheme.all.size)
        assertEquals(5, SuiteTheme.all.map { it.id }.toSet().size)
        for (theme in SuiteTheme.all) {
            assertNotEquals(theme.background, theme.primary)
            assertEquals(theme, SuiteTheme.byId(theme.id))
        }
        assertEquals(SuiteTheme.MidnightAurora, SuiteTheme.byId(null))
    }
}
