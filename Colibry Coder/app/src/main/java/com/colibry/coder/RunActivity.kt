package com.colibry.coder

import android.app.Application
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.os.Bundle
import android.util.AtomicFile
import android.view.View
import android.webkit.*
import android.widget.*
import androidx.activity.ComponentActivity
import androidx.activity.addCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.enableEdgeToEdge
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.util.UUID

class CoderApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        if (getProcessName().endsWith(":runner")) WebView.setDataDirectorySuffix("runner")
    }
}

/** Untrusted projects run in a separate WebView renderer, without the editor bridge. */
class RunActivity : ComponentActivity() {
    private lateinit var layout: LinearLayout
    private lateinit var logs: LinearLayout
    private lateinit var console: ScrollView
    private var view: WebView? = null
    private var watchdog: Runnable? = null
    private var logSize = 0
    private val host = "${UUID.randomUUID()}.coder.invalid"
    private val origin = "https://$host/"
    private val output by lazy { AtomicFile(File(cacheDir, "generated.json")) }
    @Volatile private var published = false
    @Volatile private var site = emptyMap<String, ByteArray>()
    private var paths = emptySet<String>()
    private var entry = ""
    private var root = ""
    private val diagnostic = Regex("""^coder:([^:]+):(\d+): ([\s\S]*)$""")
    private val preview by lazy { BrowserPreview(this) }
    private var generation = 0
    private var preferBrowser = true
    private var pendingComponent: JSONObject? = null
    private val openPreview = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        preview.clear()
        if (result.resultCode == RESULT_OK) finish() else fallback()
    }

    private fun fallback() {
        preferBrowser = false
        Toast.makeText(this, "Colibry Browser could not open this site. Using the device preview.", Toast.LENGTH_SHORT).show()
        val component = pendingComponent
        if (component != null && view != null) {
            pendingComponent = null
            view?.evaluateJavascript("window.resumeComponent?.()", null)
        } else if (site.isEmpty() || view == null) start()
        else view?.loadUrl(origin + android.net.Uri.encode(entry, "/"))
    }

    private fun launchPreview(intent: Intent) {
        try { openPreview.launch(intent) }
        catch (_: RuntimeException) { preview.clear(); fallback() }
    }

    private fun log(message: String, file: String = "", line: Int = 0) {
        if (logSize >= 64000 || logs.childCount > 300) return
        val label = message.take(8192)
        logSize += label.length
        logs.addView(TextView(this).apply {
            typeface = Typeface.MONOSPACE
            textSize = 13f
            setTextColor(Color.WHITE)
            text = label
            setTextIsSelectable(true)
            if (line > 0 && file in paths) {
                text = "$file:$line  $label"
                setTextColor(0xffffbf78.toInt())
                setOnClickListener {
                    setResult(RESULT_OK, Intent().putExtra("file", file).putExtra("line", line))
                    finish()
                }
            }
        })
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setResult(RESULT_OK)
        layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(0xff10111a.toInt())
            insetContent()
        }
        val bar = LinearLayout(this)
        fun button(title: String, action: () -> Unit) {
            bar.addView(Button(this).apply {
                text = title
                isAllCaps = false
                setOnClickListener { action() }
            }, LinearLayout.LayoutParams(0, -2, 1f))
        }
        button("Stop") { finish() }
        button("Reload") { start() }
        button("Console") { console.visibility = if (console.visibility == View.VISIBLE) View.GONE else View.VISIBLE }
        layout.addView(bar)
        logs = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(22, 16, 22, 12) }
        console = ScrollView(this).apply { addView(logs); visibility = View.GONE }
        layout.addView(console, LinearLayout.LayoutParams(-1, 0, .6f))
        setContentView(layout)
        onBackPressedDispatcher.addCallback(this) {
            val browser = view
            if (browser != null && browser.canGoBack() && browser.url != origin + entry &&
                browser.copyBackForwardList().currentIndex > 1) browser.goBack() else finish()
        }
        if (savedInstanceState == null) start() else fail("Run interrupted. Choose Reload to run again.")
    }

    private fun start() {
        val current = ++generation
        dispose()
        output.delete()
        published = false
        pendingComponent = null
        site = emptyMap()
        root = ""
        logs.removeAllViews()
        logSize = 0
        console.visibility = View.GONE
        lifecycleScope.launch {
            try {
                val data = withContext(Dispatchers.IO) { AtomicFile(File(cacheDir, "run.json")).readFully() }
                if (current != generation) return@launch
                val request = withContext(Dispatchers.Default) { JSONObject(String(data, Charsets.UTF_8)) }
                if (current != generation) return@launch
                val task = runCatching { preview.webTask(request) }.getOrNull()
                preferBrowser = preferBrowser && task != null && request.optBoolean("browser", true) && preview.available()
                if (preferBrowser) {
                    val intent = withContext(Dispatchers.IO) { runCatching { preview.direct(request) }.getOrNull() }
                    if (current != generation) return@launch
                    if (intent != null) {
                        launchPreview(intent)
                        return@launch
                    }
                }
                val browser = WebView(this@RunActivity)
                view = browser
                layout.addView(browser, 1, LinearLayout.LayoutParams(-1, 0, 1f))
                browser.offline(editor = false)
                paths = request.getJSONObject("files").keys().asSequence().toSet()
                entry = request.getString("entry")
                val webPath = task?.getString("entry").orEmpty()
                val component = webPath.endsWith(".controller.ts") || webPath.substringAfterLast('.').lowercase() in listOf("jsx", "tsx")
                if (preferBrowser && component) pendingComponent = request
                val input = if (pendingComponent != null) request.put("deferComponent", true).toString().toByteArray() else data
                browser.webViewClient = LocalServer(assets, host, false, { path ->
                    if (path == "_run/input.json" && !published) input else site[path]
                }) { message -> if (browser === view) fail(message) }
                browser.webChromeClient = chrome(browser)
                browser.loadUrl(origin + "_run/index.html")
                watchdog = Runnable {
                    if (view === browser) fail("Run exceeded two minutes. Stop and try a smaller program.")
                }.also { layout.postDelayed(it, 120_000L) }
            } catch (e: Exception) {
                if (current == generation && !isDestroyed) fail(e.message ?: "Could not open snapshot.")
            }
        }
    }

    private fun chrome(browser: WebView) = object : WebChromeClient() {
        override fun onConsoleMessage(message: ConsoleMessage): Boolean {
            if (browser !== view) return true
            val path = android.net.Uri.parse(message.sourceId().orEmpty()).path.orEmpty().removePrefix("/")
            val text = message.message().orEmpty().take(8192)
            val match = diagnostic.matchEntire(text)?.groupValues
            if (match != null) log(match[3], match[1], match[2].toIntOrNull() ?: 0)
            else log(text, root + path, message.lineNumber())
            if (message.messageLevel() == ConsoleMessage.MessageLevel.ERROR) console.visibility = View.VISIBLE
            return true
        }

        // A single, bounded response from the bootstrap page. It can publish a
        // temporary site or propose output files. It cannot change a project.
        override fun onJsPrompt(v: WebView, url: String, message: String, defaultValue: String?, result: JsPromptResult): Boolean {
            if (browser !== view || published || url != origin + "_run/index.html" || message != "coder:result") {
                result.cancel()
                return true
            }
            try {
                val text = defaultValue.orEmpty()
                require(text.length <= 16 * 1024 * 1024)
                val payload = JSONObject(text)
                val changes = payload.optJSONObject("changes")
                if (changes != null && changes.length() > 0) {
                    checkFiles(changes)
                    output.replace(changes.toString())
                    log("Generated files ready for review when you return to the editor.")
                }
                val files = payload.optJSONObject("site")
                if (files != null) {
                    checkFiles(files)
                    entry = payload.getString("start")
                    require(files.has(entry) && !entry.startsWith("_run/") && !entry.startsWith("_tools/"))
                    root = payload.optString("root")
                    site = files.keys().asSequence().associateWith { bytes(files.get(it)) }
                }
                published = true
                watchdog?.let { layout.removeCallbacks(it) }
                result.confirm("ok")
                val request = pendingComponent
                if (request != null && payload.optBoolean("component")) lifecycleScope.launch {
                    val intent = withContext(Dispatchers.IO) {
                        runCatching {
                            val task = requireNotNull(preview.webTask(request))
                            val source = request.getJSONObject("files")
                            changes?.let { for (name in it.keys()) source.put(name, it.get(name)) }
                            checkFiles(source)
                            preview.component(task.getString("entry"), task, source, request.optString("stdin"))
                        }.getOrNull()
                    }
                    if (view === browser) {
                        if (intent != null) launchPreview(intent) else fallback()
                    }
                } else if (files != null) lifecycleScope.launch {
                    val intent = if (preferBrowser) withContext(Dispatchers.IO) {
                        runCatching { preview.site(entry, site) }.getOrNull()
                    } else null
                    if (view !== browser) return@launch
                    if (intent != null) launchPreview(intent)
                    else browser.loadUrl(origin + android.net.Uri.encode(entry, "/"))
                }
            } catch (e: Exception) {
                log(e.message ?: "Invalid output")
                result.cancel()
            }
            return true
        }

        override fun onJsAlert(v: WebView, url: String, message: String, result: JsResult): Boolean {
            log(message); console.visibility = View.VISIBLE; result.confirm()
            return true
        }

        override fun onJsBeforeUnload(v: WebView, url: String, message: String, result: JsResult): Boolean {
            result.confirm()
            return true
        }
    }

    private fun fail(message: String) {
        dispose()
        console.visibility = View.VISIBLE
        log(message)
    }

    private fun dispose() {
        watchdog?.let { layout.removeCallbacks(it) }
        watchdog = null
        val old = view ?: return
        view = null
        layout.removeView(old)
        old.webViewRenderProcess?.terminate()
        old.destroy()
    }

    override fun onDestroy() {
        generation++
        preview.clear()
        dispose()
        super.onDestroy()
    }
}
