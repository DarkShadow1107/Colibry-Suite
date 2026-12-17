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

    init {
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
    }

    /** Lists one remote directory using absolute paths. */
    fun list(path: String): List<RemoteEntry> {
        requireCode(command("CWD $path"), 250)
        val data = openPassive()
        val reply = command("LIST")
        if (reply.first !in 125..150) {
            data.close()
            throw IOException(reply.second)
        }
        val entries = mutableListOf<RemoteEntry>()
        data.getInputStream().bufferedReader(Charsets.UTF_8).useLines { lines ->
            lines.forEach { line ->
                parse(line)?.let { entries.add(it.copy(path = join(path, it.name))) }
            }
        }
        data.close()
        readReply()
        return entries.sortedWith(
            compareBy<RemoteEntry> { !it.isDirectory }.thenBy { it.name.lowercase(Locale.getDefault()) },
        )
    }

    fun download(remotePath: String, local: File) {
        val data = openPassive()
        val reply = command("RETR $remotePath")
        if (reply.first !in 125..150) {
            data.close()
            throw IOException(reply.second)
        }
        local.parentFile?.mkdirs()
        data.getInputStream().use { input ->
            local.outputStream().use { output -> input.copyTo(output) }
        }
        data.close()
        readReply()
    }

    fun upload(local: File, remotePath: String) {
        val data = openPassive()
        val reply = command("STOR $remotePath")
        if (reply.first !in 125..150) {
            data.close()
            throw IOException(reply.second)
        }
        local.inputStream().use { input ->
            data.getOutputStream().use { output -> input.copyTo(output) }
        }
        data.close()
        readReply()
    }

    override fun close() {
        try {
            command("QUIT")
        } catch (_: Exception) {}
        try {
            control.close()
        } catch (_: Exception) {}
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
        return Socket().apply {
            connect(InetSocketAddress(host, dataPort), CONNECT_TIMEOUT_MS)
            soTimeout = READ_TIMEOUT_MS
        }
    }

    private fun command(text: String): Pair<Int, String> {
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

    private fun parse(line: String): RemoteEntry? {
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
        val LIST_PATTERN = Regex(
            "^([-dl])([rwx-]{9})\\s+\\d+\\s+\\S+\\s+\\S+\\s+(\\d+)\\s+\\w{3}\\s+\\d+\\s+[\\d:]+\\s+(.+)$",
        )
    }
}
