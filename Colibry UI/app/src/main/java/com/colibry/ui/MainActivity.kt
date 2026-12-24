package com.colibry.ui

import android.app.WallpaperManager
import android.app.role.RoleManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.LauncherActivityInfo
import android.content.pm.LauncherApps
import android.content.res.Configuration
import android.graphics.Rect
import android.net.Uri
import android.os.Bundle
import android.os.Process
import android.provider.Settings
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Apps
import androidx.compose.material.icons.rounded.Bluetooth
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.ColorLens
import androidx.compose.material.icons.rounded.DoNotDisturbOn
import androidx.compose.material.icons.rounded.FlashlightOn
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.StarBorder
import androidx.compose.material.icons.rounded.Widgets
import androidx.compose.material.icons.rounded.Wifi
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ElevatedButton
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.core.graphics.drawable.toBitmap
import androidx.core.view.WindowCompat
import kotlinx.coroutines.delay
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import androidx.lifecycle.lifecycleScope
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.ceil

private enum class Page { HOME, APPS, SETTINGS, APPEARANCE, ICONS, SYSTEM }

private data class Launchable(
    val activity: LauncherActivityInfo,
    val component: ComponentName,
    val label: String,
) {
    val key: String get() = component.flattenToShortString()
}

class MainActivity : ComponentActivity() {
    private val prefs by lazy { getSharedPreferences("launcher", MODE_PRIVATE) }
    private var page by mutableStateOf(Page.HOME)
    private var apps by mutableStateOf<List<Launchable>>(emptyList())
    private var favoriteKeys by mutableStateOf<Set<String>>(emptySet())
    private var selectedTheme by mutableStateOf(SuiteTheme.MIDNIGHT)
    private var colorMode by mutableStateOf(ColorMode.SYSTEM)
    private var iconShape by mutableStateOf(IconShape.SQUIRCLE)
    private var columns by mutableStateOf(4)
    private var labels by mutableStateOf(true)
    private var homeRole by mutableStateOf(false)
    private var pendingWallpaper by mutableStateOf<Uri?>(null)
    private var notice by mutableStateOf<String?>(null)

    private val homeRoleRequest = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        refreshRole()
    }
    private val wallpaperPicker = registerForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        pendingWallpaper = uri
    }
    private val appUpdates = object : LauncherApps.Callback() {
        override fun onPackageAdded(packageName: String, user: android.os.UserHandle) = refreshApps()
        override fun onPackageRemoved(packageName: String, user: android.os.UserHandle) = refreshApps()
        override fun onPackageChanged(packageName: String, user: android.os.UserHandle) = refreshApps()
        override fun onPackagesAvailable(packageNames: Array<out String>, user: android.os.UserHandle, replacing: Boolean) = refreshApps()
        override fun onPackagesUnavailable(packageNames: Array<out String>, user: android.os.UserHandle, replacing: Boolean) = refreshApps()
        override fun onPackagesSuspended(packageNames: Array<out String>, user: android.os.UserHandle) = refreshApps()
        override fun onPackagesUnsuspended(packageNames: Array<out String>, user: android.os.UserHandle) = refreshApps()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        if (intent.getBooleanExtra(StudioActivity.EXTRA_SHOW_STUDIO, false)) page = Page.SETTINGS
        loadPreferences()
        refreshApps()
        getSystemService(LauncherApps::class.java).registerCallback(appUpdates)
        setContent {
            ColibryUiTheme(this, selectedTheme, colorMode) {
                Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    LauncherSurface()
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        refreshRole()
        refreshApps()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        page = if (intent.getBooleanExtra(StudioActivity.EXTRA_SHOW_STUDIO, false)) Page.SETTINGS else Page.HOME
        refreshRole()
        refreshApps()
    }

    override fun onDestroy() {
        getSystemService(LauncherApps::class.java).unregisterCallback(appUpdates)
        super.onDestroy()
    }

    private fun loadPreferences() {
        selectedTheme = enumValue(prefs.getString("theme", null), SuiteTheme.MIDNIGHT)
        colorMode = enumValue(prefs.getString("mode", null), ColorMode.SYSTEM)
        iconShape = enumValue(prefs.getString("shape", null), IconShape.SQUIRCLE)
        columns = prefs.getInt("columns", 4).coerceIn(3, 6)
        labels = prefs.getBoolean("labels", true)
        favoriteKeys = prefs.getStringSet("favorites", emptySet()).orEmpty().toSet()
    }

    private inline fun <reified T : Enum<T>> enumValue(raw: String?, fallback: T): T =
        raw?.let { value -> enumValues<T>().firstOrNull { it.name == value } } ?: fallback

    private fun refreshRole() {
        homeRole = runCatching {
            getSystemService(RoleManager::class.java).isRoleHeld(RoleManager.ROLE_HOME)
        }.getOrDefault(false)
    }

    private fun refreshApps() {
        val launcher = getSystemService(LauncherApps::class.java)
        apps = runCatching {
            launcher.getActivityList(null, Process.myUserHandle())
                .map { Launchable(it, it.componentName, it.label?.toString()?.trim().orEmpty()) }
                .filter { it.label.isNotBlank() }
                .distinctBy { it.key }
                .sortedWith(compareBy(String.CASE_INSENSITIVE_ORDER) { it.label })
        }.getOrDefault(emptyList())
    }

    private fun requestHomeRole() {
        runCatching {
            val role = getSystemService(RoleManager::class.java)
            check(role.isRoleAvailable(RoleManager.ROLE_HOME)) { "Android does not offer a replaceable Home role on this device." }
            homeRoleRequest.launch(role.createRequestRoleIntent(RoleManager.ROLE_HOME))
        }.onFailure { notice = it.message ?: "Open Android Home settings to choose a launcher." }
    }

    private fun openApp(app: Launchable) {
        runCatching {
            getSystemService(LauncherApps::class.java)
                .startMainActivity(app.component, app.activity.user, Rect(), Bundle())
        }.onFailure { notice = "Could not open ${app.label}. Check whether it is disabled or restricted." }
    }

    private fun favorite(app: Launchable) {
        val next = favoriteKeys.toMutableSet().apply {
            if (!add(app.key)) remove(app.key)
        }
        favoriteKeys = next
        prefs.edit().putStringSet("favorites", next).apply()
        notice = if (app.key in next) "${app.label} added to Home" else "${app.label} removed from Home"
    }

    private fun setTheme(value: SuiteTheme) {
        selectedTheme = value
        prefs.edit().putString("theme", value.name).apply()
    }

    private fun setMode(value: ColorMode) {
        colorMode = value
        prefs.edit().putString("mode", value.name).apply()
    }

    private fun setShape(value: IconShape) {
        iconShape = value
        prefs.edit().putString("shape", value.name).apply()
    }

    private fun updateColumns(value: Int) {
        columns = value.coerceIn(3, 6)
        prefs.edit().putInt("columns", columns).apply()
    }

    private fun updateLabels(value: Boolean) {
        labels = value
        prefs.edit().putBoolean("labels", value).apply()
    }

    private fun updateSystemBars() {
        val dark = when (colorMode) {
            ColorMode.SYSTEM -> (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
            ColorMode.DARK -> true
            ColorMode.LIGHT -> false
        }
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = !dark
            isAppearanceLightNavigationBars = !dark
        }
    }

    private fun applyWallpaper(uri: Uri, target: Int) {
        lifecycleScope.launch {
            try {
                withContext(Dispatchers.IO) {
                    val stream = contentResolver.openInputStream(uri)
                        ?: error("Android could not read the selected image.")
                    stream.use { getSystemService(WallpaperManager::class.java).setStream(it, null, true, target) }
                }
                notice = if (target == WallpaperManager.FLAG_SYSTEM) "Home wallpaper applied."
                    else if (target == WallpaperManager.FLAG_LOCK) "Lock wallpaper applied."
                    else "Home and lock wallpaper applied."
            } catch (e: Exception) {
                notice = e.message ?: "Android could not apply that wallpaper."
            }
            pendingWallpaper = null
        }
    }

    private fun openSystemSettings(action: String) {
        runCatching { startActivity(Intent(action)) }
            .onFailure { notice = "This Android settings screen is unavailable on this device." }
    }

    @Composable
    private fun LauncherSurface() {
        var query by remember { mutableStateOf("") }
        var now by remember { mutableStateOf(Date()) }
        var showWallpaperChoices by remember { mutableStateOf(false) }
        val favoriteApps = remember(apps, favoriteKeys) { apps.filter { it.key in favoriteKeys } }
        val visibleApps = remember(apps, query) {
            if (query.isBlank()) apps else apps.filter { it.label.contains(query.trim(), true) }
        }
        SideEffect { updateSystemBars() }

        LaunchedEffect(Unit) {
            while (true) {
                now = Date()
                delay(30_000)
            }
        }
        BackHandler(page != Page.HOME) {
            page = when (page) {
                Page.APPEARANCE, Page.ICONS, Page.SYSTEM -> Page.SETTINGS
                else -> Page.HOME
            }
            query = ""
        }
        LaunchedEffect(notice) {
            val text = notice ?: return@LaunchedEffect
            Toast.makeText(this@MainActivity, text, Toast.LENGTH_LONG).show()
            notice = null
        }
        if (pendingWallpaper != null && showWallpaperChoices) {
            AlertDialog(
                onDismissRequest = { showWallpaperChoices = false; pendingWallpaper = null },
                title = { Text("Apply wallpaper") },
                text = { Text("Choose where Android should use this image. The lock screen design remains controlled by Android and your device manufacturer.") },
                confirmButton = {
                    TextButton({ applyWallpaper(requireNotNull(pendingWallpaper), WallpaperManager.FLAG_SYSTEM) }) { Text("Home") }
                },
                dismissButton = {
                    Row {
                        TextButton({ applyWallpaper(requireNotNull(pendingWallpaper), WallpaperManager.FLAG_LOCK) }) { Text("Lock") }
                        TextButton({ applyWallpaper(requireNotNull(pendingWallpaper), WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK) }) {
                            Text("Both")
                        }
                    }
                },
            )
        }
        androidx.compose.runtime.LaunchedEffect(pendingWallpaper) {
            showWallpaperChoices = pendingWallpaper != null
        }

        Column(
            Modifier.fillMaxSize()
                .background(Brush.verticalGradient(listOf(
                    MaterialTheme.colorScheme.background,
                    MaterialTheme.colorScheme.background.copy(alpha = .96f),
                    MaterialTheme.colorScheme.surfaceContainer,
                )))
                .windowInsetsPadding(WindowInsets.safeDrawing)
                .widthIn(max = 720.dp)
                .padding(horizontal = 20.dp),
        ) {
            TopBar(
                page = page,
                goBack = {
                    page = if (page == Page.APPEARANCE || page == Page.ICONS || page == Page.SYSTEM) Page.SETTINGS else Page.HOME
                    query = ""
                },
                openSettings = { page = Page.SETTINGS },
                openApps = { page = Page.APPS; query = "" },
            )
            when (page) {
                Page.HOME -> HomePage(
                    now = now,
                    apps = favoriteApps,
                    allAppCount = apps.size,
                    roleHeld = homeRole,
                    columns = columns,
                    shape = iconShape,
                    labels = labels,
                    openApp = ::openApp,
                    toggleFavorite = ::favorite,
                    openApps = { page = Page.APPS; query = "" },
                    setHome = ::requestHomeRole,
                    openWallpaper = { wallpaperPicker.launch("image/*") },
                    openSettings = { page = Page.SETTINGS },
                    openSystemPreview = { page = Page.SYSTEM },
                )
                Page.APPS -> AppsPage(
                    query = query,
                    onQuery = { query = it },
                    apps = visibleApps,
                    favorites = favoriteKeys,
                    columns = columns,
                    shape = iconShape,
                    labels = labels,
                    openApp = ::openApp,
                    toggleFavorite = ::favorite,
                )
                Page.SETTINGS -> SettingsPage(
                    homeRole = homeRole,
                    openAppearance = { page = Page.APPEARANCE },
                    openIcons = { page = Page.ICONS },
                    openSystemPreview = { page = Page.SYSTEM },
                    openHomeSettings = { openSystemSettings(Settings.ACTION_HOME_SETTINGS) },
                    openDreamSettings = { openSystemSettings(Settings.ACTION_DREAM_SETTINGS) },
                    setHome = ::requestHomeRole,
                    openWallpaper = { wallpaperPicker.launch("image/*") },
                )
                Page.APPEARANCE -> AppearancePage(
                    theme = selectedTheme,
                    mode = colorMode,
                    columns = columns,
                    setTheme = ::setTheme,
                    setMode = ::setMode,
                    setColumns = ::updateColumns,
                )
                Page.ICONS -> IconsPage(
                    shape = iconShape,
                    labels = labels,
                    setShape = ::setShape,
                    setLabels = ::updateLabels,
                )
                Page.SYSTEM -> SystemSurfacesPage(
                    now = now,
                    theme = selectedTheme,
                    openLockWallpaper = {
                        wallpaperPicker.launch("image/*")
                    },
                    openLockSettings = { openSystemSettings(Settings.ACTION_SECURITY_SETTINGS) },
                    openInternetPanel = { openSystemSettings(Settings.Panel.ACTION_INTERNET_CONNECTIVITY) },
                )
            }
        }
    }

    @Composable
    private fun TopBar(page: Page, goBack: () -> Unit, openSettings: () -> Unit, openApps: () -> Unit) {
        Row(
            Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (page == Page.HOME) {
                Column(Modifier.weight(1f)) {
                    Text("COLIBRY UI", style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                    Text("Your space", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold)
                }
            } else {
                IconButton(onClick = goBack) { Icon(Icons.AutoMirrored.Rounded.ArrowBack, "Back") }
                Text(
                    when (page) {
                        Page.APPS -> "Apps"
                        Page.SETTINGS -> "Settings"
                        Page.APPEARANCE -> "Appearance"
                        Page.ICONS -> "Icons"
                        Page.SYSTEM -> "System previews"
                        Page.HOME -> "Your space"
                    },
                    Modifier.weight(1f),
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.SemiBold,
                )
            }
            if (page == Page.HOME) {
                IconButton(onClick = openApps) { Icon(Icons.Rounded.Search, "Search apps") }
                IconButton(onClick = openSettings) { Icon(Icons.Rounded.Settings, "Launcher settings") }
            }
        }
    }

    @Composable
    private fun HomePage(
        now: Date,
        apps: List<Launchable>,
        allAppCount: Int,
        roleHeld: Boolean,
        columns: Int,
        shape: IconShape,
        labels: Boolean,
        openApp: (Launchable) -> Unit,
        toggleFavorite: (Launchable) -> Unit,
        openApps: () -> Unit,
        setHome: () -> Unit,
        openWallpaper: () -> Unit,
        openSettings: () -> Unit,
        openSystemPreview: () -> Unit,
    ) {
        val time = remember(now) { SimpleDateFormat("HH:mm", Locale.getDefault()).format(now) }
        val date = remember(now) { SimpleDateFormat("EEEE, d MMMM", Locale.getDefault()).format(now) }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = 20.dp)) {
            Card(
                shape = RoundedCornerShape(34.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
                modifier = Modifier.fillMaxWidth().padding(top = 6.dp),
            ) {
                Column(Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 23.dp)) {
                    Text(time, style = MaterialTheme.typography.displaySmall, fontWeight = FontWeight.Light,
                        color = MaterialTheme.colorScheme.primary)
                    Text(date.replaceFirstChar { it.titlecase(Locale.getDefault()) },
                        style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Spacer(Modifier.height(18.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(9.dp)) {
                        OutlinedButton(onClick = openWallpaper) {
                            Icon(Icons.Rounded.Image, null, Modifier.size(18.dp))
                            Text(" Wallpaper", Modifier.padding(start = 4.dp))
                        }
                        OutlinedButton(onClick = openSettings) {
                            Icon(Icons.Rounded.ColorLens, null, Modifier.size(18.dp))
                            Text(" Customize", Modifier.padding(start = 4.dp))
                        }
                    }
                }
            }
            if (!roleHeld) {
                Card(
                    shape = RoundedCornerShape(26.dp),
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerHigh),
                    modifier = Modifier.fillMaxWidth().padding(top = 14.dp),
                ) {
                    Row(Modifier.padding(17.dp), verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Home, null, tint = MaterialTheme.colorScheme.primary)
                        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                            Text("Preview your launcher", fontWeight = FontWeight.SemiBold)
                            Text("Set Colibry UI as Home to replace your current home screen.",
                                style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        ElevatedButton(onClick = setHome, contentPadding = PaddingValues(horizontal = 13.dp)) {
                            Text("Set up")
                        }
                    }
                }
            }
            Row(
                Modifier.fillMaxWidth().padding(top = 25.dp, bottom = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text("Pinned apps", Modifier.weight(1f), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
                TextButton(onClick = openApps) { Text("All $allAppCount") }
            }
            if (apps.isEmpty()) {
                Card(
                    shape = RoundedCornerShape(25.dp),
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(Modifier.fillMaxWidth().padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Icon(Icons.Rounded.Apps, null, Modifier.size(30.dp), tint = MaterialTheme.colorScheme.primary)
                        Text("Your Home is ready for apps", Modifier.padding(top = 7.dp), fontWeight = FontWeight.Medium)
                        Text("Open Apps, then touch and hold an app to pin or unpin it.",
                            Modifier.padding(top = 3.dp), style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
                        Button(onClick = openApps, Modifier.padding(top = 13.dp)) { Text("Browse apps") }
                    }
                }
            } else {
                val rows = ceil(apps.size.toFloat() / columns).toInt().coerceAtLeast(1)
                LazyVerticalGrid(
                    columns = GridCells.Fixed(columns),
                    modifier = Modifier.fillMaxWidth().height((rows * 126).dp),
                    userScrollEnabled = false,
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    items(apps, key = { it.key }) { app ->
                        AppTile(app, shape, labels, onClick = { openApp(app) }, onLongClick = { toggleFavorite(app) })
                    }
                }
            }
            Card(
                shape = RoundedCornerShape(25.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
                modifier = Modifier.fillMaxWidth().padding(top = 20.dp),
            ) {
                Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Widgets, null, tint = MaterialTheme.colorScheme.primary)
                    Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                        Text("Optional screensaver clock", fontWeight = FontWeight.Medium)
                        Text("Enable the optional Colibry UI screensaver in Android settings.",
                            style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    IconButton(onClick = { openSettings() }) { Icon(Icons.Rounded.ChevronRight, "More settings") }
                }
            }
            Card(
                onClick = openSystemPreview,
                shape = RoundedCornerShape(25.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
                modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
            ) {
                Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Widgets, null, tint = MaterialTheme.colorScheme.primary)
                    Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                        Text("Lock screen & quick panel", fontWeight = FontWeight.Medium)
                        Text(
                            "Explore previews and Android's supported controls.",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    Icon(Icons.Rounded.ChevronRight, "Open previews", tint = MaterialTheme.colorScheme.primary)
                }
            }
        }
    }

    @Composable
    private fun AppsPage(
        query: String,
        onQuery: (String) -> Unit,
        apps: List<Launchable>,
        favorites: Set<String>,
        columns: Int,
        shape: IconShape,
        labels: Boolean,
        openApp: (Launchable) -> Unit,
        toggleFavorite: (Launchable) -> Unit,
    ) {
        Column(Modifier.fillMaxSize()) {
            OutlinedTextField(
                value = query,
                onValueChange = onQuery,
                modifier = Modifier.fillMaxWidth().padding(bottom = 12.dp),
                singleLine = true,
                shape = RoundedCornerShape(20.dp),
                leadingIcon = { Icon(Icons.Rounded.Search, "Search") },
                placeholder = { Text("Search installed apps") },
            )
            if (apps.isEmpty()) {
                Text(
                    if (query.isBlank()) "No launchable apps were found. Check Android app visibility and profile restrictions."
                    else "No apps match “$query”.",
                    Modifier.fillMaxWidth().padding(24.dp),
                    textAlign = TextAlign.Center,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            } else {
                LazyVerticalGrid(
                    columns = GridCells.Fixed(columns),
                    modifier = Modifier.weight(1f),
                    contentPadding = PaddingValues(bottom = 24.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    items(apps, key = { it.key }) { app ->
                        Box {
                            AppTile(app, shape, labels, onClick = { openApp(app) }, onLongClick = { toggleFavorite(app) })
                            IconButton(
                                onClick = { toggleFavorite(app) },
                                modifier = Modifier.align(Alignment.TopEnd).size(28.dp),
                            ) {
                                Icon(
                                    if (app.key in favorites) Icons.Rounded.Star else Icons.Rounded.StarBorder,
                                    if (app.key in favorites) "Unpin ${app.label}" else "Pin ${app.label}",
                                    modifier = Modifier.size(17.dp),
                                    tint = MaterialTheme.colorScheme.primary,
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    @OptIn(ExperimentalFoundationApi::class)
    @Composable
    private fun AppTile(
        app: Launchable,
        shape: IconShape,
        labels: Boolean,
        onClick: () -> Unit,
        onLongClick: () -> Unit,
    ) {
        val bitmap = remember(app.key) {
            runCatching { app.activity.getIcon(0).toBitmap(width = 112, height = 112).asImageBitmap() }.getOrNull()
        }
        val clip = when (shape) {
            IconShape.CIRCLE -> CircleShape
            IconShape.SQUIRCLE -> RoundedCornerShape(30)
            IconShape.ROUNDED -> RoundedCornerShape(18)
        }
        Column(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp))
                .combinedClickable(onClick = onClick, onLongClick = onLongClick)
                .padding(horizontal = 3.dp, vertical = 7.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Box(
                Modifier.size(62.dp).clip(clip)
                    .background(MaterialTheme.colorScheme.surfaceContainerHigh),
                contentAlignment = Alignment.Center,
            ) {
                if (bitmap != null) androidx.compose.foundation.Image(
                    bitmap = bitmap,
                    contentDescription = null,
                    modifier = Modifier.fillMaxSize().padding(5.dp),
                )
            }
            if (labels) Text(
                app.label,
                Modifier.fillMaxWidth().padding(top = 5.dp),
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.Center,
                style = MaterialTheme.typography.labelMedium,
            )
        }
    }

    @Composable
    private fun SettingsPage(
        homeRole: Boolean,
        openAppearance: () -> Unit,
        openIcons: () -> Unit,
        openSystemPreview: () -> Unit,
        openHomeSettings: () -> Unit,
        openDreamSettings: () -> Unit,
        setHome: () -> Unit,
        openWallpaper: () -> Unit,
    ) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = 24.dp)) {
            Text("Make the home screen yours.", style = MaterialTheme.typography.titleLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(vertical = 5.dp))
            if (!homeRole) SettingCard(
                "Make Colibry UI your home",
                "Android asks you to confirm the new default launcher. You can switch back in system settings.",
                "Choose Home",
                setHome,
                Icons.Rounded.Home,
            )
            SettingCard("Appearance", "Five Colibry themes, system mode and home grid.", "Personalize", openAppearance, Icons.Rounded.ColorLens)
            SettingCard("Icons & labels", "Choose a shape and control app names.", "Customize", openIcons, Icons.Rounded.Apps)
            SettingCard(
                "Lock screen & quick panel",
                "Preview the Colibry style and open Android's real controls.",
                "Preview surfaces",
                openSystemPreview,
                Icons.Rounded.Widgets,
            )
            SettingCard("Wallpaper", "Choose a photo and set it for Home, lock screen or both.", "Choose image", openWallpaper, Icons.Rounded.Image)
            SettingCard(
                "Screensaver clock",
                "Enable the dimmed Colibry clock as an Android screensaver. It is not a manufacturer AOD.",
                "Screensaver settings",
                openDreamSettings,
                Icons.Rounded.Widgets,
            )
            SettingCard(
                "Default home app",
                if (homeRole) "Colibry UI is the current Home app." else "Android controls which launcher opens when you press Home.",
                "Android settings",
                openHomeSettings,
                Icons.Rounded.Settings,
            )
            Card(
                shape = RoundedCornerShape(24.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
                modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
            ) {
                Column(Modifier.padding(17.dp)) {
                    Text("Android keeps control of protected surfaces", fontWeight = FontWeight.SemiBold)
                    Text(
                        "A standard launcher cannot replace the secure lock screen, system Settings, notification shade, status bar, navigation, recents or device AOD. Colibry UI changes its own home screen and links to supported Android settings. No root or accessibility workaround is used.",
                        Modifier.padding(top = 6.dp),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }
    }

    @Composable
    private fun SettingCard(title: String, description: String, action: String, click: () -> Unit, icon: androidx.compose.ui.graphics.vector.ImageVector) {
        Card(
            onClick = click,
            shape = RoundedCornerShape(25.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
            modifier = Modifier.fillMaxWidth().padding(top = 11.dp),
        ) {
            Row(Modifier.fillMaxWidth().padding(15.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(icon, null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(23.dp))
                Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                    Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                    Text(description, Modifier.padding(top = 3.dp), style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Column(horizontalAlignment = Alignment.End) {
                    Text(action, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
                    Icon(Icons.Rounded.ChevronRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }

    @Composable
    private fun SystemSurfacesPage(
        now: Date,
        theme: SuiteTheme,
        openLockWallpaper: () -> Unit,
        openLockSettings: () -> Unit,
        openInternetPanel: () -> Unit,
    ) {
        val time = remember(now) { SimpleDateFormat("HH:mm", Locale.getDefault()).format(now) }
        val date = remember(now) { SimpleDateFormat("EEEE, d MMMM", Locale.getDefault()).format(now) }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = 24.dp)) {
            Text(
                "A cohesive phone, with Android in control.",
                style = MaterialTheme.typography.titleLarge,
                fontWeight = FontWeight.SemiBold,
            )
            Text(
                "Preview how your Colibry palette carries across familiar surfaces. These are design previews—not replacements for the secure lock screen or system Quick Settings.",
                Modifier.padding(top = 5.dp, bottom = 14.dp),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Card(
                shape = RoundedCornerShape(32.dp),
                colors = CardDefaults.cardColors(containerColor = Color(theme.dark)),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Box(
                    Modifier.fillMaxWidth()
                        .background(Brush.linearGradient(listOf(Color(theme.dark), Color(theme.surface), Color(theme.dark))))
                        .height(310.dp)
                        .padding(22.dp),
                ) {
                    Column(Modifier.align(Alignment.TopStart)) {
                        Text(
                            "LOCK SCREEN PREVIEW",
                            style = MaterialTheme.typography.labelSmall,
                            color = Color(theme.accent),
                            fontWeight = FontWeight.Bold,
                        )
                        Text(
                            time,
                            Modifier.padding(top = 34.dp),
                            style = MaterialTheme.typography.displaySmall,
                            color = Color.White,
                            fontWeight = FontWeight.Light,
                        )
                        Text(
                            date.replaceFirstChar { it.titlecase(Locale.getDefault()) },
                            style = MaterialTheme.typography.titleMedium,
                            color = Color.White.copy(alpha = .82f),
                        )
                    }
                    Column(
                        Modifier.align(Alignment.BottomStart).fillMaxWidth(),
                        verticalArrangement = Arrangement.spacedBy(3.dp),
                    ) {
                        Text(
                            "Preview only",
                            style = MaterialTheme.typography.labelLarge,
                            color = Color(theme.accent),
                            fontWeight = FontWeight.Bold,
                        )
                        Text(
                            "Android keeps biometrics, emergency access, notifications and unlock behavior.",
                            style = MaterialTheme.typography.bodySmall,
                            color = Color.White.copy(alpha = .84f),
                        )
                    }
                }
            }
            Row(
                Modifier.fillMaxWidth().padding(top = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(9.dp),
            ) {
                OutlinedButton(onClick = openLockWallpaper, modifier = Modifier.weight(1f)) {
                    Icon(Icons.Rounded.Image, null, Modifier.size(18.dp))
                    Text("Lock wallpaper", Modifier.padding(start = 5.dp))
                }
                OutlinedButton(onClick = openLockSettings, modifier = Modifier.weight(1f)) {
                    Icon(Icons.Rounded.Settings, null, Modifier.size(18.dp))
                    Text("Android security", Modifier.padding(start = 5.dp))
                }
            }
            Card(
                shape = RoundedCornerShape(28.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
                modifier = Modifier.fillMaxWidth().padding(top = 18.dp),
            ) {
                Column(Modifier.fillMaxWidth().padding(17.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text("Quick panel preview", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
                            Text(
                                "Preview only · real switches stay in Android",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                        Icon(Icons.Rounded.Widgets, null, tint = MaterialTheme.colorScheme.primary)
                    }
                    Row(
                        Modifier.fillMaxWidth().padding(top = 13.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        SurfacePreviewTile("Wi-Fi", Icons.Rounded.Wifi, theme, Modifier.weight(1f))
                        SurfacePreviewTile("Bluetooth", Icons.Rounded.Bluetooth, theme, Modifier.weight(1f))
                    }
                    Row(
                        Modifier.fillMaxWidth().padding(top = 8.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        SurfacePreviewTile("Do not disturb", Icons.Rounded.DoNotDisturbOn, theme, Modifier.weight(1f))
                        SurfacePreviewTile("Flashlight", Icons.Rounded.FlashlightOn, theme, Modifier.weight(1f))
                    }
                    Button(
                        onClick = openInternetPanel,
                        modifier = Modifier.fillMaxWidth().padding(top = 14.dp),
                    ) {
                        Text("Open Android connectivity controls")
                    }
                }
            }
            Text(
                "Android does not let ordinary apps replace the system control panel, notification shade, status bar, navigation, recents or keyguard. Colibry UI styles its own Home and settings screens, can set wallpaper, and links to supported system settings—without overlays, root or accessibility workarounds.",
                Modifier.padding(top = 14.dp, start = 4.dp, end = 4.dp),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }

    @Composable
    private fun SurfacePreviewTile(
        title: String,
        icon: androidx.compose.ui.graphics.vector.ImageVector,
        theme: SuiteTheme,
        modifier: Modifier = Modifier,
    ) {
        Surface(
            shape = RoundedCornerShape(18.dp),
            color = MaterialTheme.colorScheme.surfaceContainerHigh,
            modifier = modifier,
        ) {
            Row(
                Modifier.padding(horizontal = 11.dp, vertical = 13.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(icon, null, tint = Color(theme.accent), modifier = Modifier.size(19.dp))
                Text(title, style = MaterialTheme.typography.labelLarge, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }

    @Composable
    private fun AppearancePage(
        theme: SuiteTheme,
        mode: ColorMode,
        columns: Int,
        setTheme: (SuiteTheme) -> Unit,
        setMode: (ColorMode) -> Unit,
        setColumns: (Int) -> Unit,
    ) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = 24.dp)) {
            Text("Five Colibry palettes", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            Text("Each choice updates the launcher preview and screensaver clock.",
                Modifier.padding(top = 4.dp, bottom = 10.dp), color = MaterialTheme.colorScheme.onSurfaceVariant)
            SuiteTheme.entries.forEach { option ->
                val chosen = option == theme
                Card(
                    onClick = { setTheme(option) },
                    shape = RoundedCornerShape(23.dp),
                    colors = CardDefaults.cardColors(
                        containerColor = if (chosen) MaterialTheme.colorScheme.surfaceContainerHigh
                            else MaterialTheme.colorScheme.surfaceContainer,
                    ),
                    modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
                ) {
                    Row(Modifier.padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            Modifier.size(42.dp).clip(CircleShape)
                                .background(Brush.linearGradient(listOf(Color(option.dark), Color(option.accent)))),
                        )
                        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                            Text(option.title, fontWeight = FontWeight.SemiBold)
                            Text("Original Colibry colors", style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        if (chosen) Icon(Icons.Rounded.Check, "Selected", tint = MaterialTheme.colorScheme.primary)
                    }
                }
            }
            Text("Display mode", Modifier.padding(top = 18.dp, bottom = 5.dp),
                style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
            ChoiceRow(ColorMode.entries.map { option ->
                Triple(option.label, option == mode) { setMode(option) }
            })
            Text("Home columns", Modifier.padding(top = 20.dp, bottom = 5.dp),
                style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
            ChoiceRow((3..6).map { value -> Triple("$value", value == columns) { setColumns(value) } })
            Text("Layouts adapt to available space. Pages, folders and tablet-specific arrangements are planned for a later release.",
                Modifier.padding(top = 8.dp), style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }

    @Composable
    private fun IconsPage(shape: IconShape, labels: Boolean, setShape: (IconShape) -> Unit, setLabels: (Boolean) -> Unit) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
            Text("Home icon style", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            Text("Changes the mask used by icons inside Colibry UI. App artwork stays intact.",
                Modifier.padding(top = 4.dp), color = MaterialTheme.colorScheme.onSurfaceVariant)
            ChoiceRow(IconShape.entries.map { option ->
                Triple(option.label, option == shape) { setShape(option) }
            })
            Text("Labels", Modifier.padding(top = 22.dp, bottom = 8.dp),
                style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                FilterChip(selected = labels, onClick = { setLabels(true) }, label = { Text("Show names") })
                FilterChip(selected = !labels, onClick = { setLabels(false) }, label = { Text("Icons only") })
            }
            Card(
                shape = RoundedCornerShape(24.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
                modifier = Modifier.fillMaxWidth().padding(top = 18.dp),
            ) {
                Text(
                    "Individual icon packs and per-app artwork overrides need their own compatibility and backup rules. This version keeps each app's original icon and only changes its launcher presentation.",
                    Modifier.padding(17.dp),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }

    @OptIn(ExperimentalLayoutApi::class)
    @Composable
    private fun ChoiceRow(items: List<Triple<String, Boolean, () -> Unit>>) {
        FlowRow(
            horizontalArrangement = Arrangement.spacedBy(7.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp),
            modifier = Modifier.fillMaxWidth().padding(top = 2.dp),
        ) {
            items.forEach { (label, selected, action) ->
                FilterChip(selected = selected, onClick = action, label = { Text(label) })
            }
        }
    }
}
