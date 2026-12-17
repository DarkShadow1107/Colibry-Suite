package com.colibry.files.wear

import android.util.Log
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.io.PrintWriter
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread
import kotlin.random.Random

/**
 * A small read/write FTP server for moving APKs and media on and off the watch
 * over the local network.
 *
 * Passive mode only, one client at a time, and every path is confined to the
 * folder the server was started in. Credentials are per-session and shown in
 * the watch UI.
 */
class FtpServer(private val root: File) {
    val username = "colibry"
    val password = Random.nextInt(1000, 10000).toString()
    val port = 2121

    private val running = AtomicBoolean(false)
    private var controlServer: ServerSocket? = null
    private var client: Socket? = null
    private var worker: Thread? = null

    fun start() {
        if (!running.compareAndSet(false, true)) return
        worker = thread(name = "colibry-ftp", isDaemon = true) { serve() }
    }

    fun stop() {
        running.set(false)
        try {
            client?.close()
        } catch (_: Exception) {}
        try {
            controlServer?.close()
        } catch (_: Exception) {}
        client = null
        controlServer = null
    }

    fun isRunning(): Boolean = running.get()

    fun address(): String = "ftp://${localIpv4() ?: "127.0.0.1"}:$port"

    private fun serve() {
        try {
            ServerSocket(port).use { server ->
                controlServer = server
                while (running.get()) {
                    val socket = try {
                        server.accept()
                    } catch (_: Exception) {
                        break
                    }
                    if (!running.get()) {
                        socket.close()
                        break
                    }
                    client = socket
                    try {
                        handle(socket)
                    } catch (error: Exception) {
                        Log.w(TAG, "FTP client ended", error)
                    } finally {
                        try {
                            socket.close()
                        } catch (_: Exception) {}
                        client = null
                    }
                }
            }
        } catch (error: Exception) {
            Log.e(TAG, "FTP server stopped", error)
        } finally {
            running.set(false)
        }
    }

    private fun handle(socket: Socket) {
        val input = BufferedReader(InputStreamReader(socket.getInputStream(), Charsets.UTF_8))
        val output = PrintWriter(OutputStreamWriter(socket.getOutputStream(), Charsets.UTF_8), true)
        fun reply(text: String) {
            output.print("$text\r\n")
            output.flush()
        }

        var cwd = root
        var loggedIn = false
        var passive: ServerSocket? = null
        var renameFrom: File? = null
        reply("220 Colibry Files FTP ready")

        while (running.get()) {
            val line = input.readLine() ?: break
            val command = line.substringBefore(' ').uppercase(Locale.US)
            val argument = line.substringAfter(' ', "")
            when (command) {
                "USER" -> reply("331 Password required")
                "PASS" -> {
                    if (argument == password) {
                        loggedIn = true
                        reply("230 Logged in")
                    } else {
                        reply("530 Wrong password")
                    }
                }
                "QUIT" -> {
                    reply("221 Bye")
                    break
                }
                "NOOP" -> reply("200 OK")
                "SYST" -> reply("215 UNIX Type: L8")
                "FEAT" -> {
                    reply("211-Features:")
                    reply(" PASV")
                    reply(" SIZE")
                    reply(" MDTM")
                    reply(" UTF8")
                    reply(" MLSD")
                    reply("211 End")
                }
                "OPTS" -> reply("200 OK")
                "TYPE" -> reply("200 Type set to ${argument.ifEmpty { "I" }}")
                "PWD", "XPWD" -> reply("257 \"/${relative(cwd)}\" is the current directory")
                "CWD", "XCWD" -> {
                    val target = resolve(cwd, argument)
                    if (target != null && target.isDirectory) {
                        cwd = target
                        reply("250 Directory changed")
                    } else {
                        reply("550 No such directory")
                    }
                }
                "CDUP", "XCUP" -> {
                    val parent = cwd.parentFile
                    if (parent != null && isInside(parent)) cwd = parent
                    reply("250 OK")
                }
                "PASV" -> {
                    closePassive(passive)
                    passive = try {
                        ServerSocket(0).also { server ->
                            val host = socket.localAddress.hostAddress ?: "127.0.0.1"
                            val p = server.localPort
                            reply("227 Entering Passive Mode (${host.replace('.', ',')},${p / 256},${p % 256})")
                        }
                    } catch (_: Exception) {
                        reply("425 Cannot open data connection")
                        null
                    }
                }
                "LIST", "NLST", "MLSD" -> {
                    if (!loggedIn) {
                        reply("530 Not logged in")
                    } else if (passive == null) {
                        reply("425 Use PASV first")
                    } else {
                        val cleanArgument = argument.split(' ').firstOrNull { !it.startsWith("-") } ?: ""
                        val directory = resolve(cwd, cleanArgument.ifEmpty { "." })
                        if (directory == null || !directory.isDirectory) {
                            reply("550 No such directory")
                        } else {
                            reply("150 Opening data connection")
                            try {
                                passive!!.accept().use { data ->
                                    val writer = PrintWriter(
                                        OutputStreamWriter(data.getOutputStream(), Charsets.UTF_8),
                                        true,
                                    )
                                    val entries = directory.listFiles()?.sortedWith(
                                        compareBy<File> { !it.isDirectory }.thenBy { it.name.lowercase(Locale.US) },
                                    ) ?: emptyList()
                                    for (entry in entries) {
                                        when (command) {
                                            "NLST" -> writer.print("${entry.name}\r\n")
                                            "MLSD" -> writer.print("${mlsdLine(entry)}\r\n")
                                            else -> writer.print("${listLine(entry)}\r\n")
                                        }
                                    }
                                    writer.flush()
                                }
                                reply("226 Transfer complete")
                            } catch (_: Exception) {
                                reply("426 Transfer failed")
                            }
                            closePassive(passive)
                            passive = null
                        }
                    }
                }
                "RETR" -> {
                    val file = resolve(cwd, argument)
                    if (!loggedIn) {
                        reply("530 Not logged in")
                    } else if (file == null || !file.isFile) {
                        reply("550 No such file")
                    } else if (passive == null) {
                        reply("425 Use PASV first")
                    } else {
                        reply("150 Opening binary mode data connection")
                        try {
                            passive!!.accept().use { data ->
                                file.inputStream().use { source ->
                                    data.getOutputStream().use { sink -> source.copyTo(sink) }
                                }
                            }
                            reply("226 Transfer complete")
                        } catch (_: Exception) {
                            reply("426 Transfer failed")
                        }
                        closePassive(passive)
                        passive = null
                    }
                }
                "STOR" -> {
                    val file = resolve(cwd, argument)
                    if (!loggedIn) {
                        reply("530 Not logged in")
                    } else if (file == null || file.isDirectory) {
                        reply("550 Cannot write there")
                    } else if (passive == null) {
                        reply("425 Use PASV first")
                    } else {
                        reply("150 Opening binary mode data connection")
                        try {
                            file.parentFile?.mkdirs()
                            passive!!.accept().use { data ->
                                data.getInputStream().use { source ->
                                    file.outputStream().use { sink -> source.copyTo(sink) }
                                }
                            }
                            reply("226 Transfer complete")
                        } catch (_: Exception) {
                            reply("426 Transfer failed")
                        }
                        closePassive(passive)
                        passive = null
                    }
                }
                "DELE" -> {
                    val file = resolve(cwd, argument)
                    if (file != null && file.isFile && file.delete()) reply("250 Deleted") else reply("550 Not deleted")
                }
                "MKD", "XMKD" -> {
                    val dir = resolve(cwd, argument)
                    if (dir != null && dir.mkdirs()) reply("257 \"/${relative(dir)}\" created") else reply("550 Not created")
                }
                "RMD", "XRMD" -> {
                    val dir = resolve(cwd, argument)
                    if (dir != null && dir != root && dir.isDirectory && dir.delete()) {
                        reply("250 Removed")
                    } else {
                        reply("550 Not removed")
                    }
                }
                "RNFR" -> {
                    val file = resolve(cwd, argument)
                    renameFrom = file
                    reply(if (file != null && file.exists()) "350 Ready for RNTO" else "550 Not found")
                }
                "RNTO" -> {
                    val source = renameFrom
                    val target = resolve(cwd, argument)
                    renameFrom = null
                    reply(
                        if (source != null && target != null && source.renameTo(target)) "250 Renamed"
                        else "550 Not renamed",
                    )
                }
                "SIZE" -> {
                    val file = resolve(cwd, argument)
                    reply(if (file != null && file.isFile) "213 ${file.length()}" else "550 Not a file")
                }
                "MDTM" -> {
                    val file = resolve(cwd, argument)
                    reply(
                        if (file != null) {
                            "213 " + SimpleDateFormat("yyyyMMddHHmmss", Locale.US).format(Date(file.lastModified()))
                        } else {
                            "550 Not found"
                        },
                    )
                }
                else -> reply("502 Command not implemented")
            }
        }
        closePassive(passive)
    }

    private fun resolve(base: File, argument: String): File? {
        if (argument.isEmpty() || argument == ".") return base
        val candidate = if (argument.startsWith("/")) {
            File(root, argument.trimStart('/'))
        } else {
            File(base, argument)
        }
        return try {
            candidate.canonicalFile.takeIf { isInside(it) }
        } catch (_: Exception) {
            null
        }
    }

    private fun isInside(file: File): Boolean {
        return try {
            val base = root.canonicalPath
            val path = file.canonicalPath
            path == base || path.startsWith("$base${File.separator}")
        } catch (_: Exception) {
            false
        }
    }

    private fun relative(file: File): String {
        val path = try {
            file.canonicalPath.removePrefix(root.canonicalPath)
        } catch (_: Exception) {
            ""
        }
        return path.trimStart(File.separatorChar).replace(File.separatorChar, '/')
    }

    private fun listLine(entry: File): String {
        val mode = if (entry.isDirectory) "drwxr-xr-x" else "-rw-r--r--"
        val date = SimpleDateFormat("MMM dd HH:mm", Locale.US).format(Date(entry.lastModified()))
        return "$mode 1 owner group ${entry.length()} $date ${entry.name}"
    }

    private fun mlsdLine(entry: File): String {
        val type = if (entry.isDirectory) "dir" else "file"
        val modified = SimpleDateFormat("yyyyMMddHHmmss", Locale.US).format(Date(entry.lastModified()))
        return "type=$type;size=${entry.length()};modify=$modified; ${entry.name}"
    }

    private fun closePassive(server: ServerSocket?) {
        try {
            server?.close()
        } catch (_: Exception) {}
    }

    companion object {
        private const val TAG = "ColibryFtp"

        /** First non-loopback IPv4 address, preferring Wi-Fi. */
        fun localIpv4(): String? {
            return try {
                val enumeration = NetworkInterface.getNetworkInterfaces() ?: return null
                val networks = mutableListOf<NetworkInterface>()
                while (enumeration.hasMoreElements()) networks.add(enumeration.nextElement())
                val ordered = networks
                    .filter { it.isUp && !it.isLoopback }
                    .sortedBy { if (it.name?.startsWith("wlan") == true) 0 else 1 }
                for (network in ordered) {
                    val addresses = network.inetAddresses
                    while (addresses.hasMoreElements()) {
                        val address = addresses.nextElement()
                        if (address is java.net.Inet4Address && !address.isLoopbackAddress) {
                            return address.hostAddress
                        }
                    }
                }
                null
            } catch (_: Exception) {
                null
            }
        }
    }
}
