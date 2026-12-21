package com.colibry.dots

import android.Manifest
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Intent
import android.app.StatusBarManager
import android.graphics.drawable.Icon
import android.hardware.display.DisplayManager
import androidx.core.net.toUri
import android.os.*
import android.provider.Settings
import android.view.ViewGroup
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.lifecycle.compose.*
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.launch
import java.io.IOException
import kotlin.math.roundToInt

private enum class Page(val title: String) {
    HOME("Dots"), START("Before you ride"), PREVIEW("Preview"),
    STYLE("Appearance"), INFO("Safety & privacy")
}
private enum class Preview { STILL, DEMO, LIVE }

class MainActivity : ComponentActivity() {
    private var page by mutableStateOf(Page.HOME)
    private var grants by mutableIntStateOf(0)
    private var preview by mutableStateOf(Preview.STILL)
    private val request = registerForActivityResult(ActivityResultContracts.RequestPermission()) { grants++ }
    private val supported by lazy { SensorSource.supported(this) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        createChannel()
        page = savedInstanceState?.getString("page")?.let(Page::valueOf)
            ?: if (intent.action == CONFIRM) Page.START else Page.HOME
        setContent {
            val store = remember { settingsStore.data.catch { emit(Options()) } }
            val options by store.collectAsStateWithLifecycle(initialValue = null)
            DotsTheme(options?.palette ?: Palette.SYSTEM) {
                Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    val ride by Ride.state.collectAsStateWithLifecycle()
                    options?.let { Screen(it, ride) }
                }
            }
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("page", page.name)
        super.onSaveInstanceState(outState)
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        preview = Preview.STILL
        page = if (intent.action == CONFIRM && !Ride.state.value.running) Page.START else Page.HOME
    }
    override fun onResume() {
        super.onResume()
        grants++
    }
    override fun onPause() {
        preview = Preview.STILL
        super.onPause()
    }
    private fun save(change: (Options) -> Options) {
        lifecycleScope.launch {
            try { settingsStore.updateData { change(it) } }
            catch (_: IOException) { toast("Could not save your settings.") }
        }
    }
    private fun toast(text: String) = Toast.makeText(this, text, Toast.LENGTH_LONG).show()
    private fun openSetting(intent: Intent) {
        runCatching { startActivity(intent) }.onFailure { toast("Open Dots in Android Settings to change this permission.") }
    }
    private fun home() { preview = Preview.STILL; page = Page.HOME }

    @Composable private fun Screen(options: Options, ride: RideState) {
        BackHandler(page != Page.HOME) { home() }
        val overlay = remember(grants) { Settings.canDrawOverlays(this) }
        val notifications = remember(grants) { canNotify() }
        val ready = overlay && notifications
        LaunchedEffect(ride.running) {
            if (ride.running && page in listOf(Page.PREVIEW, Page.START)) home()
        }
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
            Column(Modifier.windowInsetsPadding(WindowInsets.safeDrawing).widthIn(max = 600.dp).fillMaxSize()) {
                Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    if (page == Page.HOME) {
                        Image(painterResource(R.drawable.colibry_launcher_art), null,
                            Modifier.padding(horizontal = 8.dp).size(38.dp))
                    } else IconButton(onClick = ::home) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back")
                    }
                    Text(page.title, Modifier.weight(1f), style = MaterialTheme.typography.headlineSmall,
                        fontWeight = FontWeight.Bold)
                    if (page == Page.HOME) {
                        IconButton({ page = Page.INFO }) { Icon(Icons.Default.Info, "Safety and privacy") }
                        IconButton({ page = Page.STYLE }) { Icon(Icons.Default.Settings, "Appearance") }
                    }
                }
                key(page) {
                    Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState())
                        .padding(horizontal = 20.dp, vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        when (page) {
                            Page.HOME -> Home(options, ride, ready)
                            Page.START -> BeforeRide(options, overlay, notifications)
                            Page.PREVIEW -> PreviewControls(options)
                            Page.STYLE -> Appearance(options)
                            Page.INFO -> Information()
                        }
                        Spacer(Modifier.height(6.dp))
                    }
                }
                if (ride.running && ride.phase != Phase.STOPPING) {
                    Button({ Ride.send(this@MainActivity, STOP) }, Modifier.fillMaxWidth().padding(16.dp).heightIn(min = 52.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.errorContainer,
                            contentColor = MaterialTheme.colorScheme.onErrorContainer)) { Text("Stop ride") }
                }
            }
            if (!ride.running && (page == Page.PREVIEW || page == Page.STYLE)) {
                PreviewLayer(options, if (page == Page.STYLE) Preview.STILL else preview)
            }
        }
    }

    @Composable private fun Home(o: Options, ride: RideState, ready: Boolean) {
        val phase = if (ride.phase == Phase.PERMISSION && ready) Phase.OFF else ride.phase
        RideBanner(phase, o)
        if (ride.running) {
            if (ride.detail.isNotEmpty()) Note(ride.detail)
            if (phase == Phase.CALIBRATING) LinearProgressIndicator(
                progress = { ride.confidence / 100f }, modifier = Modifier.fillMaxWidth())
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Button({ Ride.send(this@MainActivity, if (ride.manual) RESUME else PAUSE) },
                    Modifier.weight(1f).heightIn(min = 52.dp)) { Text(if (ride.manual) "Resume" else "Pause") }
                OutlinedButton({ Ride.send(this@MainActivity, RECENTER) }, Modifier.weight(1f).heightIn(min = 52.dp),
                    enabled = phase == Phase.ACTIVE || phase == Phase.CALIBRATING) { Text("Recenter") }
            }
            if (o.diagnostics) Diagnostics(ride.hz, ride.frameMs, ride.confidence)
        } else {
            if (ride.detail.isNotEmpty() && phase == ride.phase) Note(ride.detail)
            Text("Staggered groups of dots move with your phone. Move left, right, up or down and the dots follow across the screen.",
                style = MaterialTheme.typography.bodyLarge)
            Safety()
            if (!supported) Note("No compatible motion sensors. You can still try the simulated preview.")
            Primary("Start ride", enabled = supported) { page = Page.START }
            OutlinedButton({ page = Page.PREVIEW }, Modifier.fillMaxWidth().heightIn(min = 52.dp)) {
                Icon(Icons.Default.PlayArrow, null); Spacer(Modifier.width(8.dp)); Text("Try preview")
            }
        }
        Panel { StrengthControl(o) }
        Link("Appearance", "${o.groups} groups · ${o.dots} dots each · ${o.size} dp", Icons.Default.Settings) {
            page = Page.STYLE
        }
    }

    @Composable private fun BeforeRide(o: Options, overlay: Boolean, notifications: Boolean) {
        Safety()
        Note("Motion sensors start with the ride. Hold the phone in your reading position. Tap Recenter if the dots drift while the phone is still.")
        RidePermissions(o, overlay, notifications)
        if (!supported) Note("Requires a working accelerometer or fused motion sensors.")
        Note("There’s no time limit. Pause and resume whenever you like, then tap Stop ride when you’re done.")
        Primary("I’m a passenger · Start ride", overlay && notifications && supported) {
            Ride.start(this)
            home()
        }
        TextButton({ page = Page.PREVIEW }) { Text("Preview without permissions") }
    }

    @Composable private fun RidePermissions(o: Options, overlay: Boolean, notifications: Boolean) {
        Panel {
            Heading("Display over other apps")
            Note("This lets the dots appear over reading apps. Dots cannot read your screen or receive touches. Choose Dots in the Android list.")
            OutlinedButton({ openSetting(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, "package:$packageName".toUri())) },
                enabled = !overlay) { Text(if (overlay) "Overlay allowed" else "Allow overlay") }
        }
        Panel {
            Heading("Ride notifications")
            Note("Pause and Stop must stay available outside Dots. Allow notifications and keep the Ride controls channel on.")
            OutlinedButton({
                if (Build.VERSION.SDK_INT >= 33 && !canNotify() && (!o.asked ||
                        shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))) {
                    save { it.copy(asked = true) }
                    request.launch(Manifest.permission.POST_NOTIFICATIONS)
                } else {
                    val action = if (getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                        Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS else Settings.ACTION_APP_NOTIFICATION_SETTINGS
                    openSetting(Intent(action).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        .putExtra(Settings.EXTRA_CHANNEL_ID, CHANNEL))
                }
            }, enabled = !notifications) { Text(if (notifications) "Notifications allowed" else "Allow notifications") }
        }
    }

    @Composable private fun StrengthControl(o: Options) {
        Heading("Motion strength")
        Choices(Strength.entries, o.strength, { it.title }) { choice -> save { it.copy(strength = choice) } }
    }

    @Composable private fun Appearance(o: Options) {
        Panel {
            StrengthControl(o)
            Heading("Dot color")
            Choices(Tone.entries, o.tone, { it.title }) { tone -> save { it.copy(tone = tone) } }
            GroupControl(o)
            Adjust("Dots per group", o.dots, 3..6) { n -> save { it.copy(dots = n) } }
            Adjust("Diameter", o.size, 4..10, " dp") { n -> save { it.copy(size = n) } }
            Adjust("Edge fade", o.edgeFade, 8..40, " dp") { n -> save { it.copy(edgeFade = n) } }
            Adjust("Opacity", o.opacity, 20..100, "%") { n -> save { it.copy(opacity = n) } }
            Toggle("Fade when still", o.fade) { on -> save { it.copy(fade = on) } }
        }
        Panel {
            Heading("App theme")
            Choices(Palette.entries, o.palette, { it.title }) { color -> save { it.copy(palette = color) } }
            Note("System follows the phone’s light or dark setting. Dot color stays independent.")
        }
        Panel {
            Toggle("Local diagnostics", o.diagnostics) { on -> save { it.copy(diagnostics = on) } }
            Note("Show live sensor rate, frame interval, temperature status and sensor readiness. Nothing is recorded.")
        }
        TextButton({ save { Options(asked = it.asked, diagnostics = it.diagnostics) } }) {
            Text("Reset appearance")
        }
    }

    @Composable private fun GroupControl(o: Options) {
        Heading("Dot groups")
        Choices(listOf(5, 6), o.groups, { "$it groups" }) { n -> save { it.copy(groups = n) } }
    }

    private var previewReading by mutableStateOf(Reading())
    private var frameMs by mutableIntStateOf(0)
    private var recenter by mutableIntStateOf(0)

    @Composable private fun PreviewControls(o: Options) {
        Heading(when (preview) {
            Preview.STILL -> "Still preview"
            Preview.DEMO -> "Simulated ride"
            Preview.LIVE -> "Live motion"
        })
        Note(when (preview) {
            Preview.STILL -> "Each group sits slightly higher or lower than its neighbors. Try the demo or use live sensors."
            Preview.DEMO -> "The groups travel left, right, down and up. As one leaves the screen, another enters from the opposite edge. This demo uses no sensors."
            Preview.LIVE -> previewReading.cue.hint.ifBlank { "Move the phone gently left, right, up or down. The dots follow your movement and settle when you stop." }
        })
        if (preview == Preview.STILL) {
            Primary("Play slow demo") { preview = Preview.DEMO }
            OutlinedButton({ preview = Preview.LIVE }, Modifier.fillMaxWidth(), enabled = supported) {
                Text(if (supported) "Use live sensors" else "Live sensors unavailable")
            }
        } else {
            Primary("Stop preview") { preview = Preview.STILL }
            if (preview == Preview.LIVE) TextButton({ recenter++ }) { Text("Recenter") }
        }
        if (o.diagnostics && preview == Preview.LIVE)
            Diagnostics(previewReading.hz, frameMs, (previewReading.cue.confidence * 100).roundToInt())
        Panel {
            StrengthControl(o)
            GroupControl(o)
        }
        Panel {
            Heading("A quiet stretch of road")
            Text("Beyond the bend, a line of poplars marks the river. The afternoon sun catches the water between the trunks. In the distance the hills turn a soft blue.")
            Note("Try scrolling and tapping through the dots. This preview stays inside Dots.")
        }
        Safety()
    }

    @Composable private fun PreviewLayer(o: Options, mode: Preview) {
        val layer = remember { CueView(this) }
        val power = getSystemService(PowerManager::class.java)
        // A full-size AndroidView inside Compose obscures sibling semantics
        // from TalkBack. Attach the decorative layer beside the Compose root.
        DisposableEffect(layer) {
            layer.alpha = safeWindowAlpha(getSystemService(android.hardware.input.InputManager::class.java)
                .maximumObscuringOpacityForTouch) ?: .75f
            addContentView(layer, ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT))
            onDispose { (layer.parent as? ViewGroup)?.removeView(layer) }
        }
        SideEffect { layer.options = if (mode == Preview.LIVE) o else o.copy(fade = false) }
        LifecycleResumeEffect(mode, recenter) {
            layer.simulate(mode == Preview.DEMO)
            layer.batterySaver = power.isPowerSaveMode
            var source: SensorSource? = null
            if (mode == Preview.LIVE) {
                previewReading = Reading()
                layer.show(Cue())
                val reader = SensorSource(this@MainActivity, display?.rotation ?: 0, {
                    layer.show(it.cue)
                    if (it.cue.hint != previewReading.cue.hint || it.hz != previewReading.hz ||
                        (it.cue.confidence * 10).toInt() != (previewReading.cue.confidence * 10).toInt()) {
                        previewReading = it
                        frameMs = layer.frameMs
                    }
                }, { preview = Preview.STILL; toast("No usable motion data.") })
                source = reader
                if (!runCatching { reader.start() }.getOrDefault(false)) {
                    reader.close()
                    preview = Preview.STILL
                    toast("Motion sensors unavailable.")
                }
            } else if (mode == Preview.STILL) layer.showStill()
            // A 180° rotation need not recreate the activity.
            val displays = getSystemService(DisplayManager::class.java)
            val listener = object : DisplayManager.DisplayListener {
                override fun onDisplayAdded(id: Int) = Unit
                override fun onDisplayRemoved(id: Int) = Unit
                override fun onDisplayChanged(id: Int) {
                    display?.takeIf { it.displayId == id }?.let { source?.displayRotation = it.rotation }
                }
            }
            if (source != null) displays.registerDisplayListener(listener, null)
            onPauseOrDispose {
                if (source != null) displays.unregisterDisplayListener(listener)
                source?.close()
                layer.simulate(false)
                layer.show(Cue())
                previewReading = Reading()
            }
        }
        LaunchedEffect(mode) {
            while (mode != Preview.STILL) {
                layer.batterySaver = power.isPowerSaveMode
                if (power.currentThermalStatus >= PowerManager.THERMAL_STATUS_SEVERE) {
                    preview = Preview.STILL
                    toast("Preview stopped while the phone cools.")
                    break
                }
                delay(1000)
            }
        }
    }

    @Composable private fun Diagnostics(hz: Int, frame: Int, confidence: Int) {
        val power = getSystemService(PowerManager::class.java)
        val heat = listOf("Normal", "Light", "Moderate", "Severe", "Critical", "Emergency", "Shutdown")
            .getOrNull(power.currentThermalStatus) ?: "Unknown"
        Note("$hz Hz · Last frame $frame ms · Heat: $heat · Sensors $confidence% ready")
    }

    @Composable private fun Information() {
        Safety()
        Panel {
            Heading("How it works")
            Note("The dots move together in the direction your phone moves across the screen. They can cross the entire display and reappear on the other side. Motion sensors detect changes in speed, so the dots settle during steady travel.")
            Note("Dots cannot tell who is driving or always distinguish vehicle motion from hand movement. Use Gentler if the motion feels strong. This comfort aid cannot guarantee relief or medical benefit.")
        }
        Panel {
            Heading("Private by design")
            Note("You start each ride yourself. Dots uses your phone’s built-in motion sensors and saves only preferences. No internet, location, camera, microphone or ride history.")
            Note("The dots hide when the phone locks. Some secure screens block overlays. Pause before banking, signing in or changing permissions.")
        }
        Panel {
            Heading("Quick Settings")
            Note("Edit Quick Settings to add Dots. Tap the tile to open the passenger check or to stop a running ride immediately.")
            if (Build.VERSION.SDK_INT >= 33) OutlinedButton({
                getSystemService(StatusBarManager::class.java).requestAddTileService(
                    ComponentName(this@MainActivity, RideTileService::class.java), "Dots",
                    Icon.createWithResource(this@MainActivity, R.drawable.ic_dots), mainExecutor
                ) { result ->
                    toast(when (result) {
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> "Dots added."
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> "Dots is already available."
                        else -> "You can also add Dots by editing Quick Settings."
                    })
                }
            }) { Text("Add Dots tile") }
        }
    }
}

@Composable private fun Panel(content: @Composable ColumnScope.() -> Unit) {
    Surface(Modifier.fillMaxWidth(), shape = RoundedCornerShape(24.dp), color = MaterialTheme.colorScheme.surfaceContainer) {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
    }
}
@Composable private fun Heading(text: String) = Text(text, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
@Composable private fun Note(text: String) = Text(text, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
@Composable private fun Safety() {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("For passengers only. Never use while driving.", color = MaterialTheme.colorScheme.primary,
            fontWeight = FontWeight.Bold)
        Note("If you feel worse, stop the dots, put your phone down and look outside.")
    }
}
@Composable private fun Primary(label: String, enabled: Boolean = true, click: () -> Unit) {
    Button(click, Modifier.fillMaxWidth().heightIn(min = 54.dp), enabled = enabled) {
        Text(label, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium)
    }
}
@Composable private fun Link(label: String, detail: String, icon: ImageVector, click: () -> Unit) {
    Surface(onClick = click, shape = RoundedCornerShape(22.dp), color = MaterialTheme.colorScheme.surfaceContainer) {
        Row(Modifier.fillMaxWidth().padding(18.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Icon(icon, null, tint = MaterialTheme.colorScheme.primary)
            Column(Modifier.weight(1f)) { Heading(label); Note(detail) }
        }
    }
}
@Composable private fun <T> Choices(items: List<T>, selected: T, label: (T) -> String, choose: (T) -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        for (item in items) FilterChip(item == selected, { choose(item) }, { Text(label(item)) })
    }
}
@Composable private fun Adjust(label: String, current: Int, range: IntRange, unit: String = "", change: (Int) -> Unit) {
    var pending by remember { mutableStateOf<Int?>(null) }
    val value = pending ?: current
    Column {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(label, Modifier.weight(1f))
            Text("$value$unit", color = MaterialTheme.colorScheme.primary)
        }
        Slider(value.toFloat(), { pending = it.roundToInt() }, Modifier.semantics { contentDescription = label },
            valueRange = range.first.toFloat()..range.last.toFloat(),
            steps = range.last - range.first - 1, onValueChangeFinished = {
                pending?.let(change)
                pending = null
            })
    }
}
@Composable private fun Toggle(label: String, value: Boolean, change: (Boolean) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f))
        Switch(value, change, Modifier.semantics { contentDescription = label })
    }
}
