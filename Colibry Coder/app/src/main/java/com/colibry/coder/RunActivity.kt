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
    private val colors by lazy {
        RunnerTheme.entries.firstOrNull { it.name == intent.getStringExtra("theme") } ?: RunnerTheme.Midnight
    }
    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
    private lateinit var consoleButton: Button
    private lateinit var emptyLog: TextView
    private lateinit var layout: LinearLayout
    private lateinit var logs: LinearLayout
    private lateinit var console: ScrollView
    private lateinit var bar: LinearLayout
    private lateinit var program: ProgramPanel
    private var terminal = false
    private var terminalEvents = 0
    private var inputOverride: String? = null
    // Keep only the immutable snapshot for this terminal, never a live project VM.
    private var terminalSnapshot: ByteArray? = null
    private var acceptsInput = false
    private var view: WebView? = null
    private var runnerUrl = ""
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
    private var pendingComponent: JSONObject? = null
    private val openPreview = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        preview.clear()
        if (result.resultCode == RESULT_OK) finish() else previewFailed()
    }

    private fun previewFailed() {
        fail("Could not open this project in Colibry Browser. Check the preview files and update Browser, then reload.")
    }

    private fun launchPreview(intent: Intent) {
        try { openPreview.launch(intent) }
        catch (_: RuntimeException) { preview.clear(); previewFailed() }
    }

    private fun jump(file: String, line: Int) {
        if (file !in paths || line <= 0) return
        setResult(RESULT_OK, Intent().putExtra("file", file).putExtra("line", line))
        finish()
    }

    private fun toggleConsole(show: Boolean) {
        console.visibility = if (show) View.VISIBLE else View.GONE
        consoleButton.text = if (show) "Hide logs" else "Console"
        consoleButton.setTextColor(if (show) colors.success else colors.accent)
    }

    private fun clearLogs() {
        logs.removeAllViews()
        logs.addView(emptyLog)
        emptyLog.visibility = View.VISIBLE
        logSize = 0
    }

    private fun log(message: String, file: String = "", line: Int = 0, error: Boolean = false) {
        if (logSize >= 64000 || logs.childCount > 300) return
        val label = message.take(8192)
        logSize += label.length
        emptyLog.visibility = View.GONE
        logs.addView(TextView(this).apply {
            typeface = Typeface.MONOSPACE
            textSize = 13f
            setTextColor(if (error) colors.error else Color.WHITE)
            setLineSpacing(dp(2).toFloat(), 1f)
            setPadding(0,dp(6),0,dp(6))
            text = label
            setTextIsSelectable(true)
            if (line > 0 && file in paths) {
                text = "$file:$line  $label"
                setTextColor(colors.accent)
                setOnClickListener { jump(file, line) }
            }
        })
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setResult(RESULT_OK)
        layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(colors.background)
            insetContent()
        }
        bar = LinearLayout(this).apply {
            setBackgroundColor(colors.surface)
            setPadding(dp(8),dp(7),dp(8),dp(7))
        }
        val regular = colors.font(this)
        fun button(title: String, action: () -> Unit): Button {
            val item = colors.button(this,title,action).apply { typeface = regular }
            bar.addView(item, LinearLayout.LayoutParams(0, -2, 1f).apply { setMargins(dp(3),0,dp(3),0) })
            return item
        }
        button("‹ Editor") { finish() }
        button("Reload") { start() }
        consoleButton = button("Console") { toggleConsole(console.visibility != View.VISIBLE) }
        layout.addView(bar)
        logs = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        emptyLog = TextView(this).apply {
            text = "Console messages will appear here."
            typeface = regular
            setTextColor(colors.muted)
        }
        val logContent = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14),dp(8),dp(14),dp(12))
        }
        val logHeader = LinearLayout(this).apply { gravity = android.view.Gravity.CENTER_VERTICAL }
        logHeader.addView(TextView(this).apply {
            text = "Console"
            typeface = colors.font(context,true)
            textSize = 16f
            setTextColor(colors.accent)
        }, LinearLayout.LayoutParams(0,-2,1f))
        logHeader.addView(colors.button(this,"Clear",::clearLogs).apply { typeface = regular })
        logContent.addView(logHeader)
        logContent.addView(logs)
        console = ScrollView(this).apply {
            setBackgroundColor(colors.surface)
            addView(logContent)
            visibility = View.GONE
        }
        clearLogs()
        layout.addView(console, LinearLayout.LayoutParams(-1, 0, .6f))
        program = ProgramPanel(this, colors, { finish() }, {
            generation++
            dispose()
            program.complete("Stopped", false)
        }, { input ->
            inputOverride = input
            start()
        }, ::jump)
        program.visibility = View.GONE
        layout.addView(program, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(layout)
        onBackPressedDispatcher.addCallback(this) {
            val browser = view
            if (!terminal && browser != null && browser.canGoBack() && browser.url != origin + entry &&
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
        clearLogs()
        val cached = terminalSnapshot
        terminal = cached != null
        terminalEvents = 0
        bar.visibility = if (terminal) View.GONE else View.VISIBLE
        program.visibility = if (terminal) View.VISIBLE else View.GONE
        toggleConsole(false)
        if (cached != null) {
            program.begin(entry, paths, inputOverride.orEmpty(), acceptsInput)
            try { openRunner(cached, entry.substringAfterLast('.').lowercase()) }
            catch (e: Exception) { fail(e.message ?: "Could not restart terminal.") }
            return
        }
        lifecycleScope.launch {
            try {
                val data = withContext(Dispatchers.IO) { AtomicFile(File(cacheDir, "run.json")).readFully() }
                if (current != generation) return@launch
                val request = withContext(Dispatchers.Default) { JSONObject(String(data, Charsets.UTF_8)) }
                if (current != generation) return@launch
                val selected = preview.selectedTask(request)
                val task = preview.webTask(request)
                val files = request.getJSONObject("files")
                paths = files.keys().asSequence().toSet()
                entry = selected.getString("entry")
                require(files.opt(entry) is String) { "Missing source: $entry" }
                val ext = entry.substringAfterLast('.').lowercase()
                // SQL tables and Flutter widgets have their own visual results in Coder.
                val widget = ext == "dart" && (selected.optString("engine") == "flutter" ||
                    files.getString(entry).contains("package:flutter/"))
                terminal = task == null && ext != "sql" && !widget
                if (terminal) {
                    bar.visibility = View.GONE
                    program.visibility = View.VISIBLE
                    val stdin = inputOverride ?: selected.optString("stdin", request.optString("stdin"))
                    acceptsInput = !request.optBoolean("checkTypes") &&
                        ext in setOf("c", "cc", "cpp", "cxx", "py", "java", "kt", "rs", "cs")
                    inputOverride = stdin
                    program.begin(entry, paths, stdin, acceptsInput)
                    terminalSnapshot = data
                }
                if (task != null) {
                    check(preview.available()) { "Install or update Colibry Browser from the same signed suite to preview web projects." }
                }
                if (task != null && !task.has("depends")) {
                    val intent = withContext(Dispatchers.IO) { preview.direct(request) }
                    if (current != generation) return@launch
                    launchPreview(requireNotNull(intent) { "Check the preview root and entry file." })
                    return@launch
                }
                if (task != null && ext !in listOf("html", "htm")) {
                    pendingComponent = request
                    request.put("deferComponent", true)
                }
                val input = if (pendingComponent == null) data else withContext(Dispatchers.Default) {
                    request.toString().toByteArray()
                }
                if (current != generation) return@launch
                openRunner(input, ext)
            } catch (e: Exception) {
                if (current == generation && !isDestroyed) fail(e.message ?: "Could not open snapshot.")
            }
        }
    }

    private fun openRunner(input: ByteArray, ext: String) {
        val browser = WebView(this)
        view = browser
        if (terminal) {
            browser.visibility = View.INVISIBLE
            layout.addView(browser, 1, LinearLayout.LayoutParams(1, 1))
        } else layout.addView(browser, 1, LinearLayout.LayoutParams(-1, 0, 1f))
        browser.offline(editor = false)
        val stdin = inputOverride
        browser.webViewClient = LocalServer(assets, host, false, { path ->
            when {
                path == "_run/input.json" && !published -> input
                path == "_run/terminal.json" && !published && stdin != null ->
                    JSONObject().put("runInput", stdin).toString().toByteArray()
                else -> site[path]
            }
        }) { message -> if (browser === view) fail(message) }
        browser.webChromeClient = chrome(browser)
        runnerUrl = origin + "_run/index.html" + if (terminal) "?terminal=${android.net.Uri.encode(ext)}" else ""
        browser.loadUrl(runnerUrl)
        watchdog = Runnable {
            if (view === browser) fail("Run exceeded two minutes. Stop and try a smaller program.")
        }.also { layout.postDelayed(it, 120_000L) }
    }

    private fun chrome(browser: WebView) = object : WebChromeClient() {
        override fun onConsoleMessage(message: ConsoleMessage): Boolean {
            if (browser !== view || terminal) return true
            val path = android.net.Uri.parse(message.sourceId().orEmpty()).path.orEmpty().removePrefix("/")
            val text = message.message().orEmpty().take(8192)
            val match = diagnostic.matchEntire(text)?.groupValues
            val error = message.messageLevel() == ConsoleMessage.MessageLevel.ERROR
            if (match != null) log(match[3], match[1], match[2].toIntOrNull() ?: 0,error)
            else log(text, root + path, message.lineNumber(),error)
            if (error) toggleConsole(true)
            return true
        }

        // The bootstrap may send bounded display-only messages, followed by
        // one final result. No project reads or edits are available here.
        override fun onJsPrompt(v: WebView, url: String, message: String, defaultValue: String?, result: JsPromptResult): Boolean {
            if (browser !== view || published || url != runnerUrl) {
                result.cancel()
                return true
            }
            if (terminal && message == "coder:terminal" && terminalEvents++ < 1500) {
                val raw = defaultValue.orEmpty()
                if (raw.length <= 400000) runCatching {
                    val event = JSONObject(raw)
                    program.event(event.getString("kind"), event.getString("text"))
                }
                result.confirm("ok")
                return true
            }
            if (message != "coder:result") {
                result.cancel()
                return true
            }
            try {
                val text = defaultValue.orEmpty()
                require(text.length <= 16 * 1024 * 1024)
                val payload = JSONObject(text)
                require(!terminal || !payload.has("site"))
                val changes = payload.optJSONObject("changes")
                if (changes != null && changes.length() > 0) {
                    checkFiles(changes)
                    output.replace(changes.toString())
                    if (!terminal) log("Generated files ready for review when you return to the editor.")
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
                if (terminal) {
                    val failed = payload.optBoolean("failed")
                    val code = (payload.opt("exitCode") as? Number)?.let { " · Exit ${it.toInt()}" }.orEmpty()
                    program.complete((if (failed) "Failed" else "Finished") + code, !failed)
                    // Release the compiler. Reruns only retain the original input bytes.
                    layout.post { if (browser === view) dispose() }
                    return true
                }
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
                        if (intent != null) launchPreview(intent) else previewFailed()
                    }
                } else if (files != null) lifecycleScope.launch {
                    val intent = withContext(Dispatchers.IO) {
                        runCatching { preview.site(entry, site) }.getOrNull()
                    }
                    if (view !== browser) return@launch
                    if (intent != null) launchPreview(intent)
                    else previewFailed()
                }
            } catch (e: Exception) {
                result.cancel()
                layout.post { if (browser === view) fail(e.message ?: "Invalid output") }
            }
            return true
        }

        override fun onJsAlert(v: WebView, url: String, message: String, result: JsResult): Boolean {
            if (terminal) program.event("output", message)
            else { log(message); toggleConsole(true) }
            result.confirm()
            return true
        }

        override fun onJsBeforeUnload(v: WebView, url: String, message: String, result: JsResult): Boolean {
            result.confirm()
            return true
        }
    }

    private fun fail(message: String) {
        dispose()
        if (terminal) {
            program.event("error", message)
            program.complete("Failed", false)
            return
        }
        toggleConsole(true)
        log(message,error=true)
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
