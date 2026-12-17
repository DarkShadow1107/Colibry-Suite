package com.colibry.desktop.ui.screens

import android.content.Intent
import android.content.Context
import android.app.ActivityManager
import android.os.Build
import android.provider.Settings
import android.view.Display
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.Alignment
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.colibry.desktop.MainActivity
import com.colibry.desktop.ColibryDesktopApp
import com.colibry.desktop.display.DisplayObserver
import com.colibry.desktop.engine.EngineState
import com.colibry.desktop.engine.MirrorService
import com.colibry.desktop.linux.DeviceRecommendation
import com.colibry.desktop.linux.DeviceCpuProbe
import com.colibry.desktop.linux.DeviceGpuProbe
import com.colibry.desktop.linux.FedoraDesktopView.ConnectionState
import com.colibry.desktop.linux.LinuxDistro
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
private fun Glass(content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().border(1.dp, Color.White.copy(alpha = .14f), RoundedCornerShape(24.dp))
        .background(Color(0x44314466), RoundedCornerShape(24.dp)).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
}

@Composable
fun HomeScreen(service: MirrorService) {
    val context = LocalContext.current
    val engine = service.engine
    val app = context.applicationContext as ColibryDesktopApp
    val preferences = remember(app) { app.getSharedPreferences("mirror", Context.MODE_PRIVATE) }
    var selectedDistroId by remember {
        mutableStateOf(preferences.getString(MirrorService.EXTRA_DISTRO, LinuxDistro.FEDORA.id))
    }
    var lowerDisplayLoad by remember {
        mutableStateOf(preferences.getBoolean(MirrorService.EXTRA_LOWER_DISPLAY_LOAD, false))
    }
    val busyDistro by app.busyDistro.collectAsStateWithLifecycle()
    val distro = busyDistro ?: LinuxDistro.fromId(selectedDistroId)
    val fedora = app.environments.getValue(distro)
    val status by fedora.status.collectAsStateWithLifecycle()
    val state by engine.state.collectAsStateWithLifecycle()
    val error by engine.error.collectAsStateWithLifecycle()
    val active by engine.activeTarget.collectAsStateWithLifecycle()
    val session = if (state == EngineState.DESKTOP) engine.fedoraDisplay() else null
    val connection = session?.connectionState?.collectAsStateWithLifecycle()?.value
    val inputReady = connection == ConnectionState.READY
    val displays by remember(context) { DisplayObserver(context).observe() }.collectAsStateWithLifecycle(initialValue = emptyList())
    var selectedId by rememberSaveable { mutableStateOf<Int?>(null) }
    var more by rememberSaveable { mutableStateOf(false) }
    var dragging by remember { mutableStateOf(false) }
    var text by remember { mutableStateOf("") }
    val benchmarkScope = rememberCoroutineScope()
    var benchmarkStage by remember { mutableStateOf<String?>(null) }
    var cpuScore by rememberSaveable { mutableStateOf<Double?>(null) }
    var gpuScore by rememberSaveable { mutableStateOf<Double?>(null) }
    var gpuRenderer by rememberSaveable { mutableStateOf<String?>(null) }
    var benchmarkError by rememberSaveable { mutableStateOf<String?>(null) }
    val selected = displays.filter { it.displayId != context.display?.displayId && it.flags and Display.FLAG_PRESENTATION != 0 }
        .let { choices -> choices.firstOrNull { it.displayId == selectedId } ?: choices.firstOrNull() }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    DisposableEffect(engine, lifecycle) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_STOP) { engine.fedoraDisplay()?.cancelDrag(); dragging = false }
        }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer); engine.fedoraDisplay()?.cancelDrag() }
    }
    LaunchedEffect(session, inputReady) {
        if (!inputReady) {
            session?.cancelDrag()
            dragging = false
        }
    }

    fun sendText() {
        if (text.isNotEmpty() && session?.type(text) == true) text = ""
    }

    fun start(action: String, id: Int = -1) {
        try {
            (context as? MainActivity)?.requestNotificationPermission()
            ContextCompat.startForegroundService(context, Intent(context, MirrorService::class.java).apply {
                this.action = action
                putExtra("displayId", id)
                putExtra(MirrorService.EXTRA_DISTRO, distro.id)
                putExtra(MirrorService.EXTRA_LOWER_DISPLAY_LOAD, lowerDisplayLoad)
            })
        } catch (failure: Exception) { engine.reportFailure(failure.message ?: "Could not start the session.") }
    }

    Scaffold(
        modifier = Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(
            Color(0xFF0B1022), Color(0xFF202449), Color(0xFF0A202C)))).imePadding(),
        containerColor = Color.Transparent,
        topBar = {
            if (state == EngineState.DESKTOP) Surface(color = Color(0xFF202449), contentColor = Color.White) {
                Column(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 16.dp, vertical = 8.dp)) {
                    if (!inputReady) {
                        Text(if (connection == ConnectionState.RECONNECTING) "Reconnecting to ${distro.title}…"
                        else "Starting ${distro.title}…", style = MaterialTheme.typography.bodySmall)
                    }
                    OutlinedTextField(text, { text = it.take(4096) }, Modifier.fillMaxWidth(),
                        label = { Text("Type into ${distro.title}") }, singleLine = true,
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
                        keyboardActions = KeyboardActions(onSend = { sendText() }))
                    Row {
                        TextButton(onClick = ::sendText, enabled = inputReady && text.isNotEmpty()) { Text("Send") }
                        TextButton(onClick = { session?.backspace() }, enabled = inputReady) { Text("Backspace") }
                        TextButton(onClick = { session?.type("\n") }, enabled = inputReady) { Text("Enter") }
                        TextButton(onClick = engine::stop) { Text("Stop") }
                    }
                }
            }
        },
    ) { insets ->
    LazyColumn(Modifier.fillMaxSize().padding(insets).consumeWindowInsets(insets),
        contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        if (state != EngineState.DESKTOP) item {
            Text("COLIBRY  /  LINUX", color = Color(0xFF9EDDEB), style = MaterialTheme.typography.labelLarge)
            Spacer(Modifier.height(8.dp))
            Text("Your desktop,\nanywhere.", style = MaterialTheme.typography.headlineLarge, color = Color.White)
            Text("ARM64 Linux on this device or a separate display.", color = Color(0xFFBBC9DC))
        }
        if (state != EngineState.DESKTOP) item {
            Glass {
                Text("01  Choose a display", style = MaterialTheme.typography.titleLarge)
                Text("Use this device, or connect a separate presentation display through Android settings.", style = MaterialTheme.typography.bodyMedium)
                OutlinedButton(onClick = {
                    try { context.startActivity(Intent(Settings.ACTION_CAST_SETTINGS)) }
                    catch (_: Exception) {
                        try { context.startActivity(Intent(Settings.ACTION_DISPLAY_SETTINGS)) }
                        catch (_: Exception) { engine.reportFailure("Display settings are unavailable on this device.") }
                    }
                }) { Text("Connect wireless display") }
                if (selected == null) Text("No compatible separate display connected.", color = Color(0xFFFFCF98))
                displays.filter { it.displayId != context.display?.displayId && it.flags and Display.FLAG_PRESENTATION != 0 }.forEach { target ->
                    FilterChip(selected = selected?.displayId == target.displayId,
                        onClick = { selectedId = target.displayId }, label = { Text(target.name) })
                }
            }
        }
        if (state != EngineState.DESKTOP) item {
            Glass {
                Text("02  Choose a Linux desktop", style = MaterialTheme.typography.titleLarge)
                Text("Install any combination. Each keeps its own packages and files; one desktop or setup runs at a time.")
                LinuxDistro.entries.forEach { option ->
                    val optionStatus by app.environments.getValue(option).status.collectAsStateWithLifecycle()
                    val detail = when {
                        optionStatus.graphicsInstalled -> " • Ready"
                        optionStatus.installed -> " • Base saved"
                        optionStatus.hasData -> " • Recovery needed"
                        else -> ""
                    }
                    FilterChip(selected = option == distro, enabled = busyDistro == null && state == EngineState.IDLE,
                        onClick = {
                            selectedDistroId = option.id
                            preferences.edit().putString(MirrorService.EXTRA_DISTRO, option.id).apply()
                        },
                        label = { Text("${option.title} ${option.release} · ${option.desktop}$detail") })
                }
                Text("Compatibility: Firefox's content sandbox and shared-memory sealing are disabled, and the extra image-decoder sandbox may be disabled. These reduce protection; use only trusted websites, images and software.", style = MaterialTheme.typography.bodySmall, color = Color(0xFFFFCF98))
                Text("Linux uses Android’s network and media output. Pair Bluetooth speakers, mice or keyboards in Android settings and select the media output there.", style = MaterialTheme.typography.bodySmall)
                TextButton(onClick = {
                    try { context.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS)) }
                    catch (_: Exception) { engine.reportFailure("Bluetooth settings are unavailable on this device.") }
                }) { Text("Open Bluetooth settings") }
                when {
                    !fedora.supported -> Text("This build needs the bundled ARM64 Linux runtime.")
                    status.operation != null -> {
                        Text(status.operation.orEmpty())
                        val progress = status.progressPercent
                        Text(status.progressLabel ?: "Preparing…")
                        if (progress != null) {
                            Text(String.format(java.util.Locale.US, "%.2f%%", progress))
                            LinearProgressIndicator(progress = { (progress / 100.0).toFloat().coerceIn(0f, 1f) }, modifier = Modifier.fillMaxWidth())
                            Text("Progress for this stage, not the entire installation.", style = MaterialTheme.typography.bodySmall)
                        } else {
                            LinearProgressIndicator(Modifier.fillMaxWidth())
                            Text("Progress is unavailable for this stage.", style = MaterialTheme.typography.bodySmall)
                        }
                        Text(status.output.trimEnd().lineSequence().lastOrNull().orEmpty().takeLast(180),
                            style = MaterialTheme.typography.bodySmall)
                        TextButton(onClick = fedora::stop) { Text("Stop setup") }
                    }
                    !status.graphicsInstalled -> {
                        Text(if (status.hasData && !status.installed)
                            "An incomplete ${distro.title} installation was found. Open recovery options below to manage it."
                            else if (status.installed) "The ${distro.title} base is saved. Complete ${distro.desktop} setup using the existing installation."
                            else "Download ${distro.title} ARM64 with ${distro.desktop}. Internet and at least ${distro.storageGb} GB free are required.")
                        Button(onClick = { start(MirrorService.ACTION_INSTALL) },
                            enabled = busyDistro == null && state == EngineState.IDLE && (!status.hasData || status.installed)) {
                            Text(if (status.installed) "Complete ${distro.title} installation" else "Install ${distro.title}")
                        }
                    }
                    else -> {
                        Text("${distro.title} is ready.")
                        Button(onClick = {
                            context.startActivity(Intent(context, com.colibry.desktop.LinuxScreenActivity::class.java)
                                .putExtra("distro", distro.id)
                                .putExtra(MirrorService.EXTRA_LOWER_DISPLAY_LOAD, lowerDisplayLoad))
                        }, enabled = state == EngineState.IDLE && busyDistro == null) {
                            Text("Start ${distro.title} on this device")
                        }
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Switch(checked = lowerDisplayLoad, onCheckedChange = {
                                lowerDisplayLoad = it
                                preferences.edit().putBoolean(MirrorService.EXTRA_LOWER_DISPLAY_LOAD, it).apply()
                            })
                            Column {
                                Text("Lower display load")
                                Text("Use a 720 px short edge on this device. External displays keep the existing 1280×800 limit.",
                                    style = MaterialTheme.typography.bodySmall)
                            }
                        }
                        Button(onClick = { selected?.let { start(MirrorService.ACTION_FEDORA, it.displayId) } },
                            enabled = selected != null && state == EngineState.IDLE && busyDistro == null) { Text("Start ${distro.title}") }
                    }
                }
                status.error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
                error?.let { Text(it, color = MaterialTheme.colorScheme.error); TextButton(onClick = engine::clearError) { Text("Dismiss") } }
            }
        }
        if (state != EngineState.DESKTOP) item {
            Glass {
                val memory = remember {
                    ActivityManager.MemoryInfo().also {
                        context.getSystemService(ActivityManager::class.java).getMemoryInfo(it)
                    }.totalMem
                }
                val recommendation = remember(memory, cpuScore) { DeviceRecommendation.assess(memory, cpuScore) }
                Text("Device guidance", style = MaterialTheme.typography.titleLarge)
                Text("Android-reported RAM: ${String.format(java.util.Locale.US, "%.1f", memory.toDouble() / (1024L * 1024 * 1024))} GiB")
                Text("SoC: ${Build.SOC_MANUFACTURER} ${Build.SOC_MODEL}")
                Text("Suggested: ${recommendation.suggestion}")
                Text(recommendation.explanation, style = MaterialTheme.typography.bodySmall)
                TextButton(enabled = benchmarkStage == null && busyDistro == null, onClick = {
                    benchmarkStage = "Testing CPU…"
                    benchmarkError = null
                    cpuScore = null
                    gpuScore = null
                    gpuRenderer = null
                    benchmarkScope.launch {
                        try {
                            cpuScore = withContext(Dispatchers.Default) { DeviceCpuProbe.measure().millionsPerSecond }
                            benchmarkStage = "Testing GPU…"
                            val gpu = withContext(Dispatchers.Default) { DeviceGpuProbe.measure() }
                            gpuScore = gpu.passesPerSecond
                            gpuRenderer = gpu.renderer
                        } catch (cancelled: CancellationException) {
                            throw cancelled
                        } catch (failure: Exception) {
                            benchmarkError = "${if (cpuScore == null) "CPU" else "GPU"} test unavailable: ${failure.message ?: "unknown error"}"
                        } finally {
                            benchmarkStage = null
                        }
                    }
                }) { Text(benchmarkStage ?: "Run CPU & GPU tests") }
                cpuScore?.let {
                    Text(String.format(java.util.Locale.US, "CPU sample: %.2f million iterations/s", it))
                }
                gpuScore?.let {
                    Text(String.format(java.util.Locale.US, "GPU sample: %.1f render passes/s", it))
                    Text(gpuRenderer.orEmpty(), style = MaterialTheme.typography.bodySmall)
                    Text("512×512 offscreen OpenGL ES on Android. Linux guest graphics acceleration is separate.", style = MaterialTheme.typography.bodySmall)
                }
                if (cpuScore != null) Text("Short workload samples. Results vary with temperature and device load.",
                    style = MaterialTheme.typography.bodySmall)
                benchmarkError?.let { Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall) }
            }
        }
        if (state == EngineState.DESKTOP) item {
            Glass {
                Text("${distro.title} · ${active?.name.orEmpty()}", style = MaterialTheme.typography.titleLarge)
                Text("Phone touchpad", style = MaterialTheme.typography.titleMedium)
                Text("Move with one finger. Tap to click, two-finger tap to right-click, or scroll with two fingers.", style = MaterialTheme.typography.bodySmall)
                Box(Modifier.fillMaxWidth().height(220.dp).background(Color.White.copy(alpha = .09f), RoundedCornerShape(18.dp))
                    .pointerInput(session, inputReady) {
                        if (!inputReady) return@pointerInput
                        awaitEachGesture {
                            awaitFirstDown()
                            var moved = false
                            var two = false
                            var accumulated = Offset.Zero
                            do {
                                val event = awaitPointerEvent()
                                if (event.changes.any { it.isConsumed }) return@awaitEachGesture
                                val pressed = event.changes.count { it.pressed }
                                if (pressed > 1) two = true
                                var pan = event.calculatePan()
                                if (!moved) {
                                    accumulated += pan
                                    if (accumulated.getDistance() <= viewConfiguration.touchSlop) continue
                                    pan = accumulated
                                }
                                if (pan.getDistance() > 0) {
                                    moved = true
                                    if (pressed > 1) session?.scroll(pan.y / 18f)
                                    else if (!two) session?.move(pan.x * 2.2f, pan.y * 2.2f)
                                    event.changes.forEach { it.consume() }
                                }
                            } while (event.changes.any { it.pressed })
                            if (!moved) { session?.click(two); dragging = false }
                        }
                    })
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(selected = dragging, enabled = inputReady,
                        onClick = { dragging = !dragging; session?.drag(dragging) }, label = { Text("Drag") })
                    TextButton(enabled = inputReady, onClick = { session?.click(); dragging = false }) { Text("Click") }
                    TextButton(enabled = inputReady, onClick = { session?.click(true); dragging = false }) { Text("Right click") }
                }
                Text("A Bluetooth mouse can work when Android routes it to the external display. The touchpad works while this screen is open.", style = MaterialTheme.typography.bodySmall)
            }
        }
        item {
            TextButton(onClick = { more = !more }) { Text(if (more) "Hide recovery options" else "${distro.title} recovery & backups") }
            if (more) key(distro) { FedoraPanel(fedora, null) }
            Text("Chromecast and screen-mirroring receivers do not necessarily provide a separate display. Screen-off behavior depends on your phone and receiver.", style = MaterialTheme.typography.bodySmall, color = Color(0xFFB3BDD1))
        }
    }
    }
}
