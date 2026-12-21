package com.colibry.agent

// Starting a second plan directly from the results screen must carry the
// completed draft just as returning to the conversation does.
internal fun Session.turnsWithDraft(): List<Turn> {
    if (task.isBlank() || draft.isBlank() || turns.any { it.question == task && it.answer == draft }) return turns
    val refs = sources.map { if (it.matches(Regex("""Image \d+"""))) "Attachment: $it" else it }
    return turns + Turn(task, draft, refs)
}

// Keep recent turns verbatim. Re-select older excerpts for each question so a
// change of topic can recover details even after many context windows.
internal fun contextHistory(turns: List<Turn>, question: String, budget: Int): List<Turn> {
    if (budget < 160 || turns.isEmpty()) return emptyList()
    // Keep both the original request and the conclusion of an oversized last
    // exchange. An older keyword match should never displace this exchange.
    val last = turns.last()
    if (last.question.length + last.answer.length + 64 > budget) {
        val q = last.question.endsWithin((budget - 64) / 3)
        return listOf(Turn(q, last.answer.endsWithin(budget - q.length - 64)))
    }
    var left = budget
    var start = turns.size
    while (start > 0) {
        val turn = turns[start - 1]
        val cost = turn.question.length + turn.answer.length + 64
        if (cost > left) break
        left -= cost
        start--
    }
    if (start == 0) return turns
    val reserve = minOf(budget / 3, 6000)
    while (left < reserve && start < turns.lastIndex) {
        val turn = turns[start++]
        left += turn.question.length + turn.answer.length + 64
    }
    if (left < 300) return turns.drop(start)
    val terms = Regex("""[\p{L}\d]{3,}""").findAll(question.lowercase()).map { it.value }.distinct().take(12).toList()
    val ranked = (0 until start).map { index ->
        val t = turns[index]
        val score = terms.count { t.question.contains(it, true) || t.answer.contains(it, true) }
        index to score
    }.sortedWith(compareByDescending<Pair<Int, Int>> { it.second }.thenByDescending { it.first })
    val count = (reserve / 460).coerceAtLeast(1)
    val indices = (ranked.take(count).map { it.first } + (start - 1) + 0).distinct()
    val summary = indices.joinToString("\n") { i ->
        val t = turns[i]
        val match = terms.map { t.answer.indexOf(it, ignoreCase = true) }.filter { it >= 0 }.minOrNull()
        val offset = ((match ?: t.answer.length) - if (match == null) 240 else 80).coerceAtLeast(0)
        "Q: ${t.question.take(140)} … A: ${t.answer.substring(offset, minOf(offset + 240, t.answer.length))}"
    }
    return listOf(Turn("Earlier conversation excerpts (incomplete, for context only):", summary.take(left - 128))) +
        turns.subList(start, turns.size)
}

internal fun String.endsWithin(limit: Int): String {
    if (length <= limit) return this
    val gap = "\n[…]\n"
    val half = (limit - gap.length) / 2
    return take(half).dropLastWhile { it.isHighSurrogate() } + gap +
        takeLast(half).dropWhile { it.isLowSurrogate() }
}

internal fun conversationMessages(system: String, history: List<Turn>, request: String) = buildList {
    add(system)
    history.forEach { add(it.question); add(it.answer) }
    add(request)
}

// Only count full, verbatim exchanges. The first pair can be a summary.
internal fun InferenceStats.withHistory(original: List<Turn>, supplied: List<Turn>): InferenceStats {
    val included = (supplied.size - omitted).coerceAtLeast(0)
    val full = if (included == supplied.size && included > 0 &&
        supplied.first() != original[original.size - included]) included - 1 else included
    return copy(previous = full, omitted = original.size - full)
}
