package com.colibry.agent

import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.Image
import kotlinx.coroutines.*

@Composable fun ModelPage(vm: AgentModel, activity: MainActivity) {
    val transfer by Transfers.state.collectAsState()
    var pending by remember { mutableStateOf<Pack?>(null) }
    var remove by remember { mutableStateOf<Pack?>(null) }
    var partial by remember { mutableStateOf(false) }
    var notices by remember { mutableStateOf(false) }
    var probe by remember { mutableStateOf("") }
    var refresh by remember { mutableIntStateOf(0) }
    val problems = remember(transfer, vm.status, refresh) { activity.compatibility() }
    val free = remember(transfer, vm.status, refresh) { activity.noBackupFilesDir.usableSpace }
    val controls = !vm.busy && transfer.pack == null
    LaunchedEffect(Unit) {
        if (problems.isEmpty()) {
            val ms = withContext(Dispatchers.Default) { runCatching { Native.probe() }.getOrNull() }
            probe = if (ms == null) "Probe unavailable." else "ARM compute and memory probe: $ms ms."
        }
    }
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = gap, contentPadding = PaddingValues(bottom = 26.dp)) {
        item {
            Panel {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                    Image(painterResource(R.drawable.colibry_launcher_art), "Agent", Modifier.size(60.dp))
                    Column(Modifier.weight(1f)) {
                        Heading("Local models")
                        Hint("Choose Text for writing, Audio for Live or Omni for Live with images.")
                    }
                }
                Text("Android ${Build.VERSION.RELEASE} · ${Build.SUPPORTED_ABIS.firstOrNull()}")
                Hint("${Build.SOC_MANUFACTURER} ${Build.SOC_MODEL} · ${sizeLabel(activity.memory().totalMem)} usable RAM\n${sizeLabel(free)} free storage")
                ModelIndicator(vm, controls = true)
                Hint("Models load on demand. Unloading frees the model and keeps its files installed.")
                if (vm.selected != null) OutlinedButton({ vm.contextPanel = true }, enabled = controls) { Text("Test context & device") }
                if (!referenceChip()) Hint("Unverified processor. Minimum: Snapdragon 8+ Gen 1 or equivalent. Performance needs review.")
                if (probe.isNotEmpty()) Hint(probe)
                if (!activity.largeDevice) Hint("12 GB RAM recommended for voice and camera.")
                problems.forEach { Text(it, color = MaterialTheme.colorScheme.error) }
                if (problems.isNotEmpty()) TextButton(onClick = { refresh++ }) { Text("Recheck device") }
            }
        }
        if (transfer.message.isNotBlank() && transfer.pack == null) item { Text(transfer.message, color = MaterialTheme.colorScheme.primary) }
        if (vm.busy) item { Text(vm.status) }
        items(catalog, key = { it.id }) { pack ->
            val installed = pack.current(activity) != null
            val active = installed && vm.selectedId == pack.id
            val paused = pack.partial(activity).exists()
            val outdated = activity.prefs.contains("pack.${pack.id}") && !installed
            Panel {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                    Icon(when {
                        pack.vision -> Icons.Rounded.CameraAlt
                        pack.audio -> Icons.Rounded.GraphicEq
                        else -> Icons.Rounded.EditNote
                    }, null, tint = MaterialTheme.colorScheme.primary)
                    Text(pack.title, Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                    if (active) Icon(Icons.Rounded.Check, "Selected", tint = MaterialTheme.colorScheme.primary)
                }
                Text(pack.detail)
                if (installed) Hint(if (active) "Installed · Selected" else "Installed")
                Hint("${sizeLabel(pack.size)} · Q4_K_M · up to ${pack.maxContext.contextLabel()} · ${if (pack.audio) "Model + required projector" else "Text model"}")
                if (pack.vision) Hint("Used by Ask Agent in Colibry Browser, regardless of your Chat selection.")
                if (transfer.pack == pack) {
                    LinearProgressIndicator(progress = { transfer.done.toFloat() / transfer.total }, modifier = Modifier.fillMaxWidth())
                    Text("${transfer.message} · ${transfer.done * 100 / transfer.total}%")
                    OutlinedButton(onClick = { Transfers.pause(activity) }) { Text("Pause") }
                } else {
                    if (!installed || paused) Hint("${sizeLabel((free - pack.remaining(activity)).coerceAtLeast(0))} free after download")
                    Row(Modifier.horizontalScroll(rememberScrollState()), verticalAlignment = Alignment.CenterVertically) {
                        if (installed) Button(onClick = { vm.choose(pack) }, enabled = controls) { Text(if (active) "Active · Chat" else "Use") }
                        TextButton(onClick = { pending = pack }, enabled = controls && problems.isEmpty()) {
                            Text(when {
                                paused -> "Resume"
                                installed -> "Repair"
                                outdated -> "Update"
                                else -> "Download"
                            })
                        }
                        if (installed || outdated) Action(Icons.Rounded.Delete, "Delete pack", controls) { partial = false; remove = pack }
                    }
                    if (paused) TextButton(onClick = { partial = true; remove = pack }, enabled = controls) { Text("Cancel and discard partial files") }
                }
            }
        }
        item {
            TextButton(onClick = { notices = true }) { Text("Model and runtime licenses") }
            Hint("One Liquid AI model stays loaded at a time. License restrictions apply to commercial use.")
        }
    }
    pending?.let { pack ->
        val wifi = remember(pack) { activity.onWifi() }
        AlertDialog(onDismissRequest = { pending = null }, title = { Text("Download ${pack.title}?") }, text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = gap) {
                Text("Hugging Face · ${sizeLabel(pack.remaining(activity))} remaining")
                if (!wifi) Text("This allows mobile or metered data. Carrier charges may apply.", color = MaterialTheme.colorScheme.primary)
                pack.files.forEach { Hint("${it.name}\n${sizeLabel(it.size)}") }
                Text("By continuing, confirm you can use the LFM Open License v1.0. Commercial use is subject to its revenue threshold.")
                TextButton(onClick = { notices = true }) { Text("Read license offline") }
                TextButton(onClick = {
                    val url = "${pack.repo}/blob/${pack.revision}/LICENSE"
                    runCatching { activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
                }) { Text("Open license on Hugging Face") }
            }
        }, confirmButton = { TextButton(onClick = { pending = null; activity.download(pack, !wifi) }) { Text(if (wifi) "Use Wi-Fi" else "Allow data") } },
            dismissButton = { TextButton(onClick = { pending = null }) { Text("Cancel") } })
    }
    remove?.let { pack ->
        var wipe by remember { mutableStateOf(false) }
        AlertDialog(onDismissRequest = { remove = null }, title = { Text(if (partial) "Discard download?" else "Delete ${pack.title}?") },
            text = { Column {
                Text(if (partial) "Any installed version stays available." else "You will need to download this pack again to use it.")
                if (!partial) Row(verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(wipe, { wipe = it }); Text("Also erase all chats, documents, projects and memory")
                }
            } }, confirmButton = { TextButton(onClick = { vm.deletePack(pack, partial, wipe); remove = null }) { Text("Delete") } },
            dismissButton = { TextButton(onClick = { remove = null }) { Text("Keep") } })
    }
    if (notices) {
        val body = remember { listOf("LFM-LICENSE.txt", "llama-LICENSE.txt", "runtime-notices.txt",
            "Arm-Apache-2.0.txt", "Arm-BSD-3-Clause.txt", "WebRTC-VAD-LICENSE.txt").joinToString("\n\n") { name ->
            "$name\n" + activity.assets.open(name).bufferedReader().use { it.readText() }
        } }
        AlertDialog(onDismissRequest = { notices = false }, title = { Text("Licenses") },
            text = { SelectionContainer { Text(body, Modifier.verticalScroll(rememberScrollState())) } },
            confirmButton = { TextButton(onClick = { notices = false }) { Text("Close") } })
    }
}

@Composable fun HistoryPage(vm: AgentModel, activity: MainActivity) {
    var rename by remember { mutableStateOf<Session?>(null) }
    var query by remember { mutableStateOf("") }
    var project by remember { mutableStateOf(vm.session.project) }
    var remove by remember { mutableStateOf<Session?>(null) }
    val filtered by produceState(vm.sessions, query, vm.sessions) {
        val all = vm.sessions
        val q = query.trim()
        if (q.isEmpty()) value = all else {
            delay(180)
            value = withContext(Dispatchers.Default) { all.filter { ensureActive(); it.matches(q) } }
        }
    }
    Column(Modifier.fillMaxSize(), verticalArrangement = gap) {
        SearchField(query, "Search chats and projects", { query = it.take(160) })
        LazyColumn(Modifier.weight(1f), verticalArrangement = gap, contentPadding = PaddingValues(bottom = 22.dp)) {
            if (query.isBlank()) item {
                OutlinedTextField(project, { project = it.take(80) }, Modifier.fillMaxWidth(), shape = soft,
                    label = { Text("Project name (optional)") }, singleLine = true)
                Row(Modifier.horizontalScroll(rememberScrollState())) {
                    TextButton(onClick = { vm.openSession(Session(project = project.trim())) }) { Text("New chat") }
                    TextButton(onClick = { vm.openSession(temp = true) }) { Text("Temporary") }
                    TextButton(onClick = { vm.projectName = project; vm.page = Page.SETTINGS }) { Text("Instructions") }
                }
            }
            if (filtered.isEmpty()) item { Hint(if (query.isBlank()) "Your saved conversations will appear here." else "No matches. Try a shorter search.") }
            else item { Hint("${filtered.size} saved · ${filtered.count { it.task.isNotBlank() }} with Work plans") }
            for ((group, chats) in filtered.groupBy { it.project }) {
                item { TextButton(onClick = { project = group; query = "" }) { Text("${group.ifBlank { "Personal" }} · ${chats.size}") } }
                items(chats, key = { it.id }) { item ->
                    Panel {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(if (item.task.isBlank()) Icons.Rounded.ChatBubbleOutline else Icons.Rounded.Description, null)
                            TextButton(onClick = { vm.openSession(item) }, modifier = Modifier.weight(1f)) { Text(item.title, Modifier.fillMaxWidth()) }
                            Action(Icons.Rounded.Edit, "Rename session") { rename = item }
                            Action(Icons.Rounded.FileDownload, "Export session with sources") { activity.export(item.markdown()) }
                            Action(Icons.Rounded.DeleteOutline, "Delete conversation") { remove = item }
                        }
                        if (item.id.startsWith("browser:")) {
                            Hint("Browser · ${item.turns.size} turns · ${item.sources.firstOrNull().orEmpty()}")
                        } else Hint("${item.turns.size} turns · ${item.steps.size} work steps" +
                            if (item.images.isNotEmpty()) " · ${item.images.size} photos" else "")
                    }
                }
            }
        }
    }
    rename?.let { item ->
        var title by remember(item.id) { mutableStateOf(item.title) }
        AlertDialog(onDismissRequest = { rename = null }, title = { Text("Rename session") },
            text = { OutlinedTextField(title, { title = it.take(100) }, singleLine = true, label = { Text("Name") }) },
            confirmButton = { TextButton({ vm.rename(item.id, title.trim()); rename = null }, enabled = title.isNotBlank()) { Text("Save") } },
            dismissButton = { TextButton({ rename = null }) { Text("Cancel") } })
    }
    remove?.let { Confirm("Delete conversation?", it.title + if (it.images.isEmpty()) "" else "\nThis also deletes its saved photos.",
        "Delete", { remove = null }) { vm.remove(it); remove = null } }
}

@Composable fun PersonalityPicker(vm: AgentModel) {
    var showChoices by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
        Column(Modifier.weight(1f)) {
            Text("Personality", style = MaterialTheme.typography.titleMedium)
            Hint(vm.personality.description)
        }
        TextButton({ showChoices = true }, enabled = !vm.busy) {
            Text(vm.personality.label)
            Icon(Icons.Rounded.ExpandMore, "Choose personality")
        }
    }
    if (showChoices) AlertDialog(
        onDismissRequest = { showChoices = false },
        title = { Text("Personality") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Hint("Shapes the wording and pauses in the next reply. Preview your voice to hear it.")
                Column(Modifier.selectableGroup().padding(top = 8.dp)) {
                    for (option in Personality.entries) {
                        val selected = option == vm.personality
                        Row(Modifier.fillMaxWidth().selectable(selected, role = Role.RadioButton) {
                            vm.choosePersonality(option)
                            showChoices = false
                        }.padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                            RadioButton(selected, onClick = null)
                            Column(Modifier.weight(1f)) {
                                Text(option.label, style = MaterialTheme.typography.titleMedium)
                                Hint(option.description)
                            }
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton({ showChoices = false }) { Text("Cancel") } }
    )
}

@Composable fun SettingsPage(vm: AgentModel, activity: MainActivity) {
    var memory by remember(vm.memory) { mutableStateOf(vm.memory) }
    var exportMemory by remember { mutableStateOf(false) }
    var forget by remember { mutableStateOf(false) }
    var project by remember { mutableStateOf(vm.projectName.ifBlank { vm.session.project }) }
    var instructions by remember(project) { mutableStateOf(vm.instructions[project.trim()].orEmpty()) }
    var erase by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = gap) {
        Panel {
            PersonalityPicker(vm)
            HorizontalDivider()
            VoicePreference(vm)
            HorizontalDivider()
            PausePreference(vm)
        }
        ThemePicker(vm)
        Panel {
            Heading("Private memory")
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                Text("Use saved memory", Modifier.weight(1f))
                Switch(vm.memoryEnabled, vm::useMemory)
            }
            Hint(if (vm.memoryEnabled) "Personal notes and project instructions are encrypted on this device. Temporary chats skip both."
                else "Notes and project instructions are kept, but excluded from new prompts. Existing conversations stay unchanged.")
            OutlinedTextField(memory, { if (it.length <= MEMORY_LIMIT) memory = it }, Modifier.fillMaxWidth(),
                label = { Text("Personal notes") }, placeholder = { Text("Preferences, goals or details to remember") },
                supportingText = { Text("${memory.length} / $MEMORY_LIMIT") }, minLines = 3, maxLines = 7)
            Row(Modifier.horizontalScroll(rememberScrollState())) {
                TextButton(onClick = activity::importMemory) { Text("Import") }
                TextButton(onClick = { exportMemory = true }, enabled = vm.memory.isNotBlank()) { Text("Export saved notes") }
                TextButton(onClick = { forget = true }, enabled = vm.memory.isNotBlank() || memory.isNotBlank()) { Text("Clear") }
            }
            Hint("Import notes from another assistant as text, Markdown or a JSON memory list. Review them before saving.")
            HorizontalDivider()
            Text("Project instructions", style = MaterialTheme.typography.titleMedium)
            if (vm.instructions.isNotEmpty()) LazyRow(horizontalArrangement = gap) {
                items(vm.instructions.keys.sorted()) { name ->
                    FilterChip(project == name, { project = name }, { Text(name) })
                }
            }
            OutlinedTextField(project, { project = it.take(80) }, Modifier.fillMaxWidth(), label = { Text("Project") }, singleLine = true)
            if (project.isNotBlank()) OutlinedTextField(instructions, { instructions = it.take(1000) }, Modifier.fillMaxWidth(),
                label = { Text("Instructions for this project") }, maxLines = 5)
            Button(onClick = { vm.savePreferences(memory, project.trim(), instructions); vm.notice = "Memory updated." },
                enabled = memory != vm.memory || instructions != vm.instructions[project.trim()].orEmpty()) { Text("Save memory") }
        }
        Panel {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                Text("Save Live transcripts", Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                Switch(vm.liveHistory, vm::saveLiveHistory)
            }
            Hint("Save completed turns in encrypted History. Audio and images stay out of transcripts. Temporary chats always skip history.")
        }
        ToolPreferences(vm)
        Panel {
            Heading("Local inference")
            ModelIndicator(vm, controls = true)
            OutlinedButton({ vm.contextPanel = true }, enabled = !vm.busy && vm.selected != null) { Text("Context & device tests") }
            TextButton(onClick = vm::models, enabled = !vm.busy) { Text("Manage models and licenses") }
        }
        TextButton(onClick = activity::assistant) { Text("Choose Android assistant") }
        TextButton(onClick = { erase = true }, enabled = !vm.busy) { Text("Erase history, documents and memory", color = MaterialTheme.colorScheme.error) }
        Hint("Colibry Agent · ${BuildConfig.VERSION_NAME} · llama.cpp v1.2.0\nModel updates are delivered through signed app releases.")
        Spacer(Modifier.height(20.dp))
    }
    vm.importedMemory?.let { notes ->
        val merged = listOf(memory, notes).filter { it.isNotBlank() }.joinToString("\n")
        AlertDialog(onDismissRequest = { vm.importedMemory = null }, title = { Text("Review imported notes") },
            text = { Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = gap) {
                Hint("Change the draft below, then choose Save memory to apply it.")
                if (merged.length > MEMORY_LIMIT) Hint("Too long to append. Shorten your notes or replace the draft.")
                Text(notes)
            } }, confirmButton = {
                TextButton(onClick = { memory = merged; vm.importedMemory = null }, enabled = merged.length <= MEMORY_LIMIT) { Text("Append") }
            }, dismissButton = {
                Row {
                    TextButton(onClick = { vm.importedMemory = null }) { Text("Cancel") }
                    TextButton(onClick = { memory = notes; vm.importedMemory = null }) { Text("Replace draft") }
                }
            })
    }
    if (exportMemory) Confirm("Export saved notes?", "The file will contain unencrypted personal notes. Project instructions and chats are excluded.",
        "Export", { exportMemory = false }) { exportMemory = false; activity.export(vm.memory, filename = "Colibry memory.txt") }
    if (forget) Confirm("Clear personal notes?", "Remove the draft and saved personal notes. Project instructions and existing chats stay unchanged.",
        "Clear", { forget = false }) { forget = false; memory = ""; vm.savePreferences("", "", "") }
    if (erase) Confirm("Erase local history?", "This permanently removes all saved chats, photos, documents, drafts, projects and memory entries. Model files stay installed.",
        "Erase", { erase = false }) { erase = false; vm.clearHistory() }
}
