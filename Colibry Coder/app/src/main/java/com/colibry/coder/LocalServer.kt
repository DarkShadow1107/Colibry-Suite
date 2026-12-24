package com.colibry.coder

import android.content.res.AssetManager
import android.net.Uri
import android.webkit.*
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import java.io.ByteArrayInputStream
import java.io.IOException
import java.io.InputStream

internal fun android.view.View.insetContent() {
    ViewCompat.setOnApplyWindowInsetsListener(this) { view, window ->
        val insets = window.getInsets(WindowInsetsCompat.Type.systemBars() or
            WindowInsetsCompat.Type.displayCutout() or WindowInsetsCompat.Type.ime())
        view.setPadding(insets.left, insets.top, insets.right, insets.bottom)
        WindowInsetsCompat.CONSUMED
    }
}

@Suppress("SetJavaScriptEnabled")
internal fun WebView.offline(editor: Boolean) {
    setBackgroundColor(0xff10111a.toInt())
    settings.apply {
        javaScriptEnabled = true
        domStorageEnabled = editor
        allowContentAccess = false
        allowFileAccess = false
        blockNetworkLoads = true
        mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
        javaScriptCanOpenWindowsAutomatically = false
        setSupportMultipleWindows(false)
        cacheMode = WebSettings.LOAD_NO_CACHE
    }
    CookieManager.getInstance().setAcceptCookie(false)
    ServiceWorkerController.getInstance().apply {
        serviceWorkerWebSettings.blockNetworkLoads = true
        serviceWorkerWebSettings.allowFileAccess = false
        serviceWorkerWebSettings.allowContentAccess = false
        setServiceWorkerClient(object : ServiceWorkerClient() {
            override fun shouldInterceptRequest(request: WebResourceRequest) =
                WebResourceResponse("text/plain", "UTF-8", 403, "Offline", emptyMap(), ByteArrayInputStream(byteArrayOf()))
        })
    }
}

/** Virtual HTTPS server. No listening socket, file:// URLs or network fallback. */
internal class LocalServer(
    private val assets: AssetManager,
    private val host: String,
    private val editor: Boolean,
    private val lookup: (String) -> ByteArray? = { null },
    private val failure: (String) -> Unit
) : WebViewClient() {
    private fun local(uri: Uri) = uri.scheme == "https" && uri.encodedAuthority == host

    override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
        !local(request.url) || (editor && request.url.path != "/index.html")

    override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
        failure("The web renderer stopped. Reopen the project or try a smaller program.")
        return true
    }

    private fun mime(path: String) = when (val ext = path.substringAfterLast('.', "").lowercase()) {
        "js", "mjs", "cjs" -> "text/javascript"
        "html", "htm" -> "text/html"
        "json", "map" -> "application/json"
        "css" -> "text/css"
        "wasm" -> "application/wasm"
        "svg" -> "image/svg+xml"
        "ttf", "otf", "woff", "woff2" -> "font/$ext"
        "txt", "md", "lock" -> "text/plain"
        else -> MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "application/octet-stream"
    }

    private fun reject(status: Int, reason: String) = WebResourceResponse("text/plain", "UTF-8",
        status, reason, mapOf("Cache-Control" to "no-store"), ByteArrayInputStream(reason.toByteArray()))

    override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse {
        val uri = request.url
        if (!local(uri)) return reject(403, "Offline")
        if (request.requestHeaders.keys.any { it.equals("Service-Worker", true) }) return reject(403, "Offline")
        if (request.method !in listOf("GET", "HEAD")) return reject(405, "Method Not Allowed")
        val encoded = uri.encodedPath ?: return reject(400, "Invalid Path")
        if (encoded.contains("%2f", true) || encoded.contains("%5c", true)) return reject(400, "Invalid Path")
        val path = uri.path.orEmpty().removePrefix("/").let { if (it.isEmpty() || it.endsWith('/')) it + "index.html" else it }
        if (!validPath(path)) return reject(400, "Invalid Path")
        var servedPath = path
        val stream: InputStream = try {
            when {
                path.startsWith("_tools/") -> {
                    val tool = path.removePrefix("_tools/")
                    if (editor && !tool.startsWith("codemirror/") && tool != "packs.lock") return reject(403, "Restricted")
                    assets.open("tools/" + tool.replace("/_framework/", "/framework/") + ".asset")
                }
                editor && path.startsWith("Outfit-") -> assets.open(path)
                editor -> assets.open("editor/$path")
                path.startsWith("_run/") && path != "_run/input.json" && path != "_run/terminal.json" ->
                    assets.open("runner/" + path.removePrefix("_run/"))
                else -> {
                    var data = lookup(path)
                    if (data == null && '.' !in path.substringAfterLast('/')) {
                        for (candidate in listOf("$path.html", "$path/index.html")) {
                            data = lookup(candidate) ?: continue
                            servedPath = candidate
                            break
                        }
                    }
                    ByteArrayInputStream(data ?: return reject(404, "Not Found"))
                }
            }
        } catch (_: IOException) {
            return reject(404, "Not Found")
        }
        val policy = if (editor)
            "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'"
        else "default-src 'self' data: blob:; script-src 'self' 'unsafe-inline' 'unsafe-eval' blob: data:; " +
            "style-src 'self' 'unsafe-inline' data:; connect-src 'self' blob: data:; object-src 'none'; " +
            "base-uri 'self'; form-action 'self'; worker-src 'self' blob: data:"
        val headers = mapOf("Cache-Control" to "no-store", "Content-Security-Policy" to policy,
            "Cross-Origin-Opener-Policy" to "same-origin", "Cross-Origin-Embedder-Policy" to "require-corp",
            "X-Content-Type-Options" to "nosniff", "Referrer-Policy" to "no-referrer")
        val type = mime(servedPath)
        val body = if (request.method == "HEAD") { stream.close(); ByteArrayInputStream(byteArrayOf()) } else stream
        return WebResourceResponse(type, if (type.startsWith("text/")) "UTF-8" else null, 200, "OK", headers, body)
    }
}
