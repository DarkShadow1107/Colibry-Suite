package com.colibry.keyboard

import android.content.SharedPreferences
import androidx.core.content.edit

/**
 * Small, deterministic, fully local language model for the IME.
 *
 * It combines a compact built-in lexicon with a personal word-frequency
 * model and persisted word bigrams/trigrams. It deliberately ranks words,
 * never whole expressions, so a space is the only point at which the IME
 * commits an automatic correction.
 */
class PredictionEngine(private val prefs: SharedPreferences) {

    data class WordObservation(
        val word: String,
        val previousWord: String? = null,
        val previousPreviousWord: String? = null,
    )

    private val englishWords = listOf(
        "the" to 1000, "and" to 970, "you" to 940, "for" to 910, "that" to 880,
        "with" to 850, "this" to 830, "have" to 810, "from" to 790, "your" to 770,
        "are" to 750, "was" to 730, "not" to 710, "but" to 690, "what" to 670,
        "all" to 650, "were" to 630, "when" to 610, "can" to 590, "there" to 570,
        "been" to 550, "has" to 530, "had" to 510, "will" to 490, "would" to 470,
        "which" to 450, "their" to 430, "time" to 410, "about" to 395, "just" to 380,
        "like" to 365, "more" to 350, "very" to 335, "come" to 320, "made" to 305,
        "after" to 290, "also" to 275, "did" to 260, "many" to 245, "before" to 230,
        "should" to 215, "where" to 200, "then" to 190, "first" to 180, "going" to 170,
        "still" to 160, "never" to 150, "might" to 140, "hello" to 135, "world" to 130,
        "please" to 125, "thank" to 120, "thanks" to 118, "sorry" to 115, "help" to 112,
        "here" to 110, "they" to 108, "know" to 106, "want" to 104, "look" to 102,
        "think" to 100, "need" to 98, "make" to 96, "take" to 94, "good" to 92,
        "great" to 90, "sure" to 88, "only" to 86, "even" to 84, "most" to 82,
        "well" to 80, "really" to 78, "thing" to 76, "people" to 74, "today" to 72,
        "tomorrow" to 70, "morning" to 68, "evening" to 66, "night" to 64, "yes" to 62,
        "okay" to 60, "now" to 58, "later" to 56, "soon" to 54, "again" to 52,
        "always" to 50, "together" to 48, "important" to 46, "different" to 44,
        "everything" to 42, "everyone" to 40, "family" to 38, "friend" to 36,
        "home" to 34, "work" to 32, "school" to 30, "phone" to 28, "email" to 26,
        "keyboard" to 24, "colibry" to 22, "build" to 20, "create" to 19, "learn" to 18,
        "try" to 17, "start" to 16, "finish" to 15, "open" to 14, "close" to 13,
        "save" to 12, "copy" to 11, "paste" to 10, "send" to 9, "receive" to 8,
        "because" to 120, "weird" to 70, "could" to 190, "how" to 185, "is" to 900,
        "do" to 800, "i" to 780, "a" to 760, "to" to 940, "in" to 920, "on" to 870,
        "of" to 860, "be" to 840, "it" to 820, "my" to 700, "me" to 680, "we" to 660,
        "if" to 640,
    )

    private val romanianWords = listOf(
        "și" to 1000, "de" to 970, "în" to 940, "la" to 910, "cu" to 880,
        "pentru" to 850, "este" to 830, "un" to 810, "o" to 790, "nu" to 770,
        "ce" to 750, "care" to 730, "mai" to 710, "din" to 690, "pe" to 670,
        "sunt" to 650, "am" to 630, "ai" to 610, "are" to 590, "avem" to 570,
        "voi" to 550, "foarte" to 530, "bine" to 510, "mulțumesc" to 490,
        "te" to 470, "mă" to 450, "îți" to 430, "aici" to 410, "acum" to 395,
        "astăzi" to 380, "mâine" to 365, "salut" to 350, "da" to 335,
        "poate" to 320, "vreau" to 305, "pot" to 290, "trebuie" to 275,
        "fac" to 260, "faci" to 245, "face" to 230, "acasă" to 215,
        "muncă" to 200, "școală" to 190, "prietene" to 180, "familie" to 170,
        "telefon" to 160, "mesaj" to 150, "tastatură" to 140, "colibry" to 130,
        "cum" to 240, "ești" to 230, "unde" to 220, "când" to 210, "să" to 700,
        "fie" to 180, "vei" to 170, "poți" to 165, "mult" to 160, "că" to 155,
    )

    private val englishFrequencies = englishWords.toMap()
    private val romanianFrequencies = romanianWords.toMap()
    private var cachedCorrectionLocale = ""
    private var cachedCorrectionObservationCount = -1
    private var cachedCorrectionPool: List<String> = emptyList()
    private var modelVersion = 0L
    private var cachedPredictionVersion = -1L
    private var cachedPredictionLocale = ""
    private var cachedPredictionText = ""
    private var cachedPredictionLimit = 0
    private var cachedPrediction: List<String> = emptyList()

    private val englishContext = mapOf(
        "thank" to listOf("you", "you"), "thanks" to listOf("for", "again", "you"),
        "how" to listOf("are", "do", "is"), "what" to listOf("is", "do", "you"),
        "where" to listOf("are", "is", "you"), "when" to listOf("is", "will", "can"),
        "can" to listOf("you", "we", "i"), "could" to listOf("you", "we", "i"),
        "would" to listOf("you", "be", "like"), "i" to listOf("am", "will", "can"),
        "we" to listOf("can", "are", "will"), "you" to listOf("are", "can", "have"),
        "please" to listOf("send", "let", "help"), "good" to listOf("morning", "job", "idea"),
        "very" to listOf("good", "much", "well"), "going" to listOf("to", "be", "home"),
        "want" to listOf("to", "you", "more"), "need" to listOf("to", "help", "a"),
    )

    private val romanianContext = mapOf(
        "mulțumesc" to listOf("pentru", "mult", "că"), "cum" to listOf("ești", "este", "faci"),
        "ce" to listOf("faci", "este", "mai"), "unde" to listOf("ești", "este", "mergi"),
        "când" to listOf("este", "vei", "poți"), "pot" to listOf("să", "te", "face"),
        "vreau" to listOf("să", "te", "un"), "trebuie" to listOf("să", "fie", "acum"),
        "foarte" to listOf("bine", "mult", "important"),
    )

    private val knownCorrections = mapOf(
        "teh" to "the", "adn" to "and", "recieve" to "receive", "wierd" to "weird",
        "thier" to "their", "becuase" to "because", "dont" to "don't", "cant" to "can't",
        "im" to "i'm", "ive" to "i've", "youre" to "you're", "wont" to "won't",
    )

    private var localeTag = "en-us"
    private val observations: MutableMap<String, Int> = loadObservations()
    private val bigrams: MutableMap<String, MutableMap<String, Int>> = loadNgrams(BIGRAMS_KEY)
    private val trigrams: MutableMap<String, MutableMap<String, Int>> = loadNgrams(TRIGRAMS_KEY)

    fun setLocale(locale: String) {
        val normalized = locale.replace('_', '-').lowercase()
        if (localeTag != normalized) {
            localeTag = normalized
            cachedCorrectionLocale = ""
            modelVersion++
        }
    }

    /** Returns exactly [limit] usable words whenever predictions are enabled. */
    fun predict(textBeforeCursor: String, limit: Int = 3): List<String> {
        if (limit <= 0 || textBeforeCursor.isEmpty()) return emptyList()
        if (cachedPredictionVersion == modelVersion &&
            cachedPredictionLocale == localeTag &&
            cachedPredictionText == textBeforeCursor &&
            cachedPredictionLimit == limit
        ) {
            return cachedPrediction
        }
        val rawPrefix = trailingWord(textBeforeCursor)
        val prefix = rawPrefix.lowercase()
        val tokens = tokenize(textBeforeCursor)
        val contextTokens = if (prefix.isEmpty()) tokens else tokens.dropLast(1)
        val previous = contextTokens.lastOrNull().orEmpty()
        val previousPair = contextTokens.takeLast(2).joinToString("|")
        val vocabulary = activeVocabulary()
        val staticContext = if (localeTag.startsWith("ro")) romanianContext else englishContext
        val scores = linkedMapOf<String, Double>()

        vocabulary.forEach { (word, frequency) ->
            if (prefix.isEmpty() || word.startsWith(prefix)) {
                scores[word] = frequency.toDouble() + if (prefix.isEmpty()) 280.0 else 420.0
            }
        }
        observations.forEach { (word, count) ->
            if (prefix.isEmpty() || word.startsWith(prefix)) {
                scores[word] = (scores[word] ?: 0.0) + count * 34.0
            }
        }
        if (prefix.isEmpty()) {
            staticContext[previous].orEmpty().forEachIndexed { index, word ->
                scores[word] = (scores[word] ?: 0.0) + 860.0 - index * 70.0
            }
            trigrams[previousPair].orEmpty().forEach { (word, count) ->
                scores[word] = (scores[word] ?: 0.0) + count * 240.0
            }
            bigrams[previous].orEmpty().forEach { (word, count) ->
                scores[word] = (scores[word] ?: 0.0) + count * 160.0
            }
        }

        // Keep only the visible candidates, rather than sorting and recasing
        // the entire vocabulary whenever a word ends.
        val ranked = ArrayList<Map.Entry<String, Double>>(minOf(limit, scores.size))
        for (entry in scores.entries) {
            if (entry.key == prefix || entry.key.isBlank()) continue
            var i = 0
            while (i < ranked.size && (ranked[i].value > entry.value ||
                    ranked[i].value == entry.value && ranked[i].key < entry.key)) i++
            if (i >= limit) continue
            if (ranked.size == limit) ranked.removeAt(limit - 1)
            ranked.add(i, entry)
        }
        val result = ranked.map { preserveCase(it.key, rawPrefix) }
        cachedPredictionVersion = modelVersion
        cachedPredictionLocale = localeTag
        cachedPredictionText = textBeforeCursor
        cachedPredictionLimit = limit
        cachedPrediction = result
        return result
    }

    /** Returns a likely replacement without changing the editor. */
    fun correctionFor(
        word: String,
        previousWord: String? = null,
        previousPreviousWord: String? = null,
    ): String? {
        val clean = normalize(word) ?: return null
        if (clean.length !in 3..32 || isAcceptedWord(clean)) return null
        if (localeTag.startsWith("en")) knownCorrections[clean]?.let { return preserveCase(it, word) }

        val pool = correctionPool()
        val maxDistance = if (clean.length >= 6) 2 else 1
        var best: String? = null
        var bestDistance = maxDistance + 1
        var bestScore = Double.NEGATIVE_INFINITY
        pool.forEach { candidate ->
            if (candidate == clean || kotlin.math.abs(candidate.length - clean.length) > maxDistance) {
                return@forEach
            }
            val distance = editDistance(clean, candidate, maxDistance)
            if (distance > maxDistance) return@forEach
            val contextScore = contextEvidence(candidate, previousWord, previousPreviousWord)
            val score = (observations[candidate] ?: 0) * 34.0 +
                baseFrequency(candidate).toDouble() +
                contextScore * 220.0
            if (distance < bestDistance || (distance == bestDistance && score > bestScore)) {
                best = candidate
                bestDistance = distance
                bestScore = score
            }
        }
        return best?.let { preserveCase(it, word) }
    }

    /** Allows automatic replacement only when confidence beats the user's history. */
    fun shouldAutoCorrect(
        word: String,
        previousWord: String? = null,
        previousPreviousWord: String? = null,
    ): Boolean {
        val correction = correctionFor(word, previousWord, previousPreviousWord)
        return shouldAutoCorrectFor(word, correction, previousWord, previousPreviousWord)
    }

    /**
     * Scores an already-computed correction without running edit-distance search
     * a second time. The IME uses this after it has built the visible candidates.
     */
    fun shouldAutoCorrectFor(
        word: String,
        correction: String?,
        previousWord: String? = null,
        previousPreviousWord: String? = null,
    ): Boolean {
        val clean = normalize(word) ?: return false
        val candidate = normalize(correction.orEmpty()) ?: return false
        val rejectedCount = observations[clean] ?: 0
        val contextScore = contextEvidence(candidate, previousWord, previousPreviousWord)
        if (rejectedCount > 0 && contextScore < 2) return false

        val baseFrequency = baseFrequency(candidate)
        val isKnownTypo = localeTag.startsWith("en") && knownCorrections[clean] == candidate
        val distance = editDistance(clean, candidate, 2)
        return isKnownTypo ||
            contextScore >= 2 ||
            (clean.length >= 4 && distance <= 1 && baseFrequency >= 500 && contextScore > 0)
    }

    private fun contextEvidence(
        candidate: String,
        previousWord: String?,
        previousPreviousWord: String?,
    ): Int {
        val previous = normalize(previousWord.orEmpty()) ?: return 0
        var score = bigrams[previous]?.get(candidate) ?: 0
        val previousPrevious = normalize(previousPreviousWord.orEmpty())
        if (previousPrevious != null) {
            score += trigrams[previousPrevious + "|" + previous]?.get(candidate)?.times(2) ?: 0
        }
        val staticContext = if (localeTag.startsWith("ro")) romanianContext else englishContext
        if (staticContext[previous].orEmpty().contains(candidate)) score += 1
        return score
    }

    /** Learns an accepted word and the two-word context that preceded it. */
    fun observeCommittedWord(
        word: String,
        previousWord: String? = null,
        previousPreviousWord: String? = null,
    ) = observeCommittedWords(listOf(WordObservation(word, previousWord, previousPreviousWord)))

    /** Applies a deferred learning batch and persists its ngrams only once. */
    fun observeCommittedWords(words: List<WordObservation>) {
        var changed = false
        words.forEach { observation ->
            val clean = normalize(observation.word) ?: return@forEach
            observations[clean] = (observations[clean] ?: 0) + 1
            val previous = normalize(observation.previousWord.orEmpty())
            val previousPrevious = normalize(observation.previousPreviousWord.orEmpty())
            if (previous != null && previous != clean) incrementNgram(bigrams, previous, clean)
            if (previousPrevious != null && previous != null) {
                incrementNgram(trigrams, "$previousPrevious|$previous", clean)
            }
            changed = true
        }
        if (!changed) return
        cachedCorrectionObservationCount = -1
        modelVersion++
        persistNgrams()
        trimAndSave()
    }

    fun recordCorrectionRejection(
        word: String,
        previousWord: String? = null,
        previousPreviousWord: String? = null,
    ) = observeCommittedWord(word, previousWord, previousPreviousWord)

    fun learnCommittedWord(
        word: String,
        previousWord: String? = null,
        previousPreviousWord: String? = null,
    ) = observeCommittedWord(word, previousWord, previousPreviousWord)

    fun isAcceptedWord(word: String): Boolean {
        val clean = normalize(word) ?: return false
        return baseFrequency(clean) > 0 || (observations[clean] ?: 0) >= ACCEPTED_AFTER
    }

    private fun correctionPool(): List<String> {
        val locale = localeTag
        if (cachedCorrectionLocale != locale ||
            cachedCorrectionObservationCount != observations.size
        ) {
            cachedCorrectionPool = (
                activeVocabulary().map { it.first } + observations.keys
            ).distinct()
            cachedCorrectionLocale = locale
            cachedCorrectionObservationCount = observations.size
        }
        return cachedCorrectionPool
    }

    private fun baseFrequency(word: String): Int =
        if (localeTag.startsWith("ro")) {
            romanianFrequencies[word] ?: 0
        } else {
            englishFrequencies[word] ?: 0
        }

    private fun activeVocabulary(): List<Pair<String, Int>> =
        if (localeTag.startsWith("ro")) romanianWords else englishWords

    private fun incrementNgram(
        target: MutableMap<String, MutableMap<String, Int>>,
        context: String,
        word: String,
    ) {
        val values = target.getOrPut(context) { mutableMapOf() }
        values[word] = (values[word] ?: 0) + 1
        if (values.size > MAX_WORDS_PER_CONTEXT) {
            values.entries.minByOrNull { it.value }?.key?.let(values::remove)
        }
        if (target.size > MAX_CONTEXTS) {
            target.entries.minByOrNull { entry -> entry.value.values.sum() }?.key?.let(target::remove)
        }
    }

    private fun persistNgrams() {
        fun encode(source: Map<String, Map<String, Int>>): Set<String> =
            source.flatMap { (context, values) ->
                values.map { (word, count) -> "$context>$word|$count" }
            }.toSet()
        prefs.edit {
            putStringSet(BIGRAMS_KEY, encode(bigrams))
            putStringSet(TRIGRAMS_KEY, encode(trigrams))
        }
    }

    private fun loadNgrams(key: String): MutableMap<String, MutableMap<String, Int>> {
        val result = mutableMapOf<String, MutableMap<String, Int>>()
        val stored = runCatching { prefs.getStringSet(key, emptySet()) }.getOrNull().orEmpty()
        stored.forEach { item ->
            // A trigram has a pipe inside its context: first|second>word|count.
            val split = item.indexOf('>')
            val end = item.lastIndexOf('|')
            if (split <= 0 || end <= split + 1) return@forEach
            val count = item.substring(end + 1).toIntOrNull() ?: return@forEach
            result.getOrPut(item.substring(0, split)) { mutableMapOf() }[item.substring(split + 1, end)] = count
        }
        return result
    }

    private fun trimAndSave() {
        if (observations.size > MAX_OBSERVATIONS) {
            observations.entries
                .sortedByDescending { it.value }
                .drop(MAX_OBSERVATIONS)
                .forEach { observations.remove(it.key) }
        }
        prefs.edit {
            putStringSet(
                OBSERVATIONS_KEY,
                observations.map { (word, count) -> "$word|$count" }.toSet(),
            )
        }
    }

    private fun loadObservations(): MutableMap<String, Int> {
        val current = runCatching { prefs.getStringSet(OBSERVATIONS_KEY, null) }.getOrNull()
        val legacy = runCatching {
            prefs.getStringSet("learned_words", emptySet())
        }.getOrNull().orEmpty()
        return (current ?: legacy).orEmpty().mapNotNull { item ->
            val parts = item.split('|', limit = 2)
            if (parts.size == 2) parts[0] to (parts[1].toIntOrNull() ?: 0) else null
        }.filter { it.first.isNotBlank() && it.second > 0 }.toMap().toMutableMap()
    }

    private fun editDistance(left: String, right: String, ceiling: Int): Int {
        var previous = IntArray(right.length + 1) { it }
        var beforePrevious = IntArray(right.length + 1)
        var current = IntArray(right.length + 1)
        for (row in 1..left.length) {
            current[0] = row
            var rowMinimum = current[0]
            for (column in 1..right.length) {
                val cost = if (left[row - 1] == right[column - 1]) 0 else 1
                var value = minOf(
                    current[column - 1] + 1,
                    previous[column] + 1,
                    previous[column - 1] + cost,
                )
                if (row > 1 && column > 1 && left[row - 1] == right[column - 2] &&
                    left[row - 2] == right[column - 1]
                ) {
                    value = minOf(value, beforePrevious[column - 2] + 1)
                }
                current[column] = value
                rowMinimum = minOf(rowMinimum, value)
            }
            if (rowMinimum > ceiling) return ceiling + 1
            val spare = beforePrevious
            beforePrevious = previous
            previous = current
            current = spare
        }
        return previous[right.length]
    }

    private fun trailingWord(text: String): String =
        WORD_PATTERN.find(text)?.groupValues?.get(1).orEmpty()

    private fun tokenize(text: String): List<String> =
        TOKEN_PATTERN.findAll(text).map { it.value.lowercase() }.toList()

    private fun normalize(word: String): String? {
        val clean = word.trim().lowercase()
        return clean.takeIf { it.isNotEmpty() && WORD_PATTERN.matches(it) }
    }

    private fun preserveCase(candidate: String, source: String): String =
        if (source.firstOrNull()?.isUpperCase() == true) {
            candidate.replaceFirstChar { it.uppercase() }
        } else {
            candidate
        }

    private companion object {
        val WORD_PATTERN = Regex("([\\p{L}\\p{M}']+)$")
        val TOKEN_PATTERN = Regex("[\\p{L}\\p{M}']+")
        const val ACCEPTED_AFTER = 3
        const val MAX_OBSERVATIONS = 300
        const val MAX_CONTEXTS = 240
        const val MAX_WORDS_PER_CONTEXT = 80
        const val OBSERVATIONS_KEY = "user_word_observations"
        const val BIGRAMS_KEY = "user_word_bigrams"
        const val TRIGRAMS_KEY = "user_word_trigrams"
    }
}
