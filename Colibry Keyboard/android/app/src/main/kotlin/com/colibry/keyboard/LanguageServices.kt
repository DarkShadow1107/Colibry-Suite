package com.colibry.keyboard

import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.nl.languageid.LanguageIdentification
import com.google.mlkit.nl.languageid.LanguageIdentifier
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions

/**
 * Optional, on-device language tools for explicit user actions.
 *
 * Identification is used to improve the active predictor locale. Translation
 * downloads a language model only when the user requests it over Wi-Fi.
 */
class LanguageServices {

    private val languageIdentifier: LanguageIdentifier =
        LanguageIdentification.getClient()
    private val translators = mutableMapOf<String, Translator>()
    private var closed = false

    fun identify(text: String, onResult: (String?) -> Unit) {
        if (text.isBlank() || closed) {
            onResult(null)
            return
        }
        languageIdentifier.identifyLanguage(text)
            .addOnSuccessListener { language ->
                onResult(language.takeUnless { it == "und" })
            }
            .addOnFailureListener { onResult(null) }
    }

    fun translate(
        text: String,
        sourceLanguageTag: String,
        targetLanguageTag: String,
        onResult: (String) -> Unit,
        onFailure: (Exception) -> Unit,
    ) {
        if (closed) {
            onFailure(IllegalStateException("Language services are closed"))
            return
        }
        val source = TranslateLanguage.fromLanguageTag(normalize(sourceLanguageTag))
        val target = TranslateLanguage.fromLanguageTag(normalize(targetLanguageTag))
        if (text.isBlank() || source == null || target == null || source == target) {
            onFailure(IllegalArgumentException("Unsupported or identical language pair"))
            return
        }

        val key = "$source->$target"
        val translator = translators.getOrPut(key) {
            val options = TranslatorOptions.Builder()
                .setSourceLanguage(source)
                .setTargetLanguage(target)
                .build()
            Translation.getClient(options)
        }
        val conditions = DownloadConditions.Builder()
            .requireWifi()
            .build()

        translator.downloadModelIfNeeded(conditions)
            .addOnSuccessListener {
                if (closed) return@addOnSuccessListener
                translator.translate(text)
                    .addOnSuccessListener { result ->
                        if (!closed) onResult(result)
                    }
                    .addOnFailureListener { error ->
                        if (!closed) onFailure(error)
                    }
            }
            .addOnFailureListener { error ->
                if (!closed) onFailure(error)
            }
    }

    fun close() {
        if (closed) return
        closed = true
        languageIdentifier.close()
        translators.values.forEach(Translator::close)
        translators.clear()
    }

    private fun normalize(tag: String): String =
        tag.replace('_', '-').substringBefore('-').lowercase()
}