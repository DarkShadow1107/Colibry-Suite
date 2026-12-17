package com.colibry.desktop.linux

/** Parses progress reported by the child process, not an estimated overall percentage. */
internal class FedoraProgress(private val changed: (String, Double?) -> Unit) {
    private val pending = StringBuilder()
    private var packagePhase = false
    private val ansi = Regex("\\u001B\\[[0-?]*[ -/]*[@-~]")
    private val counts = Regex("\\[\\s*(\\d{1,7})\\s*/\\s*(\\d{1,7})\\s*]")

    fun accept(chars: CharArray, length: Int) {
        for (index in 0 until length) {
            val char = chars[index]
            if (char == '\r' || char == '\n') {
                if (pending.isNotEmpty()) consume(pending.toString())
                pending.setLength(0)
            } else if (pending.length < 4096) {
                pending.append(char)
            }
        }
    }

    private fun consume(raw: String) {
        val line = ansi.replace(raw, "").trim()
        if (line.startsWith("COLIBRY_PHASE:")) {
            val phase = line.substringAfter(':').trim().take(100)
            packagePhase = phase == "Installing desktop packages" || phase == "Updating image loaders"
            changed(phase, null)
            return
        }
        if (!packagePhase) return
        val match = counts.find(line) ?: return
        val current = match.groupValues[1].toIntOrNull() ?: return
        val total = match.groupValues[2].toIntOrNull() ?: return
        if (total <= 0 || current !in 0..total) return
        changed("Current package transaction", current.toDouble() * 100.0 / total)
    }
}
