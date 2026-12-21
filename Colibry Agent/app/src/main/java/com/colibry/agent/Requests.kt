package com.colibry.agent

// Use anchored commands for handoffs. Quoted actions in a document or an
// assistant reply can never trigger a plan on their own.
internal fun requestedStep(question: String): Step? {
    val request = question.trim().replaceFirst(Regex("""(?i)^(?:please |can you |could you |te rog )"""), "")
    val patterns = listOf(
        "search" to """(?:search|find in|look in) (?:my |the |this )?(?:project|saved chats|saved documents)(?: for)?""",
        "calendar" to """(?:(?:add|create|schedule) (?:an? )?(?:calendar )?event|add to (?:my )?calendar|calendar(?=:)|set (?:a )?reminder|remind me(?: to)?|amintește-mi(?: să)?)""",
        "message" to """(?:send (?:a )?(?:text|message|sms)|open (?:a )?message|sms(?=:)|trimite (?:un )?mesaj)""",
        "share" to """(?:share (?:this|the) (?:answer|reply|draft)|share via android)""",
        "csv" to """(?:create|make|export|generate|write) (?:a |an? )?csv(?: file)?(?: of| for| with)?"""
    )
    for ((tool, pattern) in patterns) {
        val match = Regex("""(?i)^$pattern(?:[:\s]+|$)""").find(request) ?: continue
        val argument = request.drop(match.range.last + 1).trim()
        return Step(tool, if (tool == "csv") question else argument)
    }
    return null
}

internal fun compareRequested(text: String) =
    Regex("""(?i)\b(compare|comparison|diff|differences?|changed|compar[ăa]|diferen[țt]e)\b""").containsMatchIn(text)

internal fun needsInvoicePlan(text: String) = compareRequested(text) &&
    text.contains("invoice", true) &&
    Regex("""(?i)\b(calculate|total|draft|remind|reminder|calendar)\b""").containsMatchIn(text)

// Keep private or creative requests out of the web classifier. Explicit
// requests to search still go through the public-query and approval checks.
internal fun localWritingRequest(text: String) = !asksForResearch(text) &&
    Regex("""(?i)^(?:please )?(?:write|rewrite|rephrase|translate|summari[sz]e|proofread|format|convert|draft|compose|continue|scrie|tradu|rezumă)\b""")
        .containsMatchIn(text.trim())

internal const val LOOKUP_GRAMMAR = """root ::= "LOCAL" | "SEARCH: " [^\x00-\x1F]+"""

// Only constrain explicit machine-readable requests. A question about JSON
// or a request for an explanation alongside an example remains free text.
internal fun replyGrammar(question: String): String? {
    val match = Regex("""(?i)\b(?:only (?:valid |raw )?json|(?:valid |raw )?json only|strictly (?:in )?json|doar json)\b""")
    if (!match.containsMatchIn(question)) return null
    val root = when {
        question.contains("JSON array", true) -> "array"
        question.contains("JSON object", true) -> "object"
        else -> "object | array"
    }
    return """
        root ::= $root
        value ::= (object | array | string | number | "true" | "false" | "null") ws
        object ::= "{" ws (string ws ":" ws value ("," ws string ws ":" ws value)*)? "}"
        array ::= "[" ws (value ("," ws value)*)? "]"
        string ::= "\"" ([^"\\\x00-\x1F] | "\\" (["\\/bfnrt] | "u" [0-9a-fA-F]{4}))* "\""
        number ::= "-"? ("0" | [1-9] [0-9]*) ("." [0-9]+)? ([eE] [-+]? [0-9]+)?
        ws ::= [ \t\n\r]{0,8}
    """.trimIndent()
}

internal fun toolSummary(refs: List<String>): String = buildList {
    if (refs.any { it.startsWith("Calculator:") }) add("Calculator")
    if (refs.any { it.startsWith("Row differences:") }) add("CSV comparison")
    if (refs.any { it.startsWith("Project search:") }) add("Project search")
    val web = refs.count { it.startsWith("[Web ") }
    if (web > 0) add("$web web ${if (web == 1) "source" else "sources"}")
    if (refs.any { it.startsWith("[") && " · p." in it }) add("Files")
}.joinToString(" · ")
