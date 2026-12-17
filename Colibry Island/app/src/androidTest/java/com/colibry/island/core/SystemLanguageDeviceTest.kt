package com.colibry.island.core

import android.content.res.Configuration
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.colibry.island.data.AppLanguage
import com.colibry.island.data.SettingsRepo
import java.util.Locale
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class SystemLanguageDeviceTest {
    @Test fun systemChoiceHonorsAndroidAppLocaleAndTranslatesNewSettings() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        SettingsRepo.init(context)
        val saved = SettingsRepo.current.language
        try {
            val config = Configuration(context.resources.configuration).apply { setLocale(Locale.FRENCH) }
            Lang.init(context.createConfigurationContext(config))
            SettingsRepo.update { copy(language = AppLanguage.SYSTEM) }
            assertEquals("fr", Lang.code)
            assertEquals("Couleur et bordure", tr("Color and border"))
            assertEquals("Rechercher dans les réglages", tr("Search settings"))
            config.setLocale(Locale.GERMAN)
            Lang.init(context.createConfigurationContext(config))
            assertEquals("en", Lang.code)
        } finally {
            Lang.init(context)
            SettingsRepo.update { copy(language = saved) }
        }
    }
}
