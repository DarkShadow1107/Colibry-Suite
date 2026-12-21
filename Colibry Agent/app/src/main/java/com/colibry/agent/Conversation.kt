package com.colibry.agent

enum class ReplyPause(val ms: Int, val label: String) {
    SHORT(2000, "2 s"), NATURAL(2500, "2.5 s"), LONG(3000, "3 s");

    companion object {
        fun stored(ms: Int) = entries.firstOrNull { it.ms == ms } ?: NATURAL
    }
}

// Each decision covers exactly 320 mono samples at 16 kHz. Count audio time,
// independent of scheduling delays while the model is working.
class TurnDetector(private val pause: ReplyPause) {
    companion object {
        const val FRAME_MS = 20
        const val FRAME_BYTES = 640
        const val IDLE_MS = 15000
    }
    private var elapsed = 0
    private var voiced = 0
    var started = false
        private set
    var quietMs = 0
        private set
    val complete get() = started && quietMs >= pause.ms
    val idle get() = !started && elapsed >= IDLE_MS

    fun accept(speech: Boolean) {
        elapsed += FRAME_MS
        if (speech) {
            voiced += FRAME_MS
            // Require a sustained onset; a shorter sound can resume a turn.
            val required = if (started) 60 else 140
            if (voiced >= required) {
                started = true
                quietMs = 0
            }
        } else {
            voiced = 0
            if (started) quietMs += FRAME_MS
        }
    }
}

data class Delivery(val pauseMs: Long)

val Personality.delivery: Delivery get() = when (this) {
    Personality.DEFAULT -> Delivery(160)
    Personality.PROFESSIONAL -> Delivery(205)
    Personality.CYNICAL -> Delivery(260)
    Personality.EFFICIENT -> Delivery(95)
    Personality.FRIENDLY -> Delivery(175)
}

fun Personality.sample(name: String) = when (this) {
    Personality.DEFAULT -> "Hi, I'm $name. What's on your mind?"
    Personality.PROFESSIONAL -> "I'm $name. Let's start with the most important decision."
    Personality.CYNICAL -> "I'm $name. Another meeting? What a delightful surprise."
    Personality.EFFICIENT -> "I'm $name. Give me the goal. I'll keep it brief."
    Personality.FRIENDLY -> "Hey, I'm $name! How's your day going?"
}

data class SpokenPhrase(val text: String, val delivery: Delivery)

// Give the speech model adjacent sentences together so it can predict the
// pause and change in emphasis without restarting the decoder between them.
fun neuralPhrases(sentences: List<SpokenPhrase>, style: Personality): List<SpokenPhrase> {
    val groups = mutableListOf<SpokenPhrase>()
    for (sentence in sentences) {
        val previous = groups.lastOrNull()
        if (previous != null && previous.text.length + sentence.text.length < 96) {
            groups[groups.lastIndex] = SpokenPhrase("${previous.text} ${sentence.text}",
                style.delivery.copy(pauseMs = sentence.delivery.pauseMs))
        } else groups.add(sentence)
    }
    return groups
}

private val sentenceEnd = Regex("""[.!?…]+["'”’)]*(?=\s|$)|\n+""")
private val abbreviation = Regex("""(?i)(?:\b(?:mr|mrs|ms|dr|prof|vs|e\.g|i\.e)|\b[A-Z])\.$""")
private val markdownLink = Regex("""\[([^\]\n]+)\]\(https?://[^)\s]+\)""")

fun spokenPhrases(text: String, style: Personality): List<SpokenPhrase> {
    val clean = markdownLink.replace(text, "$1").replace(Regex("""[`*_#]"""), "").trim()
    val base = style.delivery
    val phrases = mutableListOf<SpokenPhrase>()
    var start = 0
    while (start < clean.length) {
        val limit = minOf(start + 96, clean.length)
        val boundary = sentenceEnd.findAll(clean, start).takeWhile { it.range.last < limit }
            .firstOrNull { !abbreviation.containsMatchIn(clean.substring(start, it.range.last + 1)) }
        var end = boundary?.let { it.range.last + 1 } ?: limit
        if (boundary == null && limit < clean.length) {
            val split = clean.lastIndexOf(' ', limit - 1)
            if (split > start) end = split + 1
            else if (clean[end - 1].isHighSurrogate()) end--
        }
        val phrase = clean.substring(start, end).trim()
        start = end
        while (start < clean.length && clean[start].isWhitespace()) start++
        if (phrase.none { it.isLetterOrDigit() }) continue
        val last = phrase.trimEnd('"', '\'', '”', '’', ')').lastOrNull()
        val delivery = when {
            last == '?' -> Delivery(base.pauseMs + 55)
            last == '!' -> Delivery(base.pauseMs + 30)
            last == '…' || phrase.endsWith("...") -> Delivery(base.pauseMs + 160)
            boundary == null && start < clean.length -> base.copy(pauseMs = 0)
            else -> base
        }
        phrases += SpokenPhrase(phrase, delivery)
    }
    return phrases
}
