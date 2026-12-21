package com.colibry.files.wear

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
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
import android.text.InputType
import android.text.TextUtils
import android.text.TextWatcher
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.ArrayAdapter
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.TextView
import android.widget.Toast
import com.colibry.wear.InstallReceiver
import com.colibry.wear.WatchPage
import com.colibry.wear.watchBack
import java.io.File
import java.net.URI
import java.util.concurrent.Executors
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
    private var networkUrl = ""
    private var networkLabel = ""
    private var remotePath = "/"
    private enum class Screen { HOME, CONNECT, REMOTE, APK, LOCAL, TRANSFER, ERROR }
    private var screen = Screen.HOME
    private lateinit var pages: FrameLayout
    private val transfers = Executors.newSingleThreadExecutor()
    @Volatile private var connection = 0
    private var afterPermission: (() -> Unit)? = null
    private var remoteEntries = emptyList<RemoteEntry>()
    private var apksOnly = false
    private var remotePosition = 0

    private var searchQuery = ""
    private var searchResults: List<File> = emptyList()
    private var searching = false
    @Volatile private var searchGeneration = 0
    private val searches = Executors.newSingleThreadScheduledExecutor()
    private var pendingSearch: java.util.concurrent.ScheduledFuture<*>? = null

    private val theme: Ui.WatchTheme get() = Ui.WATCH_THEMES[themeIndex]

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setBackgroundDrawable(ColorDrawable(Color.BLACK))
        preferences = getSharedPreferences("colibry-files", MODE_PRIVATE)
        themeIndex = preferences.getInt(KEY_THEME, 0).coerceIn(0, Ui.WATCH_THEMES.size - 1)
        favourites.addAll(preferences.getStringSet(KEY_FAVOURITES, emptySet()).orEmpty())
        // Earlier versions stored a full URL, including credentials.
        val saved = preferences.getString(KEY_NETWORK_URL, "").orEmpty()
        networkUrl = saved.takeUnless { '@' in it }.orEmpty()
        if (saved != networkUrl) preferences.edit().remove(KEY_NETWORK_URL).apply()
        readRecents()
        adapter = FileAdapter(this)
        adapter.accent = theme.secondary
        limitedMode = !hasFileAccess()
        currentDir = if (limitedMode) appRoot() else externalRoot()
        pages = FrameLayout(this)
        setContentView(pages)
        watchBack { back() }
        home()
    }

    override fun onResume() {
        super.onResume()
        if (screen != Screen.LOCAL) return
        if (hasFileAccess() && limitedMode) {
            limitedMode = false
            navigateTo(externalRoot())
        } else {
            reload()
        }
    }

    override fun onDestroy() {
        searchGeneration++
        searches.shutdownNow()
        ftpServer?.stop()
        ftpServer = null
        disconnectNetwork(quiet = true)
        transfers.shutdownNow()
        super.onDestroy()
    }

    // ------------------------------------------------------------------ view

    private fun show(next: Screen, view: View) {
        if (screen == Screen.LOCAL && next != Screen.LOCAL) clearSearch()
        if (screen == Screen.CONNECT && next != Screen.CONNECT) {
            getSystemService(InputMethodManager::class.java).hideSoftInputFromWindow(pages.windowToken, 0)
        }
        screen = next
        pages.removeAllViews()
        pages.addView(view)
    }

    private fun home() {
        show(Screen.HOME, WatchPage(this, "Files", theme.secondary).apply {
            if (ftpClient != null) {
                action("Browse FTP\n$networkLabel", true) { showRemoteDirectory(remotePath) }
                action("Disconnect") { disconnectNetwork(); home() }
            } else {
                action("Connect to FTP", true) { showNetworkDialog() }
                if (networkUrl.isNotEmpty()) label(networkUrl.removePrefix("ftp://"))
            }
            action("Downloads") { local(downloads()) }
            if (hasFileAccess()) action("Private downloads") { local(appRoot()) }
            action("Watch storage") { local(if (hasFileAccess()) externalRoot() else appRoot()) }
        })
    }

    private fun downloads() = if (hasFileAccess()) {
        File(externalRoot(), Environment.DIRECTORY_DOWNLOADS).apply { mkdirs() }
    } else appRoot()

    private fun local(folder: File) {
        if (!::rootLayout.isInitialized) buildContent()
        limitedMode = !hasFileAccess()
        show(Screen.LOCAL, rootLayout)
        navigateTo(folder)
        applyTheme()
    }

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
        minHeight = Ui.dp(this@MainActivity, 44)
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
            searching -> "Searching…"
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
        searching = false
        pendingSearch?.cancel(false)
        searchQuery = ""
        searchResults = emptyList()
        searchGeneration++
    }

    private fun scheduleSearch(raw: String) {
        pendingSearch?.cancel(false)
        val query = raw.trim()
        searching = query.isNotEmpty() && viewMode == ViewMode.BROWSE
        searchQuery = query
        searchGeneration++
        if (query.isEmpty()) {
            searchResults = emptyList()
            reload()
            return
        }
        val generation = searchGeneration
        searchResults = emptyList()
        reload()
        if (viewMode != ViewMode.BROWSE) return
        val folder = currentDir
        val hidden = showHidden
        pendingSearch = searches.schedule({
            val results = scan(folder, query, generation, hidden)
            runOnUiThread {
                if (generation == searchGeneration && !isFinishing && !isDestroyed) {
                    searching = false
                    searchResults = results
                    reload()
                }
            }
        }, 180, java.util.concurrent.TimeUnit.MILLISECONDS)
    }

    private fun scan(root: File, query: String, generation: Int, hidden: Boolean): List<File> {
        val results = mutableListOf<File>()
        val deadline = android.os.SystemClock.elapsedRealtime() + SEARCH_BUDGET_MS
        var visited = 0
        val stack = ArrayDeque<File>()
        stack.add(root)
        while (stack.isNotEmpty() && visited < MAX_SEARCH_ENTRIES && android.os.SystemClock.elapsedRealtime() < deadline) {
            val directory = stack.removeLast()
            val children = directory.listFiles() ?: continue
            for (child in children) {
                if (generation != searchGeneration) return emptyList()
                if (visited++ >= MAX_SEARCH_ENTRIES) break
                if (!hidden && child.name.startsWith(".")) continue
                if (child.name.contains(query, ignoreCase = true)) results.add(child)
                if (child.isDirectory) stack.add(child)
            }
        }
        return results
    }

    // --------------------------------------------------------------- actions

    private fun showOverflowMenu() {
        val actions = mutableListOf<String>()
        actions.add("FTP home")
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
        actions.add("Refresh")
        AlertDialog.Builder(this)
            .setItems(actions.toTypedArray()) { _, which ->
                when (val action = actions[which].removePrefix("• ")) {
                    "FTP home" -> home()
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
                    "Downloads" -> navigateTo(downloads())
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
        Uri.Builder().scheme("content").authority("$packageName.files").path(file.absolutePath).build()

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

    private fun withInstallPermission(action: () -> Unit) {
        if (packageManager.canRequestPackageInstalls()) return action()
        AlertDialog.Builder(this)
            .setTitle("Allow app installs?")
            .setMessage("Allow Files to install apps in Settings, then return to continue.")
            .setPositiveButton("Settings") { _, _ ->
                if (InstallReceiver.askPermission(this)) afterPermission = action
                else toast("Install settings are unavailable on this watch")
            }
            .setNegativeButton("Cancel", null)
            .show()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == InstallReceiver.PERMISSION) {
            val resume = afterPermission
            afterPermission = null
            if (packageManager.canRequestPackageInstalls()) resume?.invoke()
            else toast("Install permission not granted")
        }
    }

    private fun installApk(file: File) = withInstallPermission {
        toast("Preparing installer…")
        transfers.execute {
            try { InstallReceiver.submit(applicationContext, file) }
            catch (e: Exception) { runOnUiThread { toast("Could not install: ${e.message}") } }
        }
    }

    // ------------------------------------------------------------- file access

    private fun hasFileAccess(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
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

    private fun showNetworkDialog(addressText: String = networkUrl, userText: String? = null) {
        val page = WatchPage(this, "Connect to FTP", theme.secondary)
        val saved = runCatching { URI(addressText) }.getOrNull()
        fun field(title: String, example: String, kind: Int, initial: String = ""): EditText {
            val label = page.label(title, color = theme.secondary)
            return EditText(this).apply {
                id = View.generateViewId()
                label.labelFor = id
                hint = example
                inputType = kind
                setSingleLine()
                imeOptions = EditorInfo.IME_ACTION_NEXT or EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING
                isSaveEnabled = false
                setText(initial)
                setSelection(length())
                gravity = Gravity.CENTER
                setHintTextColor(Ui.MUTED)
                setTextColor(Color.WHITE)
                textSize = 14f
                minHeight = Ui.dp(this@MainActivity, 48)
                page.add(this)
            }
        }
        val plain = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS
        val address = field("Server or FTP URL", "192.168.1.20", plain or InputType.TYPE_TEXT_VARIATION_URI, saved?.host.orEmpty())
        val port = field("Port", "21", InputType.TYPE_CLASS_NUMBER, saved?.port?.takeIf { it > 0 && it != 21 }?.toString().orEmpty())
        val folder = field("Start folder", "/", plain, saved?.path?.takeUnless { it == "/" }.orEmpty())
        val user = field("Username", "Anonymous", plain, userText ?: preferences.getString("ftpUser", "").orEmpty())
        val password = field("Password", "Optional", InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD)
        password.imeOptions = EditorInfo.IME_ACTION_GO or EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING
        val fields = listOf(address, port, folder, user, password)
        fields.zipWithNext().forEach { (current, next) -> current.nextFocusForwardId = next.id }
        fun submit() {
            if (screen != Screen.CONNECT) return
            fun invalid(field: EditText, message: String) {
                field.requestFocus()
                field.error = message
            }
            val raw = address.text.toString().trim()
            val url = if (raw.contains("://")) raw else "ftp://$raw"
            val uri = runCatching { URI(url.replace(" ", "%20")) }.getOrNull()
            val host = uri?.host
            if (uri == null || host.isNullOrBlank() || !uri.scheme.equals("ftp", true) ||
                uri.query != null || uri.fragment != null || uri.rawAuthority.endsWith(':')) {
                return invalid(address, "Enter a host or ftp:// address")
            }
            val number = if (uri.port != -1) uri.port else port.text.toString().trim().ifEmpty { "21" }.toIntOrNull()
            if (number == null || number !in 1..65535) {
                return invalid(if (uri.port == -1) port else address, "Port must be 1–65535")
            }
            val info = uri.userInfo
            val username = info?.substringBefore(':') ?: user.text.toString().trim()
            val secret = info?.substringAfter(':', password.text.toString()) ?: password.text.toString()
            val path = "/" + uri.path.orEmpty().ifEmpty { folder.text.toString().trim() }.trim('/')
            if (listOf(path, username, secret).any { value -> value.any { it.isISOControl() } }) {
                return invalid(address, "Remove control characters from the connection details")
            }
            val safeUrl = runCatching { URI("ftp", null, host, number, path, null, null).toASCIIString() }.getOrNull()
                ?: return invalid(address, "Check server and folder")
            password.setText("")
            connectNetwork(host, number, path, username, secret, safeUrl)
        }
        password.setOnEditorActionListener { _, action, _ ->
            if (action == EditorInfo.IME_ACTION_GO || action == EditorInfo.IME_ACTION_DONE) {
                submit()
                true
            } else false
        }
        page.action("Connect", true) { submit() }
        page.label("Plain FTP · Use trusted Wi-Fi. Passwords are not saved.")
        if (networkUrl.isNotEmpty()) page.action("Forget server") {
            preferences.edit().remove(KEY_NETWORK_URL).remove("ftpUser").apply()
            networkUrl = ""
            showNetworkDialog()
        }
        page.action("Back") { home() }
        show(Screen.CONNECT, page)
    }

    private fun connectNetwork(host: String, port: Int, path: String, user: String, password: String, safeUrl: String) {
        val generation = ++connection
        transferPage("Connecting", host)
        transfers.execute {
            try {
                val client = FtpClient(host, port, user.ifBlank { "anonymous" }, password)
                runOnUiThread {
                    if (generation != connection || isFinishing || isDestroyed) {
                        Thread { client.close() }.start()
                        return@runOnUiThread
                    }
                    ftpClient = client
                    networkUrl = safeUrl
                    networkLabel = host
                    preferences.edit().putString(KEY_NETWORK_URL, safeUrl).putString("ftpUser", user).apply()
                    showRemoteDirectory(path)
                }
            } catch (error: Exception) {
                networkError(generation, error, safeUrl, user)
            }
        }
    }

    private fun transferPage(title: String, detail: String): TextView {
        val page = WatchPage(this, title, theme.secondary)
        page.label(detail)
        val progress = page.label("Please wait…")
        page.action("Cancel") { disconnectNetwork(quiet = true); home() }
        show(Screen.TRANSFER, page)
        return progress
    }

    private fun networkError(
        generation: Int,
        error: Exception,
        address: String = networkUrl,
        username: String? = null,
    ) = runOnUiThread {
        if (generation == connection && !isFinishing && !isDestroyed) {
            disconnectNetwork(quiet = true)
            show(Screen.ERROR, WatchPage(this, "FTP error", theme.secondary).apply {
                label(error.message ?: "Connection lost")
                action("Reconnect", true) { showNetworkDialog(address, username) }
                action("FTP home") { home() }
            })
        }
    }

    private fun showRemoteDirectory(path: String) {
        val client = ftpClient ?: return
        val generation = connection
        transferPage("Loading", path)
        transfers.execute {
            val entries = try {
                client.list(path)
            } catch (error: Exception) {
                networkError(generation, error)
                return@execute
            }
            runOnUiThread {
                if (generation != connection || isFinishing || isDestroyed) return@runOnUiThread
                if (remotePath != path) remotePosition = 0
                remotePath = path
                remoteEntries = entries
                remoteBrowser()
            }
        }
    }

    private fun remoteBrowser() {
        val entries = if (apksOnly) remoteEntries.filter { it.isDirectory || it.name.endsWith(".apk", true) }
            else remoteEntries
        val labels = entries.map {
            when {
                it.isDirectory -> "${it.name}/"
                it.name.endsWith(".apk", true) -> "${it.name}\nAPK · ${remoteSize(it)}"
                else -> "${it.name}\n${remoteSize(it)}"
            }
        }
        val list = ListView(this).apply {
            fun px(n: Int) = Ui.dp(this@MainActivity, n)
            setBackgroundColor(this@MainActivity.theme.background)
            setPadding(px(14), px(22), px(14), px(42))
            clipToPadding = false
            divider = null
            dividerHeight = px(4)
            addHeaderView(TextView(this@MainActivity).apply {
                text = "$networkLabel\n$remotePath"
                gravity = Gravity.CENTER
                textSize = 12f
                setTextColor(this@MainActivity.theme.secondary)
            }, null, false)
            addHeaderView(headerAction(if (apksOnly) "Show all files" else "APKs only") {
                apksOnly = !apksOnly
                remotePosition = 0
                remoteBrowser()
            }, null, false)
            if (remotePath != "/") addHeaderView(headerAction("↑ Up") { back() }, null, false)
            if (entries.isEmpty()) addFooterView(TextView(this@MainActivity).apply {
                text = if (apksOnly) "No APKs here" else "Empty folder"
                gravity = Gravity.CENTER
                minHeight = px(44)
            }, null, false)
            addFooterView(headerAction("Refresh") { showRemoteDirectory(remotePath) }, null, false)
            addFooterView(headerAction("FTP home") { home() }, null, false)
            adapter = object : ArrayAdapter<String>(this@MainActivity, android.R.layout.simple_list_item_1, labels) {
                override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
                    val view = super.getView(position, convertView, parent) as TextView
                    return view.apply {
                        setSingleLine(false)
                        maxLines = 4
                        ellipsize = TextUtils.TruncateAt.END
                        minHeight = px(48)
                        textSize = 13f
                        gravity = Gravity.CENTER
                        setPadding(px(8), px(7), px(8), px(7))
                        setBackgroundResource(R.drawable.row_background)
                        setTextColor(if (entries[position].isDirectory) this@MainActivity.theme.secondary else Color.WHITE)
                    }
                }
            }
            setOnItemClickListener { _, _, index, _ ->
                val entry = entries.getOrNull(index - headerViewsCount) ?: return@setOnItemClickListener
                remotePosition = firstVisiblePosition
                when {
                    entry.isDirectory -> showRemoteDirectory(entry.path)
                    entry.name.endsWith(".apk", true) -> apkActions(entry)
                    else -> downloadRemote(entry)
                }
            }
            if (remotePosition in 1 until count) setSelection(remotePosition)
        }
        show(Screen.REMOTE, list)
    }

    private fun remoteSize(entry: RemoteEntry) =
        if (entry.size > 0) Ui.formatSize(entry.size) else "Size unknown"

    private fun apkActions(entry: RemoteEntry) {
        show(Screen.APK, WatchPage(this, "APK", theme.secondary).apply {
            label(entry.name, 14f, Color.WHITE)
            label("$networkLabel · ${remoteSize(entry)}")
            action("Install", true) { withInstallPermission { downloadRemote(entry, install = true) } }
            action("Save to downloads") { downloadRemote(entry) }
            action("Back") { remoteBrowser() }
        })
    }

    private fun parentOf(path: String): String {
        val trimmed = path.trimEnd('/')
        val parent = trimmed.substringBeforeLast('/', "")
        return if (parent.isEmpty()) "/" else parent
    }

    private fun downloadRemote(entry: RemoteEntry, install: Boolean = false) {
        val client = ftpClient ?: return
        val generation = connection
        val folder = if (install) cacheDir else downloads()
        // The installer stages its own copy while the FTP download still exists.
        val budget = (folder.usableSpace - 4L * 1024 * 1024) / (if (install) 2 else 1)
        if (entry.size > budget) {
            toast("Not enough free storage on the watch")
            return
        }
        val progress = transferPage(if (install) "Getting APK" else "Downloading", entry.name)
        transfers.execute {
            var transferred = false
            try {
                val temp = File.createTempFile("ftp-", ".part", folder)
                try {
                    var last = 0L
                    client.download(entry.path, temp) { bytes ->
                        check(generation == connection) { "Canceled" }
                        check(bytes <= budget) { "Not enough free storage" }
                        check(entry.size <= 0 || bytes <= entry.size) { "Remote file changed. Refresh the folder." }
                        if (bytes - last >= 262144 || bytes == entry.size) {
                            last = bytes
                            val text = if (entry.size > 0) "${bytes * 100 / entry.size}% · ${Ui.formatSize(bytes)}"
                                else Ui.formatSize(bytes)
                            runOnUiThread {
                                if (generation == connection && !isDestroyed) progress.text = text
                            }
                        }
                    }
                    transferred = true
                    check(generation == connection) { "Canceled" }
                    check(entry.size <= 0 || temp.length() == entry.size) { "Incomplete download" }
                    val saved = if (install) {
                        runOnUiThread { progress.text = "Preparing installer…" }
                        InstallReceiver.submit(applicationContext, temp) {
                            check(generation == connection) { "Canceled" }
                        }
                        null
                    } else {
                        val file = File(folder, entry.name)
                        check(file.canonicalFile.parentFile == folder.canonicalFile) { "Invalid filename" }
                        val target = generateSequence(0) { it + 1 }.map { n ->
                            if (n == 0) file else File(folder, "$n-${entry.name}")
                        }.first { !it.exists() }
                        java.nio.file.Files.move(temp.toPath(), target.toPath())
                        target
                    }
                    runOnUiThread {
                        if (generation != connection || isDestroyed || isFinishing) return@runOnUiThread
                        remoteBrowser()
                        if (saved != null) showDownloaded(saved)
                    }
                } finally {
                    temp.delete()
                }
            } catch (error: Exception) {
                if (!transferred) networkError(generation, error)
                else runOnUiThread {
                    if (generation != connection || isDestroyed || isFinishing) return@runOnUiThread
                    if (install) apkActions(entry) else remoteBrowser()
                    toast(error.message ?: "Could not use the download")
                }
            }
        }
    }

    private fun showDownloaded(file: File) {
        val actions = if (file.extension.equals("apk", ignoreCase = true)) {
            arrayOf("Install", "Open", "Done")
        } else {
            arrayOf("Open", "Share", "Done")
        }
        AlertDialog.Builder(this)
            .setTitle("Saved: ${file.name}")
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
        transfers.execute {
            try {
                client.upload(file, target)
                runOnUiThread { toast("Uploaded to $target") }
            } catch (error: Exception) {
                runOnUiThread { toast("Upload failed: ${error.message}") }
            }
        }
    }

    private fun disconnectNetwork(quiet: Boolean = false) {
        connection++
        remoteEntries = emptyList()
        remotePosition = 0
        apksOnly = false
        val client = ftpClient
        ftpClient = null
        if (client != null) Thread { runCatching { client.close() } }.start()
        if (!quiet) toast("Disconnected")
    }

    // ------------------------------------------------------------- navigation

    @Suppress("OVERRIDE_DEPRECATION")
    override fun onBackPressed() = back()

    private fun back() {
        when (screen) {
            Screen.HOME -> { finish(); return }
            Screen.CONNECT, Screen.ERROR -> { home(); return }
            Screen.APK -> { remoteBrowser(); return }
            Screen.TRANSFER -> { disconnectNetwork(quiet = true); home(); return }
            Screen.REMOTE -> {
                if (remotePath == "/") home() else showRemoteDirectory(parentOf(remotePath))
                return
            }
            Screen.LOCAL -> Unit
        }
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
            home()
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
