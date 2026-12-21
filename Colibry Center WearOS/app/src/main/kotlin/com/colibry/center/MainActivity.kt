package com.colibry.center

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.text.format.DateUtils
import android.text.format.Formatter
import android.widget.Toast
import com.colibry.wear.InstallReceiver
import com.colibry.wear.WatchPage
import com.colibry.wear.watchBack
import java.util.concurrent.Executors

private const val RESULT = "installResult"

class CenterInstallReceiver : InstallReceiver() {
    override fun finished(context: Context, intent: Intent, success: Boolean) {
        val pending = goAsync()
        val id = intent.getStringExtra(PackageInstaller.EXTRA_PACKAGE_NAME)
        val session = intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -1)
        Thread {
            try {
                val store = Store(context.applicationContext)
                if (success && id != null) store.removeInstalledDownload(id)
                store.prefs.edit().putString(RESULT, "$session:$success").apply()
            } finally { pending.finish() }
        }.start()
    }
}

private typealias Row = Map<*, *>

class MainActivity : Activity(), SharedPreferences.OnSharedPreferenceChangeListener {
    private val store by lazy { Store(applicationContext) }
    private val worker = Executors.newSingleThreadExecutor()
    private var rows = emptyList<Row>()
    private var selected: String? = null
    private var settings = false
    private var themes = false
    private var style = CenterStyle.MIDNIGHT
    private var visiblePage: WatchPage? = null
    private var visibleSection: String? = null
    private var updates = false
    private var busy = false
    private var resumed = false
    private var waiting = false
    @Volatile private var sessionId = -1
    private var requesting = false
    private var error: String? = null
    private val queue = ArrayDeque<Row>()
    @Volatile private var canceled = false
    @Volatile private var submission = 0
    private var pendingUpdates = false

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        watchBack { back() }
        style = CenterStyle.entries.firstOrNull { it.id == store.prefs.getString("theme", null) }
            ?: CenterStyle.MIDNIGHT
        updates = intent.action == "updates"
        store.prefs.registerOnSharedPreferenceChangeListener(this)
        UpdateWorker.schedule(this, store.prefs.getBoolean("daily", true))
        if (store.prefs.getBoolean("daily", true) && !store.prefs.getBoolean("asked", false)) {
            notifications()
        }
        reload(refresh = store.prefs.getLong("checked", 0) == 0L)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == "updates") {
            if (busy || requesting) {
                pendingUpdates = true
                return
            }
            updates = true
            selected = null
            settings = false
            themes = false
            reload()
        }
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        if (!busy && !requesting && !waiting) {
            if (queue.isNotEmpty()) next() else reload()
        }
    }

    override fun onPause() {
        resumed = false
        super.onPause()
    }

    override fun onDestroy() {
        canceled = true
        submission++
        store.prefs.unregisterOnSharedPreferenceChangeListener(this)
        worker.shutdownNow()
        super.onDestroy()
    }

    private fun ui(action: () -> Unit) = runOnUiThread {
        if (!isDestroyed && !isFinishing) action()
    }

    private fun page(title: String) = WatchPage(this, title, style.accent, style.background, style.surface)

    private fun reload(refresh: Boolean = false) {
        if (busy || waiting || requesting) return
        busy = true
        if (refresh || rows.isEmpty()) setContentView(page("Center").apply {
            label(if (refresh) "Checking for updates…" else "Loading…")
            progress(style)
        })
        worker.execute {
            val failure = if (refresh) runCatching { store.refresh() }.exceptionOrNull() else null
            val result = runCatching { (store.snapshot()["apps"] as List<*>).filterIsInstance<Row>() }
            ui {
                busy = false
                rows = result.getOrDefault(rows)
                if (pendingUpdates) {
                    updates = true
                    selected = null
                    settings = false
                    themes = false
                    pendingUpdates = false
                }
                error = (failure ?: result.exceptionOrNull())?.message ?: store.prefs.getString("error", null)
                render()
            }
        }
    }

    private fun render() {
        val row = rows.firstOrNull { it["id"] == selected }
        val available = rows.filter { it["installed"] != null && it["newer"] == true }
            .sortedBy { it["id"] == packageName }
        val section = when {
            themes -> "themes"
            settings -> "settings"
            row != null -> selected
            updates -> "updates"
            else -> "home"
        }
        val position = if (section == visibleSection) visiblePage?.scrollY ?: 0 else 0
        val screen = when {
            themes -> page("Themes").apply {
                for (choice in CenterStyle.entries) {
                    card(style, choice.title, if (choice == style) "Selected" else "Apply",
                        swatch = choice, emphasized = choice == style) {
                        style = choice
                        store.prefs.edit().putString("theme", choice.id).apply()
                        render()
                    }
                }
                action("Back") { back() }
            }
            settings -> page("Settings").apply {
                val daily = store.prefs.getBoolean("daily", true)
                val wifi = store.prefs.getBoolean("wifi", false)
                card(style, "Theme", style.title, swatch = style) { themes = true; render() }
                label("Updates", color = style.accent)
                card(style, "Daily checks", if (daily) "On" else "Off", emphasized = daily) {
                    store.prefs.edit().putBoolean("daily", !daily).apply()
                    UpdateWorker.schedule(this@MainActivity, !daily)
                    if (!daily) notifications()
                    render()
                }
                card(style, "Wi-Fi only", if (wifi) "On" else "Off", emphasized = wifi) {
                    store.prefs.edit().putBoolean("wifi", !wifi).apply()
                    render()
                }
                action("Notifications") { notifications() }
                action("Clear downloads") {
                    if (!busy) {
                        busy = true
                        worker.execute {
                            val result = runCatching { store.clear() }
                            ui {
                                busy = false
                                toast(if (result.isSuccess) "Downloads cleared" else "Could not clear downloads")
                                reload()
                            }
                        }
                    }
                }
                label("Installed APKs are removed automatically.")
                action("Back") { back() }
            }
            row != null -> page(row["name"].toString()).apply {
                label(row["description"].toString())
                row["installed"]?.let { label("Installed · $it") }
                row["version"]?.let {
                    label("Beta $it · ${Formatter.formatShortFileSize(this@MainActivity, row["size"] as Long)}")
                }
                if (row["newer"] == true) {
                    val text = when {
                        row["ready"] == true -> "Install"
                        row["installed"] != null -> "Update"
                        else -> "Download & install"
                    }
                    action(text, true) { start(listOf(row)) }
                }
                if (row["installed"] != null && row["id"] != packageName) {
                    action("Open") {
                        val id = row["id"].toString()
                        try {
                            startActivity(packageManager.getLaunchIntentForPackage(id)
                                ?: Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$id")))
                        } catch (_: Exception) { toast("Unable to open app") }
                    }
                }
                row["blocked"]?.let { label(it.toString()) }
                row["notes"]?.toString()?.takeIf { it.isNotBlank() }?.let {
                    label("What’s new", color = style.accent)
                    label(it.removePrefix("- "))
                }
                action("Back") { back() }
            }
            else -> page(if (updates) "Updates" else "Center").apply {
                val checked = store.prefs.getLong("checked", 0L)
                if (available.isNotEmpty()) {
                    if (updates) action("Update all · ${available.size}", true) { start(available) }
                    else card(style, "Updates", "${available.size} available", emphasized = true) {
                        updates = true
                        render()
                    }
                } else if (checked > 0L && error == null) label("Up to date", 14f, style.accent)
                if (checked > 0L) {
                    val age = DateUtils.getRelativeTimeSpanString(checked, System.currentTimeMillis(), DateUtils.MINUTE_IN_MILLIS)
                    label("Checked $age")
                }
                error?.let { label(it, color = 0xffffb3ac.toInt()) }
                action("Check for updates", available.isEmpty()) { reload(refresh = true) }
                if (!updates) label("Watch apps", color = style.accent)
                for (app in if (updates) available else rows) {
                    val subtitle = when {
                        app["ready"] == true -> "Ready to install"
                        app["newer"] == true && app["installed"] != null -> "Update · ${app["version"]}"
                        app["installed"] != null -> "Installed · ${app["installed"]}"
                        app["blocked"] != null -> "Incompatible"
                        app["version"] != null -> "Get · ${app["version"]}"
                        else -> "Not published"
                    }
                    card(style, app["name"].toString(), subtitle, appId = app["id"].toString(),
                        emphasized = app["newer"] == true) {
                        selected = app["id"].toString()
                        render()
                    }
                }
                if (updates) action("All apps") { back() }
                else action("Settings") { settings = true; render() }
            }
        }
        visibleSection = section
        visiblePage = screen
        setContentView(screen)
        if (position > 0) screen.post { screen.scrollTo(0, position) }
    }

    private fun notifications() {
        try {
            if (Build.VERSION.SDK_INT >= 33 && !store.prefs.getBoolean("asked", false)) {
                store.prefs.edit().putBoolean("asked", true).apply()
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 90)
            } else if (resumed) {
                startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
            }
        } catch (_: Exception) { toast("Manage notifications in Settings") }
    }

    private fun start(items: List<Row>) {
        if (busy || waiting || requesting) return
        queue.clear()
        queue.addAll(items)
        next()
    }

    private fun next() {
        if (!resumed || busy || waiting || requesting) return
        if (queue.isEmpty()) { reload(); return }
        if (!packageManager.canRequestPackageInstalls()) {
            requesting = InstallReceiver.askPermission(this)
            if (!requesting) stop("Enable installs from Center in Settings")
            return
        }
        val app = queue.removeFirst()
        val id = app["id"].toString()
        val code = app["availableCode"] as Long
        val screen = page(app["name"].toString())
        val status = screen.label("Verifying…")
        val bar = screen.progress(style)
        busy = true
        canceled = false
        screen.action("Cancel") { canceled = true; status.text = "Canceling…" }
        setContentView(screen)
        worker.execute {
            try {
                if (app["ready"] != true) {
                    var last = -1L
                    store.download(id, code) { bytes ->
                        check(!canceled) { "Download canceled" }
                        val percent = bytes * 100 / (app["size"] as Long)
                        if (last != percent) {
                            last = percent
                            ui {
                                if (canceled) return@ui
                                bar.isIndeterminate = false
                                bar.progress = percent.toInt()
                                status.text = "Downloading · $percent%"
                            }
                        }
                    }
                }
                check(!canceled) { "Download canceled" }
                val apk = store.verifiedFile(id, code)
                ui {
                    if (canceled) {
                        stop("Installation canceled")
                    } else if (!resumed) {
                        stop("Download ready. Tap Install to continue.")
                    } else {
                        waiting = true
                        val attempt = ++submission
                        sessionId = -1
                        setContentView(page("Install").apply {
                            label("Waiting for the system installer…")
                            action("Return to Center") { stop(null) }
                        })
                        worker.execute {
                            try {
                                InstallReceiver.submit(applicationContext, apk, CenterInstallReceiver::class.java) {
                                    check(submission == attempt) { "Installation canceled" }
                                    sessionId = it
                                }
                            }
                            catch (e: Exception) { ui { if (submission == attempt) stop(e.message) } }
                        }
                    }
                }
            } catch (e: Exception) { ui { stop(e.message) } }
        }
    }

    override fun onSharedPreferenceChanged(prefs: SharedPreferences, key: String?) {
        if (key != RESULT || isDestroyed) return
        if (!waiting) {
            if (!busy && resumed) reload()
            return
        }
        val result = prefs.getString(RESULT, null) ?: return
        if (result.substringBefore(':').toIntOrNull() != sessionId) return
        waiting = false
        busy = false
        if (!result.endsWith(":true")) queue.clear()
        if (resumed) next()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == InstallReceiver.PERMISSION) {
            requesting = false
            if (!packageManager.canRequestPackageInstalls()) stop("Install permission not granted")
            else if (resumed) next()
        }
    }

    private fun stop(message: String?) {
        submission++
        queue.clear()
        waiting = false
        busy = false
        message?.let { toast(it) }
        reload()
    }

    private fun back() {
        when {
            waiting -> { stop(null); return }
            busy -> { canceled = true; return }
            themes -> themes = false
            selected != null -> selected = null
            settings -> settings = false
            updates -> updates = false
            else -> { finish(); return }
        }
        render()
    }

    @Suppress("OVERRIDE_DEPRECATION")
    override fun onBackPressed() = back()

    private fun toast(text: String) = Toast.makeText(this, text, Toast.LENGTH_LONG).show()
}
