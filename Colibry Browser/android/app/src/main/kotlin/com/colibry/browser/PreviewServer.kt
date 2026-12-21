package com.colibry.browser

import android.net.Uri
import android.webkit.MimeTypeMap
import java.io.ByteArrayOutputStream
import java.io.Closeable
import java.io.InputStream
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.UUID
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import java.util.zip.ZipInputStream

/** Per-window, read-only virtual directory. No files are extracted or proxied. */
internal class PreviewServer(input: InputStream, private val consoleScript: ByteArray,
                             private val log: (String) -> Unit) : Closeable {
    private val files = mutableMapOf<String, ByteArray>()
    private val clients = ConcurrentHashMap.newKeySet<Socket>()
    private val workers = ThreadPoolExecutor(4, 4, 0, TimeUnit.SECONDS, ArrayBlockingQueue(12))
    private val messages = AtomicInteger()
    private val listener: ServerSocket
    val authority: String
    val origin: String

    init {
        ZipInputStream(input.buffered()).use { zip ->
            var remaining = 34 * 1024 * 1024
            val buffer = ByteArray(16384)
            while (true) {
                val item = zip.nextEntry ?: break
                val name = item.name
                require(files.size < 420 && safe(name) && name !in files && !item.isDirectory)
                val out = ByteArrayOutputStream()
                while (true) {
                    val count = zip.read(buffer)
                    if (count < 0) break
                    remaining -= count
                    require(remaining >= 0)
                    out.write(buffer, 0, count)
                }
                files[name] = out.toByteArray()
            }
        }
        // Gecko resolves subdomains of localhost to loopback. A different random
        // host isolates each origin and authenticates even root-relative fetches.
        listener = ServerSocket(0, 12, InetAddress.getByAddress(byteArrayOf(127, 0, 0, 1)))
        authority = "${UUID.randomUUID()}.localhost:${listener.localPort}"
        origin = "http://$authority"
    }

    private fun safe(name: String) = name.length in 1..220 && name.split('/').all { part ->
        part.isNotBlank() && !part.startsWith('.') && part.none { it.isISOControl() || it in "\\:?#" }
    }

    fun start(entry: String): String {
        require(entry in files && entry.substringAfterLast('.').lowercase() in listOf("html", "htm"))
        Thread({
            while (!listener.isClosed) {
                val socket = try { listener.accept() } catch (_: Exception) { break }
                clients.add(socket)
                try {
                    workers.execute {
                        try { socket.use { respond(it) } }
                        catch (_: Exception) { /* closed tab, timeout or malformed request */ }
                        finally { clients.remove(socket) }
                    }
                } catch (_: java.util.concurrent.RejectedExecutionException) {
                    clients.remove(socket)
                    socket.close()
                }
            }
        }, "Coder preview").start()
        return "$origin/${Uri.encode(entry, "/")}"
    }

    private fun respond(socket: Socket) {
        socket.soTimeout = 3000
        val input = socket.getInputStream().buffered()
        val output = socket.getOutputStream().buffered()
        var budget = 16384
        fun line(): String {
            val text = StringBuilder()
            while (--budget > 0) {
                val c = input.read()
                require(c >= 0)
                if (c == 10) return text.toString().removeSuffix("\r")
                text.append(c.toChar())
            }
            error("Request too large")
        }
        val request = line().split(' ')
        require(request.size == 3 && request[1].startsWith('/') && !request[1].startsWith("//"))
        val headers = mutableMapOf<String, String>()
        while (true) {
            val field = line()
            if (field.isEmpty()) break
            val key = field.substringBefore(':').lowercase()
            require(key.isNotBlank() && key !in headers)
            headers[key] = field.substringAfter(':').trim()
        }
        fun send(status: String, type: String = "text/plain", body: ByteArray = byteArrayOf()) {
            val policy = "default-src 'none'; script-src 'self' 'unsafe-inline' 'unsafe-eval'; " +
                "style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' blob:; " +
                "font-src 'self' data:; connect-src 'self'; base-uri 'self'; form-action 'self'; " +
                "frame-ancestors 'none'; worker-src 'none'; sandbox allow-scripts allow-same-origin allow-forms"
            val head = "HTTP/1.1 $status\r\nConnection: close\r\nContent-Type: $type\r\n" +
                "Content-Length: ${body.size}\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\n" +
                "X-Content-Type-Options: nosniff\r\nCross-Origin-Resource-Policy: same-origin\r\n" +
                "X-DNS-Prefetch-Control: off\r\nContent-Security-Policy: $policy\r\n\r\n"
            output.write(head.toByteArray())
            if (request[0] != "HEAD") output.write(body)
            output.flush()
        }
        if (headers["host"] != authority || headers["origin"]?.let { it != origin } == true ||
            headers["sec-fetch-site"] in listOf("cross-site", "same-site") || "service-worker" in headers) {
            return send("403 Forbidden")
        }
        if (request[0] !in listOf("GET","HEAD")) return send("405 Method Not Allowed")
        val raw = request[1].substringBefore('?').drop(1)
        if (raw.contains("%2f", true) || raw.contains("%5c", true)) return send("400 Bad Request")
        val path = Uri.decode(raw)
        if (path == ".coder/console.js") return send("200 OK", "text/javascript", consoleScript)
        if (path == ".coder/log") {
            if (messages.incrementAndGet() <= 250) log(Uri.decode(request[1].substringAfter('?', "")).take(2000))
            return send("204 No Content")
        }
        var file = if (path.isEmpty() || path.endsWith('/')) path + "index.html" else path
        if (!safe(file)) return send("400 Bad Request")
        if (file !in files && '.' !in file.substringAfterLast('/')) {
            file = if ("$file.html" in files) "$file.html" else "$file/index.html"
        }
        val data = files[file] ?: run {
            if (messages.incrementAndGet() <= 250) log("404 · $file")
            return send("404 Not Found")
        }
        val type = when (val ext = file.substringAfterLast('.').lowercase()) {
            "html","htm" -> "text/html; charset=utf-8"
            "js","mjs" -> "text/javascript; charset=utf-8"
            "css" -> "text/css; charset=utf-8"
            "json" -> "application/json"
            "svg" -> "image/svg+xml"
            "wasm" -> "application/wasm"
            "woff","woff2","ttf","otf" -> "font/$ext"
            else -> MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "application/octet-stream"
        }
        if (!type.startsWith("text/html")) return send("200 OK", type, data)
        val html = data.toString(Charsets.UTF_8)
        val at = Regex("""(?i)^\uFEFF?\s*<!doctype[^>]*>""").find(html)?.value?.length ?: 0
        val script = """<script src="/.coder/console.js"></script>"""
        send("200 OK", type, (html.take(at) + script + html.drop(at)).toByteArray())
    }

    override fun close() {
        listener.close()
        workers.shutdownNow()
        clients.forEach { runCatching { it.close() } }
    }
}
