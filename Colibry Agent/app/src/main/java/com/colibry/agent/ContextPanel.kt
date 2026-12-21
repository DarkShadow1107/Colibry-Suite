package com.colibry.agent

import android.os.Build
import android.os.PowerManager
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable fun ModelIndicator(vm: AgentModel, controls: Boolean = false) {
    val state by Engine.status.collectAsState()
    val scope = rememberCoroutineScope()
    val title = state.pack?.title ?: vm.selected?.title ?: "Model"
    Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically, horizontalArrangement = gap) {
        Text("$title · ${state.phase.label}" + if (state.pack == null) "" else " · ${state.backend}", Modifier.weight(1f),
            color = if (state.phase == ModelPhase.ACTIVE) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
            style = MaterialTheme.typography.bodySmall)
        if (controls && state.phase == ModelPhase.IDLE) {
            TextButton(onClick = { scope.launch { Engine.unload() } }, enabled = !vm.busy) { Text("Unload") }
        }
    }
}

@Composable fun ContextPanel(vm: AgentModel, pack: Pack) {
    val c = LocalContext.current
    var tokens by remember(pack) { mutableIntStateOf(pack.preference(c)) }
    var confirm by remember { mutableStateOf<Int?>(null) }
    var memory by remember { mutableStateOf(c.memory()) }
    var thermal by remember { mutableIntStateOf(0) }
    var compare by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        while (true) {
            memory = c.memory()
            thermal = c.getSystemService(PowerManager::class.java).currentThermalStatus
            delay(1000)
        }
    }
    val available = (memory.availMem - memory.threshold).coerceAtLeast(0)
    val automatic = autoContext(memory.totalMem, available, pack)
    val active = if (tokens == 0) automatic else tokens
    val reserve = contextReserve(active, pack.audio)
    val safe = !memory.lowMemory && available >= reserve && thermal < PowerManager.THERMAL_STATUS_SEVERE
    val heat = listOf("Normal", "Light", "Moderate", "Severe", "Critical", "Emergency", "Shutdown").getOrNull(thermal) ?: "Unknown"
    AlertDialog(onDismissRequest = { if (!vm.busy) vm.contextPanel = false },
        title = { Text("Context & device") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = gap) {
                Text("${Build.MANUFACTURER} ${Build.MODEL} · Android ${Build.VERSION.RELEASE}")
                Hint("${Build.SOC_MANUFACTURER} ${Build.SOC_MODEL} · ${Runtime.getRuntime().availableProcessors()} CPU cores · $heat")
                Text("${sizeLabel(memory.totalMem)} usable · ${sizeLabel(memory.availMem)} available",
                    style = MaterialTheme.typography.titleSmall)
                LinearProgressIndicator(progress = {
                    (1f - memory.availMem.toFloat() / memory.totalMem.coerceAtLeast(1L)).coerceIn(0f, 1f)
                }, modifier = Modifier.fillMaxWidth())
                Hint("RAM used by Android and all apps")
                ModelIndicator(vm, controls = true)
                if (snapdragon()) {
                    var mode by remember(vm.busy) { mutableStateOf(c.backendMode()) }
                    Text("Inference processor", style = MaterialTheme.typography.titleMedium)
                    Row(horizontalArrangement = gap) {
                        BackendMode.entries.forEach { choice ->
                            FilterChip(mode == choice, {
                                mode = choice
                                c.prefs.edit().putString("backendMode", choice.name)
                                    .putBoolean("adreno", choice != BackendMode.CPU).remove("gpuRecovery").apply()
                            }, { Text(choice.label) }, enabled = !vm.busy)
                        }
                    }
                    val winner = if (c.prefs.getBoolean(pack.speedKey(), false)) "Adreno" else "CPU"
                    Hint("Auto: $winner for text, Adreno for images when available. CPU fallback applies if memory or driver support is insufficient.")
                    TextButton({ vm.compareProcessors(pack) }, enabled = !vm.busy && !c.hot() &&
                        !c.prefs.getBoolean("gpuRecovery", false)) { Text("Compare CPU and Adreno") }
                    Hint("Two local text runs at 4K. Auto uses Adreno for text if it generates at least 10% faster.")
                    c.prefs.getString("report.${pack.speedKey()}", null)?.let { Hint(it) }
                }
                HorizontalDivider()
                Text("${pack.title} · ${pack.maxContext} token limit", color = MaterialTheme.colorScheme.primary)
                FilterChip(tokens == 0, { tokens = 0 }, { Text("Auto · ${automatic.contextLabel()} now") }, enabled = !vm.busy)
                for (row in contextTiers.chunked(3)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        for (tier in row) {
                            FilterChip(tokens == tier, { tokens = tier }, { Text(tier.contextLabel()) },
                                enabled = !vm.busy && tier <= pack.maxContext, modifier = Modifier.weight(1f))
                        }
                        repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
                Hint("$active tokens · estimated free RAM needed: ${sizeLabel(reserve)} above Android’s reserve. Larger windows can slow replies.")
                if (!safe && !vm.busy) Text("Cool the phone or free more memory before testing.", color = MaterialTheme.colorScheme.error)
                if (pack.audio) Hint("192K and 256K require the Text model.")
                if (vm.busy) {
                    val view = LocalView.current
                    DisposableEffect(view) {
                        val wasAwake = view.keepScreenOn
                        view.keepScreenOn = true
                        onDispose { view.keepScreenOn = wasAwake }
                    }
                    val s = vm.trialStats
                    if (s != null && s.prompt > 0) LinearProgressIndicator(
                        progress = { (s.prompt + s.decoded).toFloat() / s.capacity }, modifier = Modifier.fillMaxWidth())
                    else LinearProgressIndicator(Modifier.fillMaxWidth())
                    Text("${vm.status} · ${s?.prompt ?: 0} / ${s?.capacity ?: active} tokens")
                } else {
                    Text("Test this window", style = MaterialTheme.typography.titleMedium)
                    Hint("Quick allocates the window and generates a short reply. Fill processes a synthetic prompt near the limit.")
                    Row(horizontalArrangement = gap) {
                        OutlinedButton({ vm.testWindow(pack, active, false) }, enabled = safe) { Text("Quick") }
                        OutlinedButton({ confirm = active }, enabled = safe) { Text("Fill") }
                    }
                    val last = vm.testResult.ifBlank { c.prefs.getString("last.${pack.contextKey()}", null).orEmpty() }
                    if (last.isNotEmpty()) Hint(last)
                    val results = remember(pack, last) {
                        contextTiers.flatMap { tier ->
                            listOf(false, true).mapNotNull { fill -> c.prefs.getString("test.${pack.contextKey()}.$tier.$fill", null) }
                        }
                    }
                    if (results.size > 1) {
                        TextButton({ compare = !compare }) { Text(if (compare) "Hide comparison" else "Compare tests (${results.size})") }
                        if (compare) for (result in results) {
                            HorizontalDivider()
                            Hint(result)
                        }
                    }
                }
            }
        }, confirmButton = {
            if (vm.busy) TextButton(onClick = vm::stop) { Text("Stop test") }
            else Button({ vm.applyWindow(pack, tokens) }, enabled = safe || tokens == 0) { Text("Use ${if (tokens == 0) "Auto" else tokens.contextLabel()}") }
        }, dismissButton = { TextButton({ vm.contextPanel = false }, enabled = !vm.busy) { Text("Close") } })
    confirm?.let { size ->
        Confirm("Fill ${size.contextLabel()}?", "This runs real inference on synthetic text. It can take up to two hours, heat the phone and drain the battery. Keep Agent open. You can stop at any time.",
            "Start", { confirm = null }) { confirm = null; vm.testWindow(pack, size, true) }
    }
}

@Composable fun WindowButton(vm: AgentModel) {
    val pack = vm.selected ?: return
    val c = LocalContext.current
    val label = remember(pack, vm.contextVersion, vm.status) { pack.window(c).contextLabel() }
    TextButton(onClick = { vm.contextPanel = true }, enabled = !vm.busy, contentPadding = PaddingValues(horizontal = 8.dp)) {
        Icon(Icons.Rounded.Memory, null, Modifier.size(18.dp))
        Spacer(Modifier.width(5.dp))
        Text(label)
    }
}
