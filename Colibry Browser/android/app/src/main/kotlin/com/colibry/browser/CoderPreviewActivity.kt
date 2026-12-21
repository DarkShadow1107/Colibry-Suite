package com.colibry.browser

import android.app.Activity
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.window.OnBackInvokedDispatcher
import org.mozilla.geckoview.AllowOrDeny
import org.mozilla.geckoview.GeckoResult
import org.mozilla.geckoview.GeckoRuntime
import org.mozilla.geckoview.GeckoSession
import org.mozilla.geckoview.GeckoSessionSettings
import org.mozilla.geckoview.GeckoView
import org.mozilla.geckoview.SlowScriptResponse
import java.util.UUID

/** Separate from normal tabs, the Flutter history store, PageReader and downloads. */
class CoderPreviewActivity : Activity() {
    private val coder = "com.colibry.coder"
    private var server: PreviewServer? = null
    private var session: GeckoSession? = null
    private var gecko: GeckoView? = null
    private var canGoBack = false
    private var loaded = false
    private var closed = false
    private lateinit var console: ScrollView
    private lateinit var output: TextView
    private lateinit var label: TextView

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val source = intent.data
        val entry = intent.getStringExtra("entry")
        if (Build.VERSION.SDK_INT < 31 || callingPackage != coder ||
            packageManager.checkSignatures(packageName, coder) != PackageManager.SIGNATURE_MATCH ||
            intent.action != "com.colibry.browser.CODER_PREVIEW" || source?.scheme != "content" ||
            source.authority != "com.colibry.coder.preview" || entry.isNullOrBlank()) {
            finish()
            return
        }
        // Stop and system dismissal are intentional, including during first paint.
        // Only a startup failure should ask Coder to try a different renderer.
        setResult(RESULT_OK)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(0xff141320.toInt())
            setOnApplyWindowInsetsListener { v, insets ->
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout() or WindowInsets.Type.ime())
                v.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                WindowInsets.CONSUMED
            }
        }
        label = TextView(this).apply {
            text = "Colibry Browser · Private preview"
            setTextColor(0xffd5c3ff.toInt())
            setPadding(24, 12, 24, 8)
            maxLines = 1
        }
        layout.addView(label)
        val bar = LinearLayout(this)
        fun action(title: String, click: () -> Unit) {
            bar.addView(Button(this).apply {
                text = title
                isAllCaps = false
                setOnClickListener { click() }
            }, LinearLayout.LayoutParams(0, -2, 1f))
        }
        action("Stop") { finish() }
        action("Reload") { output.text = ""; session?.reload() }
        action("Console") { console.visibility = if (console.visibility == View.VISIBLE) View.GONE else View.VISIBLE }
        layout.addView(bar)
        output = TextView(this).apply {
            typeface = Typeface.MONOSPACE
            setTextColor(Color.WHITE)
            setPadding(18, 12, 18, 12)
            setTextIsSelectable(true)
        }
        console = ScrollView(this).apply { addView(output); visibility = View.GONE }
        layout.addView(console, LinearLayout.LayoutParams(-1, 0, .6f))
        setContentView(layout)
        if (Build.VERSION.SDK_INT >= 33) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) { back() }
        }
        Thread({
            val site = runCatching {
                val script = assets.open("coder-console.js").use { it.readBytes() }
                requireNotNull(contentResolver.openInputStream(source)).use { input ->
                    PreviewServer(input, script) { line -> runOnUiThread { log(line) } }
                }
            }.getOrNull()
            runOnUiThread {
                if (closed || isFinishing) site?.close()
                else if (site == null) unavailable()
                else {
                    server = site
                    try { display(layout, site, entry) } catch (_: Exception) { unavailable() }
                }
            }
        }, "Open Coder preview").start()
    }

    private fun display(layout: LinearLayout, site: PreviewServer, entry: String) {
        val url = site.start(entry)
        val runtime = GeckoRuntime.getDefault(this)
        val tab = GeckoSession(GeckoSessionSettings.Builder()
            .usePrivateMode(true).contextId(UUID.randomUUID().toString()).allowJavascript(true).build())
        session = tab
        tab.navigationDelegate = object : GeckoSession.NavigationDelegate {
            override fun onLoadRequest(session: GeckoSession, request: GeckoSession.NavigationDelegate.LoadRequest): GeckoResult<AllowOrDeny> {
                val uri = Uri.parse(request.uri)
                val local = uri.scheme == "http" && uri.encodedAuthority == site.authority
                return GeckoResult.fromValue(if (local) AllowOrDeny.ALLOW else AllowOrDeny.DENY)
            }

            override fun onSubframeLoadRequest(session: GeckoSession, request: GeckoSession.NavigationDelegate.LoadRequest) =
                GeckoResult.fromValue(AllowOrDeny.DENY)

            override fun onCanGoBack(session: GeckoSession, canGoBack: Boolean) {
                this@CoderPreviewActivity.canGoBack = canGoBack
            }

            override fun onNewSession(session: GeckoSession, uri: String) = GeckoResult<GeckoSession>().apply { complete(null) }

            override fun onLoadError(session: GeckoSession, uri: String?, error: org.mozilla.geckoview.WebRequestError): GeckoResult<String> {
                if (!loaded && !closed && !isFinishing) unavailable() else log("error · Unable to open this local page.")
                return GeckoResult<String>().apply { complete(null) }
            }
        }
        // Gecko's default permission callbacks reject access. Never reuse the browser's saved grants.
        tab.permissionDelegate = object : GeckoSession.PermissionDelegate {
            override fun onContentPermissionRequest(session: GeckoSession, perm: GeckoSession.PermissionDelegate.ContentPermission) =
                GeckoResult.fromValue(GeckoSession.PermissionDelegate.ContentPermission.VALUE_DENY)
        }
        tab.contentDelegate = object : GeckoSession.ContentDelegate {
            override fun onSlowScript(session: GeckoSession, scriptFileName: String) = GeckoResult.fromValue(SlowScriptResponse.STOP)
            override fun onCrash(session: GeckoSession) { finish() }
            override fun onKill(session: GeckoSession) { finish() }
        }
        tab.progressDelegate = object : GeckoSession.ProgressDelegate {
            override fun onPageStart(session: GeckoSession, url: String) {
                label.text = "Colibry Browser · Private  ${Uri.parse(url).path.orEmpty()}"
            }
            override fun onPageStop(session: GeckoSession, success: Boolean) {
                if (success) loaded = true
            }
        }
        val view = GeckoView(this)
        gecko = view
        layout.addView(view, 2, LinearLayout.LayoutParams(-1, 0, 1f))
        view.setSession(tab)
        tab.open(runtime)
        tab.load(GeckoSession.Loader().uri(url).flags(GeckoSession.LOAD_FLAGS_BYPASS_PROXY or GeckoSession.LOAD_FLAGS_BYPASS_CACHE))
    }

    private fun log(line: String) {
        if (closed || output.length() >= 64000) return
        output.append("$line\n")
        if (line.startsWith("error")) console.visibility = View.VISIBLE
    }

    private fun back() {
        if (canGoBack) session?.goBack() else finish()
    }

    @Deprecated("For Android 12")
    override fun onBackPressed() = back()

    private fun unavailable() {
        setResult(RESULT_CANCELED)
        finish()
    }

    private fun closePreview() {
        if (closed) return
        closed = true
        server?.close()
        runCatching { gecko?.releaseSession() }
        runCatching { session?.close() }
    }

    override fun onStop() {
        closePreview()
        if (!isFinishing) finish()
        super.onStop()
    }

    override fun onDestroy() {
        closePreview()
        super.onDestroy()
    }
}
