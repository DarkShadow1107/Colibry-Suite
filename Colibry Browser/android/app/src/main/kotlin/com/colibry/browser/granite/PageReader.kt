package com.colibry.browser.granite

import android.os.Handler
import android.os.Looper
import com.colibry.browser.citation
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import org.mozilla.geckoview.GeckoResult
import org.mozilla.geckoview.GeckoRuntime
import org.mozilla.geckoview.GeckoSession
import org.mozilla.geckoview.WebExtension
import java.util.UUID

/** Main-thread registry contains only live, non-private Gecko sessions. */
internal class PageReader(private val session: GeckoSession, private val loaded: () -> Boolean,
                          private val visible: () -> Boolean) :
    WebExtension.MessageDelegate, WebExtension.PortDelegate {
    companion object {
        private const val HOST = "colibry_page"
        private var installation: GeckoResult<WebExtension>? = null
        private val tabs = mutableSetOf<PageReader>()
        fun match(key: String) = tabs.lastOrNull { it.loaded() && it.port != null && it.key == key }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var port: WebExtension.Port? = null
    private var pending: ((Map<String, String>?) -> Unit)? = null
    private var key: String? = null
    var document = ""
        private set
    private var approvedKey: String? = null
    private var request = ""
    private var closed = false
    private var ready = false
    private var initial: (() -> Unit)? = null
    private val timeout = Runnable { complete(null) }

    fun install(runtime: GeckoRuntime) {
        val result = installation ?: runtime.webExtensionController.ensureBuiltIn(
            "resource://android/assets/page-reader/", "page-reader@colibry"
        ).also { installation = it }
        result.accept({ extension ->
            if (!closed && extension != null) session.webExtensionController.setMessageDelegate(extension, this, HOST)
            releaseNavigation()
        }, {
            installation = null
            releaseNavigation()
        })
    }

    fun whenReady(load: () -> Unit) {
        if (ready) load() else {
            initial = load
            // Extension initialization must never block normal browsing.
            handler.postDelayed({ releaseNavigation() }, 2000)
        }
    }

    private fun releaseNavigation() {
        ready = true
        val load = initial
        initial = null
        if (!closed) load?.invoke()
    }

    override fun onConnect(port: WebExtension.Port) {
        val sender = port.sender
        if (closed || port.name != HOST || sender.session !== session || !sender.isTopLevel() ||
            sender.environmentType != WebExtension.MessageSender.ENV_TYPE_CONTENT_SCRIPT) {
            port.disconnect()
            return
        }
        invalidate()
        this.port = port
        tabs.add(this)
        location(sender.url.orEmpty())
        port.setDelegate(this)
    }

    fun location(url: String) {
        key = citation(url)?.key
        document = UUID.randomUUID().toString()
        complete(null)
    }

    override fun onDisconnect(port: WebExtension.Port) {
        if (this.port === port) {
            tabs.remove(this)
            this.port = null
            complete(null)
        }
    }

    fun read(result: MethodChannel.Result) = requestPage(null) { result.success(it) }

    fun readOpenTab(expected: String, callback: (String?) -> Unit) =
        requestPage(expected) { callback(it?.get("text")) }

    private fun requestPage(expected: String?, callback: (Map<String, String>?) -> Unit) {
        val target = port
        if (closed || target == null || pending != null || !loaded() ||
            (if (expected == null) !visible() else key != expected)) {
            callback(null)
            return
        }
        approvedKey = expected
        request = UUID.randomUUID().toString()
        pending = callback
        handler.postDelayed(timeout, 5000)
        runCatching { target.postMessage(JSONObject().put("request", request).put("approvedTab", expected != null)) }
            .onFailure { complete(null) }
    }

    override fun onPortMessage(message: Any, port: WebExtension.Port) {
        if (pending == null || port !== this.port || message !is JSONObject || message.optString("request") != request) return
        val url = message.optString("url")
        val text = message.optString("text")
        val page = citation(url)
        if (loaded() && page != null && text.isNotBlank() && text.length <= 80000 &&
            (if (approvedKey == null) visible() else approvedKey == page.key && key == page.key)) {
            complete(mapOf("url" to page.url, "key" to page.key, "text" to text))
        } else complete(null)
    }

    private fun complete(value: Map<String, String>?) {
        handler.removeCallbacks(timeout)
        val callback = pending
        pending = null
        approvedKey = null
        callback?.invoke(value)
    }

    fun invalidate() {
        tabs.remove(this)
        complete(null)
        val old = port
        port = null
        runCatching { old?.disconnect() }
    }

    fun close() {
        closed = true
        initial = null
        handler.removeCallbacksAndMessages(null)
        invalidate()
    }
}
