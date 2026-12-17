package com.colibry.files.wear

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.provider.Settings
import android.text.Editable
import android.text.TextUtils
import android.text.TextWatcher
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.TextView
import android.widget.Toast
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import org.json.JSONArray

/**
 * A deliberately small Wear OS file manager.
 *
 * It mirrors the Android Files app where a 1.4" screen allows: suite themes,
 * storage header, recent/favourite views, search, document opening and APK
 * installation. No third-party UI or file libraries are used.
 */
class MainActivity : Activity() {
    private enum class SortMode { NAME, DATE, SIZE }
    private enum class ViewMode { BROWSE, RECENT, FAVOURITES }

    private lateinit var preferences: SharedPreferences
    private lateinit var rootLayout: LinearLayout
    private lateinit var pathLabel: TextView
    private lateinit var storageLabel: TextView
    private lateinit var emptyLabel: TextView
    private lateinit var searchRow: LinearLayout
    private lateinit var searchInput: EditText
    private lateinit var listView: ListView
    private lateinit var storageBar: StorageBar
    private lateinit var adapter: FileAdapter
    private lateinit var currentDir: File

    private val favourites = linkedSetOf<String>()
    private val recents = mutableListOf<String>()
    private var showHidden = false
    private var sortMode = SortMode.NAME
    private var viewMode = ViewMode.BROWSE
    private var themeIndex = 0
    private var limitedMode = false
    private var ftpServer: FtpServer? = null
    @Volatile
    private var ftpClient: FtpClient? = null
    private var networkUrl = "ftp://"
    private var networkLabel = ""
    private var remotePath = "/"

    private var searchQuery = ""
    private var searchResults: List<File> = emptyList()
    private var searchGeneration = 0

    private val theme: Ui.WatchTheme get() = Ui.WATCH_THEMES[themeIndex]

    private val installReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != ACTION_INSTALL_RESULT) return
            when (val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
                PackageInstaller.STATUS_SUCCESS -> toast("App installed")
                PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                    @Suppress("DEPRECATION")
                    val confirm = intent.getParcelableExtra(Intent.EXTRA_INTENT) as? Intent
                    if (confirm != null) {
                        try {
                            startActivity(confirm)
                        } catch (_: Exception) {}
                    }
                }
                else -> toast(
                    intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
                        ?: "Install failed ($status)",
                )
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setBackgroundDrawable(ColorDrawable(Color.BLACK))
        preferences = getSharedPreferences("colibry-files", MODE_PRIVATE)
        themeIndex = preferences.getInt(KEY_THEME, 0).coerceIn(0, Ui.WATCH_THEMES.size - 1)
        favourites.addAll(preferences.getStringSet(KEY_FAVOURITES, emptySet()).orEmpty())
        networkUrl = preferences.getString(KEY_NETWORK_URL, "ftp://") ?: "ftp://"
        readRecents()
        adapter = FileAdapter(this)
        adapter.accent = theme.secondary
        currentDir = externalRoot()
        setContentView(buildContent())
        registerInstallReceiver()
        applyTheme()
        if (hasFileAccess()) {
            navigateTo(externalRoot())
        } else {
            limitedMode = true
            navigateTo(appRoot())
            showAccessDialog()
        }
    }

    override fun onResume() {
        super.onResume()
        if (!::adapter.isInitialized) return
        if (hasFileAccess() && limitedMode) {
            limitedMode = false
            navigateTo(externalRoot())
        } else {
            reload()
        }
    }

    override fun onDestroy() {
        ftpServer?.stop()
        ftpServer = null
        disconnectNetwork(quiet = true)
        try {
            unregisterReceiver(installReceiver)
        } catch (_: Exception) {}
        super.onDestroy()
    }

    // ------------------------------------------------------------------ view

    private fun buildContent(): View {
        val density = resources.displayMetrics.density
        fun px(value: Int) = (value * density).toInt()

        rootLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(px(10), px(14), px(10), px(4))
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        pathLabel = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 12f
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.MIDDLE
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        }
        header.addView(pathLabel, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        header.addView(headerAction("⌕") { showSearch() }, LinearLayout.LayoutParams(px(34), px(34)))
        header.addView(headerAction("⋯") { showOverflowMenu() }, LinearLayout.LayoutParams(px(34), px(34)))

        searchRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            visibility = View.GONE
            setPadding(0, px(4), 0, 0)
        }
        searchInput = EditText(this).apply {
            hint = "Search this folder"
            setHintTextColor(Ui.MUTED)
            setTextColor(Color.WHITE)
            textSize = 12f
            setSingleLine()
            setBackgroundColor(Color.TRANSPARENT)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
                override fun afterTextChanged(s: Editable?) {
                    scheduleSearch(s?.toString().orEmpty())
                }
            })
        }
        searchRow.addView(searchInput, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        searchRow.addView(headerAction("×") { hideSearch() }, LinearLayout.LayoutParams(px(34), px(34)))

        storageBar = StorageBar(this)
        storageLabel = TextView(this).apply {
            setTextColor(Ui.MUTED)
            textSize = 9.5f
            maxLines = 1
            setPadding(0, px(3), 0, 0)
            setOnClickListener { if (!hasFileAccess()) requestFileAccess() }
        }
        listView = ListView(this).apply {
            adapter = this@MainActivity.adapter
            divider = null
            dividerHeight = px(3)
            setPadding(0, px(6), 0, px(22))
            clipToPadding = false
            setOnItemClickListener { _, _, position, _ -> openEntry(this@MainActivity.adapter.items[position]) }
            setOnItemLongClickListener { _, _, position, _ ->
                showEntryActions(this@MainActivity.adapter.items[position])
                true
            }
        }
        emptyLabel = TextView(this).apply {
            text = "This folder is empty"
            gravity = Gravity.CENTER
            setTextColor(Ui.MUTED)
            textSize = 11f
            visibility = View.GONE
        }
        rootLayout.addView(header, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        rootLayout.addView(searchRow, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        rootLayout.addView(storageBar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, px(3)).apply { topMargin = px(7) })
        rootLayout.addView(storageLabel)
        rootLayout.addView(listView, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        rootLayout.addView(emptyLabel, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        return rootLayout
    }

    private fun headerAction(label: String, onClick: () -> Unit): TextView = TextView(this).apply {
        text = label
        gravity = Gravity.CENTER
        setTextColor(Color.WHITE)
        textSize = 18f
        setBackgroundResource(R.drawable.row_background)
        isClickable = true
        setOnClickListener { onClick() }
    }

    private fun applyTheme() {
        rootLayout.setBackgroundColor(theme.background)
        storageBar.accent = theme.secondary
        adapter.accent = theme.secondary
        storageBar.invalidate()
        reload()
    }

    // ------------------------------------------------------------- browsing

    private fun navigateTo(directory: File) {
        if (!directory.isDirectory) return
        currentDir = directory
        viewMode = ViewMode.BROWSE
        hideSearch()
        reload()
    }

    private fun recentFiles(): List<File> = recents
        .map(::File)
        .filter { it.exists() }

    private fun favouriteFiles(): List<File> = favourites
        .map(::File)
        .filter { it.exists() }

    private fun reload() {
        val items: List<File> = when {
            searchQuery.isNotEmpty() && viewMode == ViewMode.BROWSE -> searchResults
            searchQuery.isNotEmpty() -> baseItems().filter {
                it.name.contains(searchQuery, ignoreCase = true)
            }
            else -> baseItems()
        }
        val sorted = sort(items)
        adapter.items = sorted
        pathLabel.text = when {
            searchQuery.isNotEmpty() -> "Search · $searchQuery"
            viewMode == ViewMode.RECENT -> "Recent"
            viewMode == ViewMode.FAVOURITES -> "Favourites"
            else -> displayPath(currentDir)
        }
        listView.visibility = if (sorted.isEmpty()) View.GONE else View.VISIBLE
        emptyLabel.visibility = if (sorted.isEmpty()) View.VISIBLE else View.GONE
        emptyLabel.text = when {
            searchQuery.isNotEmpty() -> "No matches"
            viewMode == ViewMode.RECENT -> "Opened files appear here"
            viewMode == ViewMode.FAVOURITES -> "Star files to keep them here"
            else -> "This folder is empty"
        }
        storageLabel.text = if (!hasFileAccess()) {
            "Limited access · tap to allow"
        } else {
            storageSummary(if (viewMode == ViewMode.BROWSE) currentDir else externalRoot())
        }
        storageBar.fraction = storageFraction(if (viewMode == ViewMode.BROWSE) currentDir else externalRoot())
        storageBar.invalidate()
    }

    private fun baseItems(): List<File> = when (viewMode) {
        ViewMode.BROWSE -> currentDir.listFiles()?.filter { showHidden || !it.name.startsWith(".") } ?: emptyList()
        ViewMode.RECENT -> recentFiles()
        ViewMode.FAVOURITES -> favouriteFiles()
    }

    private fun sort(files: List<File>): List<File> = when (sortMode) {
        SortMode.NAME -> files.sortedWith(
            compareBy<File> { !it.isDirectory }.thenBy { it.name.lowercase(Locale.getDefault()) },
        )
        SortMode.DATE -> files.sortedWith(
            compareBy<File> { !it.isDirectory }.thenByDescending { it.lastModified() },
        )
        SortMode.SIZE -> files.sortedWith(
            compareBy<File> { !it.isDirectory }.thenByDescending { if (it.isDirectory) 0L else it.length() },
        )
    }

    private fun displayPath(directory: File): String {
        val root = externalRoot().absolutePath
        val path = directory.absolutePath
        return when {
            path == root -> "Internal storage"
            path.startsWith("$root/") -> "Internal storage/" + path.removePrefix("$root/")
            else -> path
        }
    }

    private fun storageSummary(directory: File): String = try {
        val stat = StatFs(directory.absolutePath)
        "${Ui.formatSize(stat.availableBytes)} free of ${Ui.formatSize(stat.totalBytes)}"
    } catch (_: Exception) {
        ""
    }

    private fun storageFraction(directory: File): Float = try {
        val stat = StatFs(directory.absolutePath)
        if (stat.totalBytes <= 0) 0f else (stat.totalBytes - stat.availableBytes).toFloat() / stat.totalBytes
    } catch (_: Exception) {
        0f
    }

    private fun openEntry(file: File) {
        when {
            file.isDirectory -> navigateTo(file)
            file.extension.equals("apk", ignoreCase = true) -> {
                recordRecent(file)
                installApk(file)
            }
            else -> {
                recordRecent(file)
                openFile(file)
            }
        }
    }

    // --------------------------------------------------------------- search

    private fun showSearch() {
        searchRow.visibility = View.VISIBLE
        searchInput.requestFocus()
    }

    private fun hideSearch() {
        searchInput.setText("")
        searchRow.visibility = View.GONE
        clearSearch()
    }

    private fun clearSearch() {
        searchQuery = ""
        searchResults = emptyList()
        searchGeneration++
    }

    private fun scheduleSearch(raw: String) {
        val query = raw.trim()
        searchQuery = query
        searchGeneration++
        if (query.isEmpty()) {
            searchResults = emptyList()
            reload()
            return
        }
        val generation = searchGeneration
        reload()
        if (viewMode != ViewMode.BROWSE) return
        Thread {
            val results = scan(currentDir, query, MAX_SEARCH_ENTRIES, SEARCH_BUDGET_MS)
            runOnUiThread {
                if (generation == searchGeneration && !isFinishing && !isDestroyed) {
                    searchResults = results
                    reload()
                }
            }
        }.start()
    }

    private fun scan(root: File, query: String, maxEntries: Int, budgetMs: Long): List<File> {
        val results = mutableListOf<File>()
        val deadline = System.currentTimeMillis() + budgetMs
        var visited = 0
        val stack = ArrayDeque<File>()
        stack.add(root)
        while (stack.isNotEmpty() && visited < maxEntries && System.currentTimeMillis() < deadline) {
            val directory = stack.removeLast()
            val children = directory.listFiles() ?: continue
            for (child in children) {
                visited++
                if (child.name.contains(query, ignoreCase = true)) results.add(child)
                if (child.isDirectory && !child.name.startsWith(".")) stack.add(child)
                if (visited >= maxEntries || System.currentTimeMillis() >= deadline) break
            }
        }
        return results.sortedWith(compareBy<File> { !it.isDirectory }.thenBy { it.name.lowercase(Locale.getDefault()) })
    }

    // --------------------------------------------------------------- actions

    private fun showOverflowMenu() {
        val actions = mutableListOf<String>()
        actions.add(if (viewMode == ViewMode.BROWSE) "• Browse" else "Browse")
        actions.add(if (viewMode == ViewMode.RECENT) "• Recent" else "Recent")
        actions.add(if (viewMode == ViewMode.FAVOURITES) "• Favourites" else "Favourites")
        if (!hasFileAccess()) actions.add("Grant file access")
        actions.add("Search")
        actions.add("New folder")
        actions.add(if (ftpServer?.isRunning() == true) "Stop FTP server" else "Start FTP server")
        actions.add("Theme: ${theme.name}")
        actions.add("Sort: ${sortMode.name.lowercase(Locale.getDefault()).replaceFirstChar { it.uppercase() }}")
        actions.add(if (showHidden) "Hide hidden files" else "Show hidden files")
        actions.add("Downloads")
        actions.add("Network location")
        actions.add("Refresh")
        AlertDialog.Builder(this)
            .setItems(actions.toTypedArray()) { _, which ->
                when (val action = actions[which].removePrefix("• ")) {
                    "Browse" -> {
                        viewMode = ViewMode.BROWSE
                        clearSearch()
                        reload()
                    }
                    "Recent" -> {
                        viewMode = ViewMode.RECENT
                        clearSearch()
                        reload()
                    }
                    "Favourites" -> {
                        viewMode = ViewMode.FAVOURITES
                        clearSearch()
                        reload()
                    }
                    "Grant file access" -> requestFileAccess()
                    "Search" -> showSearch()
                    "New folder" -> promptText("New folder", "") { name ->
                        if (name.isEmpty()) return@promptText
                        val target = File(currentDir, name)
                        if (target.exists()) {
                            toast("That name already exists")
                        } else if (target.mkdirs()) {
                            reload()
                        } else {
                            toast("Could not create folder")
                        }
                    }
                    "Start FTP server" -> startFtpServer()
                    "Stop FTP server" -> {
                        ftpServer?.stop()
                        ftpServer = null
                        toast("FTP server stopped")
                    }
                    "Downloads" -> if (hasFileAccess()) {
                        navigateTo(File(externalRoot(), Environment.DIRECTORY_DOWNLOADS))
                    }
                    "Network location" -> showNetworkDialog()
                    "Refresh" -> reload()
                    "Show hidden files", "Hide hidden files" -> {
                        showHidden = !showHidden
                        reload()
                    }
                    else -> when {
                        action.startsWith("Sort:") -> {
                            sortMode = SortMode.entries[(sortMode.ordinal + 1) % SortMode.entries.size]
                            reload()
                        }
                        action.startsWith("Theme:") -> {
                            themeIndex = (themeIndex + 1) % Ui.WATCH_THEMES.size
                            preferences.edit().putInt(KEY_THEME, themeIndex).apply()
                            applyTheme()
                        }
                    }
                }
            }
            .setNegativeButton("Close", null)
            .show()
    }

    private fun showEntryActions(file: File) {
        val actions = mutableListOf<String>()
        when {
            file.isDirectory -> actions.add("Open")
            file.extension.equals("apk", ignoreCase = true) -> actions.add("Install")
            else -> actions.add("Open")
        }
        val favourite = favourites.contains(file.absolutePath)
        actions.add(if (favourite) "Remove from favourites" else "Add to favourites")
        if (!file.isDirectory) actions.add("Share")
        if (ftpClient != null && !file.isDirectory) actions.add("Upload to server")
        actions.add("Rename")
        actions.add("Delete")
        actions.add("Details")
        AlertDialog.Builder(this)
            .setTitle(file.name)
            .setItems(actions.toTypedArray()) { _, which ->
                when (actions[which]) {
                    "Open" -> openEntry(file)
                    "Install" -> installApk(file)
                    "Add to favourites" -> {
                        favourites.add(file.absolutePath)
                        saveFavourites()
                        toast("Added to favourites")
                    }
                    "Remove from favourites" -> {
                        favourites.remove(file.absolutePath)
                        saveFavourites()
                        toast("Removed from favourites")
                    }
                    "Share" -> shareFile(file)
                    "Upload to server" -> uploadToServer(file)
                    "Rename" -> promptText("Rename", file.name) { name ->
                        if (name.isEmpty() || name == file.name) return@promptText
                        val target = File(file.parentFile, name)
                        if (target.exists()) {
                            toast("That name already exists")
                        } else if (file.renameTo(target)) {
                            replaceStoredPath(file.absolutePath, target.absolutePath)
                            reload()
                        } else {
                            toast("Could not rename")
                        }
                    }
                    "Delete" -> confirmDelete(file)
                    "Details" -> showDetails(file)
                }
            }
            .setNegativeButton("Close", null)
            .show()
    }

    private fun promptText(title: String, initial: String, onValue: (String) -> Unit) {
        val input = EditText(this).apply {
            setText(initial)
            setSelection(text.length)
            setSingleLine()
            setTextColor(Color.WHITE)
            setHintTextColor(Ui.MUTED)
            setBackgroundColor(Color.TRANSPARENT)
        }
        AlertDialog.Builder(this)
            .setTitle(title)
            .setView(input)
            .setPositiveButton("Save") { _, _ -> onValue(input.text.toString().trim()) }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun confirmDelete(file: File) {
        AlertDialog.Builder(this)
            .setTitle("Delete ${file.name}?")
            .setMessage(
                if (file.isDirectory) "The folder and everything inside it will be removed."
                else "This cannot be undone.",
            )
            .setPositiveButton("Delete") { _, _ ->
                val deleted = if (file.isDirectory) file.deleteRecursively() else file.delete()
                toast(if (deleted) "Deleted" else "Could not delete")
                if (deleted) {
                    favourites.remove(file.absolutePath)
                    recents.remove(file.absolutePath)
                    saveFavourites()
                    saveRecents()
                }
                reload()
            }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun showDetails(file: File) {
        val modified = SimpleDateFormat("d MMM yyyy, HH:mm", Locale.getDefault()).format(Date(file.lastModified()))
        val size = if (file.isDirectory) "Folder" else Ui.formatSize(file.length())
        AlertDialog.Builder(this)
            .setTitle(file.name)
            .setMessage("Path:\n${file.absolutePath}\n\nSize: $size\nModified: $modified")
            .setPositiveButton("Done", null)
            .show()
    }

    private fun shareFile(file: File) {
        try {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = Ui.mimeOf(file)
                putExtra(Intent.EXTRA_STREAM, contentUri(file))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, "Share"))
        } catch (_: Exception) {
            toast("No app can share this file")
        }
    }

    private fun openFile(file: File) {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(contentUri(file), Ui.mimeOf(file))
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            startActivity(intent)
        } catch (_: ActivityNotFoundException) {
            toast("No app can open ${file.name}")
        } catch (_: Exception) {
            toast("Could not open ${file.name}")
        }
    }

    private fun contentUri(file: File): Uri =
        Uri.parse("content://$packageName.files${file.absolutePath}")

    // ------------------------------------------------------- recent/favourites

    private fun recordRecent(file: File) {
        val path = file.absolutePath
        recents.remove(path)
        recents.add(0, path)
        while (recents.size > MAX_RECENTS) recents.removeAt(recents.lastIndex)
        saveRecents()
    }

    private fun readRecents() {
        recents.clear()
        try {
            val array = JSONArray(preferences.getString(KEY_RECENTS, "[]") ?: "[]")
            for (index in 0 until array.length()) {
                val path = array.optString(index)
                if (path.isNotEmpty()) recents.add(path)
            }
        } catch (_: Exception) {}
    }

    private fun saveRecents() {
        val array = JSONArray()
        recents.forEach { array.put(it) }
        preferences.edit().putString(KEY_RECENTS, array.toString()).apply()
    }

    private fun saveFavourites() {
        preferences.edit().putStringSet(KEY_FAVOURITES, favourites.toSet()).apply()
    }

    private fun replaceStoredPath(oldPath: String, newPath: String) {
        if (favourites.remove(oldPath)) favourites.add(newPath)
        val index = recents.indexOf(oldPath)
        if (index >= 0) recents[index] = newPath
        saveFavourites()
        saveRecents()
    }

    // ----------------------------------------------------------- APK install

    private fun installApk(file: File) {
        if (!packageManager.canRequestPackageInstalls()) {
            AlertDialog.Builder(this)
                .setTitle("Allow app installs?")
                .setMessage("Android needs your permission before Files can install apps on this watch.")
                .setPositiveButton("Settings") { _, _ ->
                    try {
                        startActivity(
                            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")),
                        )
                    } catch (_: Exception) {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
                            )
                        } catch (_: Exception) {
                            toast("Open Settings to allow installs")
                        }
                    }
                }
                .setNegativeButton("Cancel", null)
                .show()
            return
        }
        try {
            val installer = packageManager.packageInstaller
            val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
                setSize(file.length())
            }
            val sessionId = installer.createSession(params)
            installer.openSession(sessionId).use { session ->
                session.openWrite("colibry", 0, file.length()).use { output ->
                    file.inputStream().use { input -> input.copyTo(output) }
                    session.fsync(output)
                }
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
                val pending = PendingIntent.getBroadcast(
                    this,
                    sessionId,
                    Intent(ACTION_INSTALL_RESULT).setPackage(packageName),
                    flags,
                )
                session.commit(pending.intentSender)
            }
        } catch (error: Exception) {
            toast("Could not install: ${error.message}")
        }
    }

    private fun registerInstallReceiver() {
        val filter = IntentFilter(ACTION_INSTALL_RESULT)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(installReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(installReceiver, filter)
        }
    }

    // ------------------------------------------------------------- file access

    private fun hasFileAccess(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
        }

    private fun showAccessDialog() {
        AlertDialog.Builder(this)
            .setTitle("File access")
            .setMessage("Allow Files to browse and manage files on this watch.")
            .setPositiveButton("Allow") { _, _ -> requestFileAccess() }
            .setNegativeButton("Not now", null)
            .setCancelable(false)
            .show()
    }

    private fun requestFileAccess() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                        Uri.parse("package:$packageName"),
                    ),
                )
            } else {
                requestPermissions(arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE), ACCESS_REQUEST)
            }
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
                )
            } catch (_: Exception) {
                toast("Open Settings to grant file access")
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == ACCESS_REQUEST && grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            limitedMode = false
            navigateTo(externalRoot())
        }
    }

    // ------------------------------------------------------------------- FTP

    private fun startFtpServer() {
        ftpServer?.stop()
        val server = FtpServer(currentDir)
        server.start()
        ftpServer = server
        val address = server.address()
        val reachable = !address.contains("127.0.0.1")
        AlertDialog.Builder(this)
            .setTitle("FTP server")
            .setMessage(
                buildString {
                    append("Address:\n$address\n\n")
                    append("User: ${server.username}\n")
                    append("Password: ${server.password}\n\n")
                    append("Folder:\n${displayPath(currentDir)}\n\n")
                    if (reachable) {
                        append("Open it in an FTP client on your phone or computer. ")
                        append("Keep Files open while transferring.")
                    } else {
                        append("Connect the watch to Wi-Fi first, then start the server again.")
                    }
                },
            )
            .setPositiveButton("Hide", null)
            .setNegativeButton("Stop") { _, _ ->
                server.stop()
                ftpServer = null
            }
            .show()
    }

    // ---------------------------------------------------------- network FTP

    private fun showNetworkDialog() {
        val input = EditText(this).apply {
            setText(networkUrl)
            setSelection(text.length)
            setSingleLine()
            hint = "ftp://user:pass@host:21/path"
            setHintTextColor(Ui.MUTED)
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.TRANSPARENT)
        }
        AlertDialog.Builder(this)
            .setTitle("Network location")
            .setView(input)
            .setPositiveButton("Connect") { _, _ -> connectNetwork(input.text.toString().trim()) }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun connectNetwork(raw: String) {
        if (raw.isEmpty()) return
        val url = if (raw.contains("://")) raw else "ftp://$raw"
        val uri = try {
            Uri.parse(url)
        } catch (_: Exception) {
            null
        }
        val host = uri?.host
        if (uri == null || host.isNullOrEmpty() || uri.scheme?.lowercase(Locale.US) != "ftp") {
            toast("Use ftp://user:pass@host:21/path")
            return
        }
        val port = if (uri.port > 0) uri.port else 21
        val userInfo = uri.userInfo.orEmpty()
        val user = userInfo.substringBefore(':').ifEmpty { "anonymous" }
        val password = if (userInfo.contains(':')) userInfo.substringAfter(':') else ""
        val path = uri.path?.takeIf { it.isNotEmpty() } ?: "/"
        networkUrl = raw
        networkLabel = host
        preferences.edit().putString(KEY_NETWORK_URL, raw).apply()
        toast("Connecting…")
        Thread {
            try {
                disconnectNetwork(quiet = true)
                val client = FtpClient(host, port, user, password)
                ftpClient = client
                runOnUiThread {
                    if (!isFinishing && !isDestroyed) showRemoteDirectory(path)
                }
            } catch (error: Exception) {
                runOnUiThread { toast("Connection failed: ${error.message}") }
            }
        }.start()
    }

    private fun showRemoteDirectory(path: String) {
        val client = ftpClient ?: return
        toast("Loading ${path}…")
        Thread {
            val entries = try {
                client.list(path)
            } catch (error: Exception) {
                runOnUiThread { toast("FTP error: ${error.message}") }
                return@Thread
            }
            runOnUiThread {
                if (isFinishing || isDestroyed) return@runOnUiThread
                remotePath = path
                val labels = entries.map {
                    if (it.isDirectory) "${it.name}/" else "${it.name}  ${Ui.formatSize(it.size)}"
                }.toTypedArray()
                val builder = AlertDialog.Builder(this)
                    .setTitle("$networkLabel:$path")
                    .setPositiveButton(if (path == "/") "Disconnect" else "Up") { _, _ ->
                        if (path == "/") disconnectNetwork() else showRemoteDirectory(parentOf(path))
                    }
                    .setNegativeButton("Close", null)
                if (entries.isEmpty()) {
                    builder.setMessage("Empty folder").show()
                } else {
                    builder.setItems(labels) { _, which ->
                        val entry = entries[which]
                        if (entry.isDirectory) showRemoteDirectory(entry.path) else downloadRemote(entry)
                    }.show()
                }
            }
        }.start()
    }

    private fun parentOf(path: String): String {
        val trimmed = path.trimEnd('/')
        val parent = trimmed.substringBeforeLast('/', "")
        return if (parent.isEmpty()) "/" else parent
    }

    private fun downloadRemote(entry: RemoteEntry) {
        val destination = File(
            if (hasFileAccess()) File(externalRoot(), Environment.DIRECTORY_DOWNLOADS) else appRoot(),
            entry.name,
        )
        val progress = AlertDialog.Builder(this)
            .setTitle("Downloading")
            .setMessage(entry.name)
            .setCancelable(false)
            .create()
        progress.show()
        Thread {
            try {
                val client = ftpClient ?: throw IllegalStateException("Not connected")
                client.download(entry.path, destination)
                runOnUiThread {
                    progress.dismiss()
                    showDownloaded(destination)
                }
            } catch (error: Exception) {
                runOnUiThread {
                    progress.dismiss()
                    toast("Download failed: ${error.message}")
                }
            }
        }.start()
    }

    private fun showDownloaded(file: File) {
        val actions = if (file.extension.equals("apk", ignoreCase = true)) {
            arrayOf("Install", "Open", "Done")
        } else {
            arrayOf("Open", "Share", "Done")
        }
        AlertDialog.Builder(this)
            .setTitle("Downloaded")
            .setMessage(file.name)
            .setItems(actions) { _, which ->
                when (actions[which]) {
                    "Install" -> installApk(file)
                    "Open" -> openFile(file)
                    "Share" -> shareFile(file)
                }
            }
            .setNegativeButton("Close", null)
            .show()
    }

    private fun uploadToServer(file: File) {
        val client = ftpClient ?: return
        val target = if (remotePath.endsWith("/")) "$remotePath${file.name}" else "$remotePath/${file.name}"
        toast("Uploading ${file.name}…")
        Thread {
            try {
                client.upload(file, target)
                runOnUiThread { toast("Uploaded to $target") }
            } catch (error: Exception) {
                runOnUiThread { toast("Upload failed: ${error.message}") }
            }
        }.start()
    }

    private fun disconnectNetwork(quiet: Boolean = false) {
        val client = ftpClient
        ftpClient = null
        Thread {
            try {
                client?.close()
            } catch (_: Exception) {}
        }.start()
        if (!quiet) toast("Disconnected")
    }

    // ------------------------------------------------------------- navigation

    @Suppress("OVERRIDE_DEPRECATION")
    override fun onBackPressed() {
        if (searchQuery.isNotEmpty()) {
            hideSearch()
            reload()
            return
        }
        if (viewMode != ViewMode.BROWSE) {
            viewMode = ViewMode.BROWSE
            reload()
            return
        }
        val parent = currentDir.parentFile
        if (parent != null && currentDir != externalRoot() && currentDir != appRoot()) {
            navigateTo(parent)
        } else {
            super.onBackPressed()
        }
    }

    @Suppress("DEPRECATION")
    private fun externalRoot(): File = Environment.getExternalStorageDirectory()

    private fun appRoot(): File = getExternalFilesDir(null) ?: filesDir

    private fun toast(message: String) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
    }

    /** Thin used/total bar matching the storage bar on the Android Files home. */
    private inner class StorageBar(context: Context) : View(context) {
        var accent: Int = Ui.ACCENT
        var fraction: Float = 0f
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)

        override fun onDraw(canvas: Canvas) {
            val radius = height / 2f
            paint.color = Ui.alpha(Color.WHITE, 0x24)
            canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), radius, radius, paint)
            paint.color = accent
            canvas.drawRoundRect(0f, 0f, width * fraction.coerceIn(0f, 1f), height.toFloat(), radius, radius, paint)
        }
    }

    private companion object {
        const val ACTION_INSTALL_RESULT = "com.colibry.files.wear.INSTALL_RESULT"
        const val ACCESS_REQUEST = 9
        const val KEY_THEME = "theme"
        const val KEY_FAVOURITES = "favourites"
        const val KEY_RECENTS = "recents"
        const val KEY_NETWORK_URL = "network-url"
        const val MAX_RECENTS = 30
        const val MAX_SEARCH_ENTRIES = 3000
        const val SEARCH_BUDGET_MS = 4000L
    }
}
