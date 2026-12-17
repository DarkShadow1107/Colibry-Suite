package com.colibry.island.core

import android.content.Context
import android.content.res.Resources
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.distinctUntilChanged
import androidx.compose.ui.platform.LocalConfiguration
import com.colibry.island.data.AppLanguage
import com.colibry.island.data.SettingsRepo
import kotlinx.serialization.builtins.MapSerializer
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.Json
import java.util.Locale

/** English is the fallback for unsupported device languages and missing keys. */
object Lang {
    val codes = listOf("en", "fr", "es")

    private var assets: android.content.res.AssetManager? = null
    private var resources: Resources? = null
    private val tables = HashMap<String, Map<String, String>>()

    /** Таблицы переводов читаются из assets — зовёт приложение при запуске. */
    fun init(context: Context) {
        assets = context.applicationContext.assets
        resources = context.resources
    }

    /** Код текущего языка из [codes]. */
    val code: String
        get() = when (val l = SettingsRepo.current.language) {
            AppLanguage.SYSTEM -> systemCode()
            else -> l.code
        }

    val locale: Locale
        get() = when (code) {
            "fr" -> Locale.FRENCH
            "es" -> Locale.forLanguageTag("es")
            else -> Locale.ENGLISH
        }

    private fun systemCode(): String {
        val lang = runCatching { (resources ?: Resources.getSystem()).configuration.locales[0].language }.getOrNull() ?: Locale.getDefault().language
        return if (lang in codes) lang else "en"
    }

    /** Таблица перевода языка [c]: английская строка → перевод. Пустая, если файла нет. */
    fun table(c: String): Map<String, String> = synchronized(tables) {
        tables.getOrPut(c) {
            runCatching {
                val raw = assets?.open("i18n/$c.json")?.bufferedReader()?.use { it.readText() } ?: return@runCatching emptyMap()
                Json.decodeFromString(MapSerializer(String.serializer(), String.serializer()), raw)
            }.getOrDefault(emptyMap())
        }
    }

    fun pick(en: String): String = when (val c = code) {
        "en" -> en
        else -> table(c)[en] ?: en
    }
}

fun tr(en: String): String = Lang.pick(en)

/** Translate before formatting so each language can reorder the placeholders. */
fun trf(en: String, vararg args: Any?): String {
    var s = Lang.pick(en)
    args.forEachIndexed { i, a -> s = s.replace("{$i}", a.toString()) }
    return s
}

/**
 * Сменили язык (в настройках или в системе) — всё внутри рисуется заново уже на новом языке.
 * Состояние снаружи (открытая вкладка и экран) остаётся.
 */
@Composable
fun LangScope(content: @Composable () -> Unit) {
    val language by remember { SettingsRepo.state.map { it.language }.distinctUntilChanged() }.collectAsState(initial = SettingsRepo.current.language)
    // Язык системы меняется вместе с конфигурацией — чтение подписывает на неё
    LocalConfiguration.current
    key(language, Lang.code) { content() }
}
