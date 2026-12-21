package com.colibry.files.wear

import java.io.BufferedReader
import java.io.File
import java.io.IOException
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.io.PrintWriter
import java.net.InetSocketAddress
import java.net.Socket
import java.util.Locale

data class RemoteEntry(
    val name: String,
    val path: String,
    val isDirectory: Boolean,
    val size: Long,
)

/**
 * Minimal passive-mode FTP client for network locations.
 *
 * Supports plain FTP (the same protocol the Android Files app's network
 * locations use), listing, downloads and uploads. No TLS: connect only to
 * servers you trust on your own network.
 */
class FtpClient(host: String, port: Int, user: String, password: String) : AutoCloseable {
    private val control = Socket()
    private val reader: BufferedReader
    private val writer: PrintWriter
    @Volatile private var activeData: Socket? = null
    private var tryMlsd = true

    init {
        try {
            control.connect(InetSocketAddress(host, port), CONNECT_TIMEOUT_MS)
            control.soTimeout = READ_TIMEOUT_MS
            reader = BufferedReader(InputStreamReader(control.getInputStream(), Charsets.UTF_8))
            writer = PrintWriter(OutputStreamWriter(control.getOutputStream(), Charsets.UTF_8), true)
            requireCode(readReply(), 220)
            val userReply = command("USER $user")
            requireCode(userReply, 331, 230)
            if (userReply.first == 331) {
                requireCode(command("PASS $password"), 230)
            }
            requireCode(command("TYPE I"), 200)
        } catch (e: Exception) {
            control.close()
            throw e
        }
    }

    /** Lists one remote directory using absolute paths. */
    fun list(path: String): List<RemoteEntry> {
        requireCode(command("CWD $path"), 250)
        val entries = mutableListOf<RemoteEntry>()
        fun readListing(data: Socket, parseEntry: (String) -> RemoteEntry?) {
            data.getInputStream().bufferedReader(Charsets.UTF_8).useLines { lines ->
                lines.forEach { line ->
                    val entry = parseEntry(line) ?: return@forEach
                    if (entry.name.isNotBlank() && entry.name.none { it == '/' || it == '\\' || it.isISOControl() }) {
                        entries.add(entry.copy(path = join(path, entry.name)))
                    }
                }
            }
        }
        // Prefer machine-readable names and sizes, including spaces and Unicode.
        // Older servers only understand LIST. Remember this for the connection.
        if (tryMlsd) tryMlsd = transfer("MLSD") { readListing(it, ::parseMlsd) }
        if (!tryMlsd) transfer("LIST") { readListing(it, ::parse) }
        return entries.sortedWith(
            compareBy<RemoteEntry> { !it.isDirectory }.thenBy { it.name.lowercase(Locale.getDefault()) },
        )
    }

    fun download(remotePath: String, local: File, progress: (Long) -> Unit) {
        transfer("RETR $remotePath") { data ->
            val input = data.getInputStream()
            local.outputStream().use { output ->
                val buffer = ByteArray(32768)
                var total = 0L
                while (true) {
                    val n = input.read(buffer)
                    if (n < 0) break
                    output.write(buffer, 0, n)
                    total += n
                    progress(total)
                }
            }
        }
    }

    fun upload(local: File, remotePath: String) {
        transfer("STOR $remotePath") { data ->
            local.inputStream().use { input -> input.copyTo(data.getOutputStream()) }
        }
    }

    private fun transfer(request: String, block: (Socket) -> Unit): Boolean {
        try {
            openPassive().use { data ->
                activeData = data
                val reply = command(request)
                if (request == "MLSD" && reply.first in setOf(500, 501, 502, 504)) return false
                requireCode(reply, 125, 150)
                block(data)
            }
            // End-of-stream alone can also mean the server aborted the transfer.
            requireCode(readReply(), 226, 250)
            return true
        } finally { activeData = null }
    }

    override fun close() {
        try { activeData?.close() } finally { control.close() }
    }

    private fun openPassive(): Socket {
        val reply = command("PASV")
        if (reply.first != 227) throw IOException(reply.second)
        val match = Regex("\\((\\d+),(\\d+),(\\d+),(\\d+),(\\d+),(\\d+)\\)").find(reply.second)
            ?: throw IOException("Unreadable PASV reply")
        // Some servers advertise an internal address; the control connection
        // knows the reachable one.
        val host = control.inetAddress.hostAddress
        val dataPort = match.groupValues[5].toInt() * 256 + match.groupValues[6].toInt()
        val socket = Socket()
        try {
            socket.connect(InetSocketAddress(host, dataPort), CONNECT_TIMEOUT_MS)
            socket.soTimeout = READ_TIMEOUT_MS
            return socket
        } catch (e: Exception) {
            socket.close()
            throw e
        }
    }

    private fun command(text: String): Pair<Int, String> {
        require(text.none { it == '\r' || it == '\n' || it == '\u0000' }) { "Invalid FTP command" }
        writer.print("$text\r\n")
        writer.flush()
        return readReply()
    }

    private fun readReply(): Pair<Int, String> {
        val first = reader.readLine() ?: throw IOException("Connection closed")
        val code = first.take(3).toIntOrNull() ?: throw IOException("Bad reply: $first")
        val text = StringBuilder(first)
        if (first.length > 3 && first[3] == '-') {
            val terminator = "$code "
            while (true) {
                val line = reader.readLine() ?: break
                text.append('\n').append(line)
                if (line.startsWith(terminator)) break
            }
        }
        return code to text.toString()
    }

    private fun requireCode(reply: Pair<Int, String>, vararg codes: Int) {
        if (reply.first !in codes) throw IOException(reply.second.substringAfter(' ').trim())
    }

    private fun parseMlsd(line: String): RemoteEntry? {
        val name = line.substringAfter(' ', "")
        if (name.isBlank() || name == "." || name == "..") return null
        var type = ""
        var size = 0L
        for (fact in line.substringBefore(' ').split(';')) {
            val value = fact.substringAfter('=')
            when (fact.substringBefore('=').lowercase(Locale.ROOT)) {
                "type" -> type = value.lowercase(Locale.ROOT)
                "size" -> size = value.toLongOrNull()?.coerceAtLeast(0) ?: 0L
            }
        }
        if (type != "file" && type != "dir") return null // Includes cdir and pdir.
        return RemoteEntry(name, name, type == "dir", size)
    }

    private fun parse(line: String): RemoteEntry? {
        DOS_PATTERN.matchEntire(line)?.let {
            val name = it.groupValues[2].trim()
            if (name == "." || name == "..") return null
            return RemoteEntry(name, name, it.groupValues[1].equals("<DIR>", true),
                it.groupValues[1].toLongOrNull() ?: 0L)
        }
        val match = LIST_PATTERN.find(line)
        if (match != null) {
            val name = match.groupValues[4].trim()
            if (name == "." || name == "..") return null
            return RemoteEntry(
                name = name,
                path = name,
                isDirectory = match.groupValues[1] == "d",
                size = match.groupValues[3].toLongOrNull() ?: 0L,
            )
        }
        // Fallback for servers with non-standard date columns.
        if (!line.startsWith("-") && !line.startsWith("d")) return null
        val name = line.substringAfterLast(' ').trim()
        if (name.isEmpty() || name == "." || name == "..") return null
        return RemoteEntry(name, name, line.startsWith("d"), 0L)
    }

    private fun join(base: String, name: String): String =
        if (base.endsWith("/")) "$base$name" else "$base/$name"

    private companion object {
        const val CONNECT_TIMEOUT_MS = 15_000
        const val READ_TIMEOUT_MS = 20_000
        val DOS_PATTERN = Regex(
            """\d{2}-\d{2}-\d{2,4}\s+\d{1,2}:\d{2}\s*(?:AM|PM)?\s+(<DIR>|\d+)\s+(.+)""",
            RegexOption.IGNORE_CASE,
        )
        val LIST_PATTERN = Regex(
            "^([-dl])([rwx-]{9})\\s+\\d+\\s+\\S+\\s+\\S+\\s+(\\d+)\\s+\\w{3}\\s+\\d+\\s+[\\d:]+\\s+(.+)$",
        )
    }
}
