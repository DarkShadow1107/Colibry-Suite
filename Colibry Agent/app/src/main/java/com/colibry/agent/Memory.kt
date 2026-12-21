package com.colibry.agent

import java.io.InputStream
import java.nio.ByteBuffer
import org.json.JSONArray
import org.json.JSONObject

const val MEMORY_LIMIT = 3000

// Accept notes and common memory exports, never an entire conversation archive.
fun readMemory(input: InputStream): String {
    val bytes = ByteArray(256 * 1024 + 1)
    var count = 0
    while (count < bytes.size) {
        val n = input.read(bytes, count, bytes.size - count)
        if (n < 0) break
        check(n > 0)
        count += n
    }
    require(count < bytes.size)
    val text = Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes, 0, count))
        .toString().removePrefix("\uFEFF").trim()
    fun field(obj: JSONObject): Any = listOf("memories", "memory", "saved_memories", "content", "text", "value")
        .firstNotNullOf { key -> obj.opt(key)?.takeIf { it is String || it is JSONArray } }
    val data = when (text.first()) {
        '{' -> field(JSONObject(text))
        '[' -> if (text.endsWith("]")) JSONArray(text) else text
        else -> text
    }
    val notes = when (data) {
        is JSONArray -> (0 until data.length()).joinToString("\n") { i ->
            when (val item = data.get(i)) {
                is String -> item
                is JSONObject -> field(item) as String
                else -> error("Unsupported entry")
            }.trim()
        }
        else -> data as String
    }.trim()
    require(notes.isNotEmpty() && notes.length <= MEMORY_LIMIT && '\u0000' !in notes)
    return notes
}
