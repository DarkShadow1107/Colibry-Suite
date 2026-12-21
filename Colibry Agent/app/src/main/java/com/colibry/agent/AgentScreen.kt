package com.colibry.agent

import android.content.ClipData
import android.content.ClipboardManager
import android.graphics.BitmapFactory
import android.widget.TextView
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import io.noties.markwon.Markwon
import io.noties.markwon.AbstractMarkwonPlugin
import io.noties.markwon.MarkwonConfiguration
import io.noties.markwon.ext.tables.TablePlugin

val colors = listOf(0xFFC6AAFF, 0xFF67E6BD, 0xFFFFB459, 0xFFFF79BC, 0xFFFFFFFF)
val paletteNames = listOf("Midnight Aurora", "Emerald Abyss", "Solar Flare", "Cyberpunk Neon", "Nothing Phone")
private val backgrounds = listOf(0xFF0D0E19, 0xFF071410, 0xFF121212, 0xFF120216, 0xFF000000)
private val surfaces = listOf(0xFF1B1C2A, 0xFF112A22, 0xFF242424, 0xFF2D1033, 0xFF191919)
private val highlights = listOf(0xFF78E7FF, 0xFFC4FA87, 0xFFFF9574, 0xFF00FFE0, 0xFFFF615A)
val gap = Arrangement.spacedBy(10.dp)
val soft = RoundedCornerShape(22.dp)

@Composable fun ThemePicker(vm: AgentModel) {
    Panel(Modifier.selectableGroup()) {
        Heading("Themes")
        for ((i, name) in paletteNames.withIndex()) {
            val chosen = vm.theme == i
            Row(Modifier.fillMaxWidth().background(Color(backgrounds[i]), soft)
                .border(1.dp, if (chosen) Color(colors[i]) else Color.Transparent, soft)
                .selectable(chosen, role = Role.RadioButton) {
                    vm.theme = i
                    vm.app.prefs.edit().putInt("theme", i).apply()
                }.padding(12.dp), horizontalArrangement = gap, verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.background(Color(surfaces[i]), RoundedCornerShape(12.dp)).padding(8.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Box(Modifier.size(28.dp, 7.dp).background(Color(highlights[i]), soft))
                    Box(Modifier.padding(start = 12.dp).size(24.dp, 7.dp).background(Color(colors[i]), soft))
                }
                Text(name, Modifier.weight(1f), color = Color.White)
                RadioButton(chosen, onClick = null, colors = RadioButtonDefaults.colors(selectedColor = Color(colors[i])))
            }
        }
    }
}

@Composable fun Action(icon: ImageVector, label: String, enabled: Boolean = true, onClick: () -> Unit) {
    IconButton(onClick = onClick, enabled = enabled) { Icon(icon, label) }
}
@Composable fun Panel(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Surface(modifier.fillMaxWidth(), shape = soft, color = MaterialTheme.colorScheme.surfaceContainer) {
        Column(Modifier.padding(16.dp), verticalArrangement = gap, content = content)
    }
}
@Composable fun Heading(text: String) = Text(text, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
@Composable fun Hint(text: String) = Text(text, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
@Composable fun Confirm(title: String, body: String, action: String, dismiss: () -> Unit, yes: () -> Unit) {
    AlertDialog(onDismissRequest = dismiss, title = { Text(title) },
        text = { SelectionContainer { Text(body, Modifier.verticalScroll(rememberScrollState())) } },
        confirmButton = { TextButton(onClick = yes) { Text(action) } },
        dismissButton = { TextButton(onClick = dismiss) { Text("Cancel") } })
}

@Composable fun AgentScreen(vm: AgentModel, activity: MainActivity) {
    val theme = vm.theme
    val scheme = darkColorScheme(primary = Color(colors[theme]), onPrimary = Color(0xFF100F10),
        secondary = Color(highlights[theme]), secondaryContainer = Color(highlights[theme]), onSecondaryContainer = Color.Black,
        background = Color(backgrounds[theme]), surface = Color(backgrounds[theme]), surfaceContainer = Color(surfaces[theme]),
        onSurface = Color(0xFFF8F7FF), onSurfaceVariant = Color(0xFFBFBDC3),
        outlineVariant = Color.White.copy(alpha = .12f), surfaceContainerHigh = Color(surfaces[theme]))
    MaterialTheme(colorScheme = scheme) {
        val snacks = remember { SnackbarHostState() }
        val main = vm.page == Page.CHAT || vm.page == Page.WORK
        val live = vm.page == Page.LIVE
        BackHandler(enabled = !main || vm.busy || (vm.page == Page.WORK && vm.showPlan && vm.document == null)) {
            when {
                live -> vm.endLive()
                vm.busy -> vm.stop()
                vm.page == Page.WORK && vm.showPlan -> vm.returnToConversation()
                else -> vm.page = if (vm.page == Page.MODELS) vm.beforeModels else vm.beforeLibrary
            }
        }
        LaunchedEffect(vm.notice) {
            if (vm.notice.isNotBlank()) {
                snacks.showSnackbar(vm.notice, duration = SnackbarDuration.Short)
                vm.notice = ""
            }
        }
        val picture by SnapshotService.snapshot.collectAsState()
        vm.incoming?.let { (text, files) ->
            if (vm.selected != null && !vm.busy && vm.ready) {
                Confirm("Open shared content?", "${files.size} files\n${text.take(300)}\n\nStart a temporary chat? Any unsent input will be replaced.",
                    "Open", { vm.incoming = null }) { vm.acceptShare() }
            }
        }
        LaunchedEffect(picture) {
            picture?.let {
                if (live && vm.enabled("screen")) vm.attach(it.copy(origin = "screen"))
                SnapshotService.snapshot.value = null
            }
        }
        Scaffold(snackbarHost = { SnackbarHost(snacks) }, modifier = Modifier.imePadding()) { insets ->
            Column(Modifier.fillMaxSize().padding(insets).padding(horizontal = 14.dp)) {
                Row(Modifier.fillMaxWidth().heightIn(min = 60.dp), verticalAlignment = Alignment.CenterVertically) {
                    if (main) {
                        Action(Icons.Rounded.Menu, "Chats and projects", !vm.busy && !vm.dirty) { vm.library(Page.HISTORY) }
                        TextButton(onClick = vm::models, enabled = !vm.busy && !vm.dirty, modifier = Modifier.weight(1f)) {
                            val runtime by Engine.status.collectAsState()
                            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(vm.selected?.title ?: "Choose model", maxLines = 1, overflow = TextOverflow.Ellipsis)
                                if (vm.selected != null) Text(
                                    if (runtime.pack == vm.selected) "${runtime.phase.label} · ${runtime.backend}" else ModelPhase.UNLOADED.label,
                                    style = MaterialTheme.typography.labelSmall)
                            }
                            Icon(Icons.Rounded.ExpandMore, null)
                        }
                        Action(Icons.Rounded.EditNote, if (vm.page == Page.WORK) "New task" else "New chat", !vm.busy && !vm.dirty) {
                            val mode = vm.page
                            vm.openSession(Session(project = vm.session.project), vm.temporary)
                            vm.page = mode
                        }
                        Action(Icons.Rounded.Settings, "Settings", !vm.busy && !vm.dirty) { vm.library(Page.SETTINGS) }
                    } else {
                        Action(Icons.Rounded.ArrowBack, "Back", !vm.busy || live) {
                            if (live) vm.endLive() else vm.page = if (vm.page == Page.MODELS) vm.beforeModels else vm.beforeLibrary
                        }
                        Heading(vm.page.name.lowercase().replaceFirstChar { it.uppercase() })
                        Spacer(Modifier.weight(1f))
                        if (live) Button(onClick = { vm.endLive() }, colors = ButtonDefaults.buttonColors(containerColor = scheme.error, contentColor = scheme.onError)) { Text("End") }
                        if (vm.page == Page.MODELS) Action(Icons.Rounded.Settings, "Settings", !vm.busy) { vm.library(Page.SETTINGS) }
                    }
                }
                if (!vm.ready) { LinearProgressIndicator(Modifier.fillMaxWidth()); return@Column }
                if (vm.contextPanel) vm.selected?.let { ContextPanel(vm, it) }
                vm.browserReview?.takeIf { vm.visible }?.let { review ->
                    val skip = { vm.finishBrowser(review, null) }
                    val preview = review.preview
                    AlertDialog(onDismissRequest = skip,
                        title = { Text(if (preview == null) "Read an open tab?" else "Use this page in Work?") },
                        text = { Column(Modifier.verticalScroll(rememberScrollState())) {
                            Text(review.url)
                            if (preview == null) {
                                Text("Direct reading was blocked. A matching regular tab is open in Colibry Browser. Read its text here for review? It may include personal details.")
                                review.saved?.let { Text("Saved excerpt: ${it.date}") }
                            } else {
                                Text(if (vm.temporary) "This copy stays in this temporary request."
                                    else "Work can save a relevant excerpt in encrypted history for reuse with this link.")
                                Text(preview)
                            }
                        } },
                        confirmButton = {
                            if (review.saved != null) TextButton({ vm.finishBrowser(review, false) }) { Text("Use saved") }
                            TextButton({ vm.finishBrowser(review, true) }) { Text(if (preview == null) "Review tab" else "Use text") }
                        },
                        dismissButton = { TextButton(skip) { Text("Skip Browser") } })
                }
                vm.queryReview?.let { query ->
                    val extra = if (vm.page == Page.WORK && vm.enabled("link")) " Work also reads up to three public pages." else ""
                    Confirm("Check public sources?", "Send these keywords to ${vm.reviewProviders}?$extra\n\n$query",
                        "Search", { vm.answerReview(false) }) { vm.answerReview(true) }
                }
                vm.newFile?.let { NewFileDialog(vm, it) }
                if (vm.showDocuments && vm.canEdit) AlertDialog(onDismissRequest = { vm.showDocuments = false },
                    text = { Column(Modifier.verticalScroll(rememberScrollState())) { FileShelf(vm) } },
                    confirmButton = { TextButton({ vm.showDocuments = false }) { Text("Close") } })
                if (main) {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Row(Modifier.background(scheme.surfaceContainer, CircleShape).padding(3.dp)) {
                            for (p in listOf(Page.CHAT, Page.WORK)) {
                                val active = vm.page == p
                                Surface(onClick = { vm.page = p }, enabled = !vm.busy && !vm.dirty, shape = CircleShape,
                                    color = if (active) scheme.primary.copy(alpha = .16f) else Color.Transparent) {
                                    Text(if (p == Page.CHAT) "Chat" else "Work", Modifier.padding(horizontal = 16.dp, vertical = 9.dp),
                                        style = MaterialTheme.typography.labelLarge, color = if (active) scheme.primary else scheme.onSurfaceVariant)
                                }
                            }
                        }
                        Spacer(Modifier.weight(1f))
                        WindowButton(vm)
                    }
                }
                Box(Modifier.weight(1f)) {
                    when (vm.page) {
                        Page.MODELS -> ModelPage(vm, activity)
                        Page.HISTORY -> HistoryPage(vm, activity)
                        Page.SETTINGS -> SettingsPage(vm, activity)
                        Page.LIVE -> VoicePage(vm, activity)
                        Page.CHAT -> ChatPage(vm, activity)
                        Page.WORK -> if (vm.showPlan || vm.document != null) WorkPage(vm, activity) else ChatPage(vm, activity)
                    }
                }
                if (main) Composer(vm, activity)
            }
        }
    }
}

@Composable fun Attachments(vm: AgentModel) {
    if (vm.sources.isEmpty() || vm.pending.isNotBlank()) return
    val count = vm.sources.count { it.image }
    var preview by remember { mutableStateOf<Source?>(null) }
    var clearing by remember { mutableStateOf(false) }
    if (clearing) Confirm("Remove all photos?", "This also deletes this session’s saved copies. Earlier replies stay in the conversation.",
        "Remove", { clearing = false }) {
        clearing = false
        vm.removeImages(vm.sources.filter { it.image })
    }
    preview?.let { source ->
        val bitmap by produceState<android.graphics.Bitmap?>(null, source) {
            value = runCatching { vm.previewImage(source) }.getOrNull()
        }
        AlertDialog(onDismissRequest = { preview = null }, title = { Text(source.name) }, text = {
            Column(verticalArrangement = gap) {
                bitmap?.let { Image(it.asImageBitmap(), source.name, Modifier.fillMaxWidth().heightIn(max = 300.dp)) }
                Hint(if (source.savedKey != null) "Removing this image also deletes its saved copy from this session."
                    else if (vm.temporary) "Available only in this temporary session." else "Saved with this session after sending.")
                TextButton({ vm.removeImages(listOf(source)); preview = null }) { Text("Remove image") }
            }
        }, confirmButton = {
            Button({ vm.input = "${vm.input.trimEnd()} ${source.name} ".trimStart(); preview = null }) { Text("Mention in message") }
        }, dismissButton = { TextButton({ preview = null }) { Text("Close") } })
    }
    if (count > 1) Row(verticalAlignment = Alignment.CenterVertically) {
        Text("$count photos", Modifier.weight(1f).padding(start = 8.dp), style = MaterialTheme.typography.labelLarge)
        if (count >= 4) FilterChip(vm.detailedPhotos, { vm.detailedPhotos = !vm.detailedPhotos },
            { Text(if (vm.detailedPhotos) "Detailed" else "Quick scan") }, enabled = !vm.busy)
        TextButton({ clearing = true }, enabled = !vm.busy) { Text("Clear photos") }
    }
    LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        vm.clip?.let { clip ->
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Action(Icons.Rounded.PlayArrow, "Play voice clip", !vm.busy, vm::playClip)
                    InputChip(selected = true, enabled = !vm.busy, onClick = { vm.sources = vm.sources - clip },
                        label = { Text(clip.name) }, trailingIcon = { Icon(Icons.Rounded.Close, "Remove recording") })
                }
            }
        }
        items(vm.sources.filterNot { it.origin == "recording" }) { source ->
            val numbered = source.image && source.number > 0
            InputChip(selected = true, enabled = !vm.busy, onClick = {
                if (numbered) preview = source else vm.sources = vm.sources - source
            }, label = { Text(source.name.take(28)) }, trailingIcon = {
                if (numbered) Icon(Icons.Rounded.Image, "Preview ${source.name}")
                else Icon(Icons.Rounded.Close, "Remove ${source.name}")
            })
        }
    }
}

@Composable private fun Composer(vm: AgentModel, activity: MainActivity) {
    if (vm.selected == null) {
        Button(onClick = vm::models, modifier = Modifier.fillMaxWidth()) { Text("Choose a local model") }
        return
    }
    var menu by remember { mutableStateOf(false) }
    val palette = MaterialTheme.colorScheme
    if (menu) ToolSheet(vm, activity) { menu = false }
    val editing = vm.page == Page.WORK && vm.document != null
    var addLink by remember { mutableStateOf(false) }
    if (addLink && vm.page == Page.WORK && vm.enabled("link")) {
        val initial = pastedLink(vm.input)?.let { runCatching { workUrl(it) }.getOrNull() }
        AddLinkDialog(vm, initial?.takeUnless { it in vm.workLinks }.orEmpty()) { addLink = false }
    }
    val clip = vm.clip != null
    val links = vm.page == Page.WORK && vm.hasWorkLinks
    val send = vm.input.isNotBlank() || clip || (!editing && (links || vm.sources.any { it.image }))
    val prompt = when {
        editing -> "Describe your edit…"
        clip -> "Add a message or send the clip"
        links -> "Ask a question or send to summarize"
        vm.sources.any { it.image } -> "Ask about the photos or send to describe"
        vm.page == Page.WORK && vm.showPlan -> "Describe a task"
        else -> "Message Agent"
    }
    Surface(Modifier.padding(vertical = 8.dp).fillMaxWidth(), shape = RoundedCornerShape(28.dp),
        color = palette.surfaceContainer, border = BorderStroke(1.dp, palette.outlineVariant)) {
        Column(Modifier.padding(horizontal = 8.dp, vertical = 6.dp)) {
            if (vm.page == Page.WORK && vm.pending.isBlank()) WorkLinks(vm)
            Attachments(vm)
            if (vm.session.images.isNotEmpty() && vm.selected?.vision != true) Hint("Switch to Omni to use the saved photos.")
            if (vm.sources.any { it.image } && !vm.busy) {
                Hint(if (vm.temporary) "Tap an image to preview or mention it. Temporary photos stay in this session."
                    else "Tap an image to preview, mention or remove it. Sent photos are saved with the session.")
            }
            if (vm.clip != null && vm.selected?.audio != true) Hint("Switch to Audio or Omni to send the recording.")
            if (vm.recording) RecordingWave(vm) else {
                BasicTextField(vm.input, { vm.input = it.take(128000) },
                    Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 10.dp), maxLines = 5,
                    textStyle = MaterialTheme.typography.bodyLarge.copy(color = palette.onSurface),
                    cursorBrush = SolidColor(palette.primary), decorationBox = { inner ->
                        Box {
                            if (vm.input.isEmpty()) Hint(prompt)
                            inner()
                        }
                    })
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (vm.busy) {
                    if (vm.recording) {
                        Action(Icons.Rounded.Close, "Discard recording") { vm.stop() }
                        Text("Recording clip", Modifier.weight(1f))
                        FilledIconButton(onClick = activity::recordClip) { Icon(Icons.Rounded.Check, "Attach recording") }
                    } else {
                        CircularProgressIndicator(Modifier.padding(12.dp).size(20.dp), strokeWidth = 2.dp)
                        Text(vm.status, Modifier.weight(1f), maxLines = 2, overflow = TextOverflow.Ellipsis)
                        FilledIconButton(onClick = vm::stop) { Icon(Icons.Rounded.Stop, "Stop") }
                    }
                } else {
                    Action(Icons.Rounded.Add, "Tools and attachments") { menu = true }
                    if (vm.page == Page.WORK && vm.enabled("link")) {
                        Action(Icons.Rounded.Link, "Add a link") { addLink = true }
                    }
                    Spacer(Modifier.weight(1f))
                    if (vm.clip == null) Action(Icons.Rounded.Mic, "Record audio clip", onClick = activity::recordClip)
                    if (send) {
                        Action(Icons.Rounded.GraphicEq, "Start Live", !vm.dirty, activity::startLive)
                        FilledIconButton(onClick = { vm.send(); if (vm.busy) activity.requestReplyAlerts() }, enabled = !vm.dirty) {
                            Icon(Icons.Rounded.ArrowUpward, if (editing) "Propose edit" else "Send")
                        }
                    } else Button(onClick = activity::startLive, enabled = !vm.dirty, contentPadding = PaddingValues(horizontal = 14.dp)) {
                        Icon(Icons.Rounded.GraphicEq, null)
                        Spacer(Modifier.width(5.dp))
                        Text("Live")
                    }
                }
            }
        }
    }
}

@Composable fun Markdown(text: String) {
    val c = LocalContext.current
    // No remote images, WebView, executable markup or automatic link handling.
    val markwon = remember {
        Markwon.builder(c).usePlugin(TablePlugin.create(c)).usePlugin(object : AbstractMarkwonPlugin() {
            override fun configureConfiguration(builder: MarkwonConfiguration.Builder) {
                builder.linkResolver { _, _ -> }
            }
        }).build()
    }
    val color = MaterialTheme.colorScheme.onSurface.toArgb()
    AndroidView(factory = {
        TextView(it).apply { textSize = 16f; setLineSpacing(0f, 1.18f); setTextIsSelectable(true) }
    }, update = { view ->
        view.setTextColor(color)
        if (view.tag != text) {
            markwon.setMarkdown(view, text)
            view.movementMethod = android.text.method.ArrowKeyMovementMethod.getInstance()
            view.tag = text
        }
    }, modifier = Modifier.fillMaxWidth())
}

@Composable fun RequestAttachments(vm: AgentModel, images: List<Source>, urls: List<String>) {
    if (images.isEmpty() && urls.isEmpty()) return
    var preview by remember { mutableStateOf<Source?>(null) }
    LazyRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End)) {
        items(images) { source ->
            val bitmap by produceState<android.graphics.Bitmap?>(null, source) {
                value = runCatching { vm.previewImage(source) }.getOrNull()
            }
            Column(Modifier.clickable(enabled = !vm.busy) { preview = source }) {
                bitmap?.let { Image(it.asImageBitmap(), source.name, Modifier.size(88.dp)) }
                Text(source.name, style = MaterialTheme.typography.labelSmall)
            }
        }
        items(urls.distinct()) { url ->
            SelectionContainer { Text(url, Modifier.widthIn(max = 220.dp), maxLines = 3,
                overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.labelMedium) }
        }
    }
    preview?.let { source ->
        val bitmap by produceState<android.graphics.Bitmap?>(null, source) {
            value = runCatching { vm.previewImage(source) }.getOrNull()
        }
        AlertDialog(onDismissRequest = { preview = null }, title = { Text(source.name) }, text = {
            Column {
                bitmap?.let { Image(it.asImageBitmap(), source.name, Modifier.fillMaxWidth().heightIn(max = 300.dp)) }
                TextButton({ vm.removeImages(listOf(source)); preview = null }) { Text("Delete from session") }
            }
        }, confirmButton = {
            Button({ vm.input = "${vm.input.trimEnd()} ${source.name} ".trimStart(); preview = null },
                enabled = vm.selected?.vision == true) { Text("Mention in message") }
        }, dismissButton = { TextButton({ preview = null }) { Text("Close") } })
    }
}

@Composable private fun QuestionBubble(vm: AgentModel, question: String, images: List<Source>, refs: List<String> = emptyList()) {
    Row(Modifier.fillMaxWidth().padding(start = 36.dp, top = 12.dp, bottom = 10.dp), horizontalArrangement = Arrangement.End) {
        Surface(shape = RoundedCornerShape(22.dp, 22.dp, 6.dp, 22.dp), color = MaterialTheme.colorScheme.surfaceContainer) {
            Column(Modifier.padding(horizontal = 17.dp, vertical = 12.dp)) {
                val sites = pastedLinks(question) + refs.filter { it.startsWith("Link: ") }.map { it.removePrefix("Link: ") }
                RequestAttachments(vm, images, sites.ifEmpty {
                    refs.filter { it.startsWith("[Web ") }.mapNotNull { it.lines().getOrNull(1) }
                })
                SelectionContainer { Text(question) }
            }
        }
    }
}

@Composable private fun ChatPage(vm: AgentModel, activity: MainActivity) {
    val list = rememberLazyListState()
    val turns = vm.session.turns
    var follow by remember { mutableStateOf(true) }
    LaunchedEffect(list) {
        snapshotFlow { list.isScrollInProgress to list.canScrollForward }.collect { (scrolling, more) ->
            if (scrolling) follow = !more
        }
    }
    LaunchedEffect(vm.pending) { if (vm.pending.isNotEmpty()) follow = true }
    LaunchedEffect(turns.size, vm.stream, vm.pending) {
        if (follow && (turns.isNotEmpty() || vm.pending.isNotBlank())) {
            withFrameNanos { }
            list.scrollToItem((list.layoutInfo.totalItemsCount - 1).coerceAtLeast(0))
        }
    }
    LazyColumn(state = list, modifier = Modifier.fillMaxSize(), verticalArrangement = gap, contentPadding = PaddingValues(vertical = 12.dp)) {
        if (vm.session.project.isNotBlank() || vm.temporary) item { Hint(if (vm.temporary) "Temporary · History off" else vm.session.project) }
        if (turns.isEmpty() && vm.pending.isBlank()) item {
            Column(Modifier.fillMaxWidth().padding(vertical = 28.dp), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = gap) {
                Box(Modifier.size(100.dp).background(Brush.radialGradient(listOf(MaterialTheme.colorScheme.primary.copy(.2f), Color.Transparent))),
                    contentAlignment = Alignment.Center) {
                    Image(painterResource(R.drawable.colibry_launcher_art), "Agent", Modifier.size(70.dp))
                }
                Text("How can I help?", style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.SemiBold)
                Hint("${vm.personality.label} · Runs on your phone")
                Spacer(Modifier.height(6.dp))
                if (!vm.busy) Surface(shape = soft, color = MaterialTheme.colorScheme.surfaceContainer) {
                    Column {
                        if (vm.canEdit) ToolRow(Icons.Rounded.Description, "Work on a document", "Create, revise or reopen a file") {
                            vm.page = Page.WORK
                            vm.showDocuments = true
                        }
                        if (vm.enabled("read")) ToolRow(Icons.Rounded.AttachFile, "Analyze files", "Choose files from your phone") { activity.attach() }
                        if (vm.selected?.audio == true) ToolRow(Icons.Rounded.GraphicEq, "Talk live", "Hands-free with ${vm.activeVoice.label}") { activity.startLive() }
                        else ToolRow(Icons.Rounded.Memory, "Explore models", "Add voice and vision") { vm.models() }
                    }
                }
                if (!vm.temporary) TextButton(onClick = {
                    val mode = vm.page
                    vm.openSession(temp = true)
                    vm.page = mode
                }, enabled = !vm.busy) { Text("Start temporary chat") }
            }
        }
        itemsIndexed(turns) { index, turn ->
            Column(verticalArrangement = gap) {
                QuestionBubble(vm, turn.question, vm.imagesFor(turn), turn.refs)
                var evidence by remember(turn) { mutableStateOf(false) }
                val tools = remember(turn) { toolSummary(turn.refs) }
                if (tools.isNotBlank()) TextButton({ evidence = !evidence }) {
                    Icon(Icons.Rounded.CheckCircle, null, Modifier.size(16.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(tools, maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
                Markdown(turn.answer)
                turn.usage?.let { usage ->
                    if (usage.stopReason.isNotEmpty()) {
                        Hint("Partial reply · ${usage.stopReason}")
                        if (index == turns.lastIndex) TextButton({
                            vm.input = "Continue the last answer from where it stopped. Give only the missing information."
                        }, enabled = !vm.busy && vm.input.isBlank()) { Text("Continue reply") }
                    }
                    var expanded by remember(turn) { mutableStateOf(false) }
                    TextButton({ expanded = !expanded }) {
                        Text(if (expanded) usage.label else
                            "${usage.prompt + usage.decoded} / ${usage.capacity} tokens · ${usage.previous} prior turns" +
                                if (usage.omitted > 0) " · Compacted" else "")
                    }
                }
                Row(Modifier.horizontalScroll(rememberScrollState()), verticalAlignment = Alignment.CenterVertically) {
                    Action(Icons.Rounded.ContentCopy, "Copy") {
                        activity.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("Agent", turn.answer))
                    }
                    if (vm.selected?.audio == true) Action(Icons.Rounded.VolumeUp, "Read aloud", !vm.busy) { vm.readAloud(turn.answer) }
                    if (vm.page == Page.CHAT && "draft" in vm.planTools) Action(Icons.Rounded.Description, "Continue in Work", !vm.busy) {
                        vm.continueInWork(turn)
                    }
                    if (vm.canEdit) Action(Icons.Rounded.NoteAdd, "Make document", !vm.busy) { vm.createFile(turn.answer) }
                    Action(Icons.Rounded.Edit, "Edit in branch", !vm.busy) { vm.branch(index, false) }
                    Action(Icons.Rounded.Refresh, "Retry in branch", !vm.busy) { vm.branch(index, true) }
                    Action(Icons.Rounded.CallSplit, "Branch here", !vm.busy) {
                        vm.branch(index, retry = false, includeAnswer = true)
                    }
                    if (turn.refs.isNotEmpty()) TextButton(onClick = { evidence = !evidence }) {
                        Text(if (evidence) "Hide sources" else "Sources (${turn.refs.size})")
                    }
                }
                if (evidence) {
                    var visible by remember(turn) { mutableIntStateOf(6) }
                    turn.refs.take(visible).forEach { SourceReference(it, activity) }
                    if (visible < turn.refs.size) TextButton({ visible += 6 }) { Text("More sources (${turn.refs.size - visible})") }
                }
            }
        }
        if (vm.pending.isNotBlank()) item {
            val links = if (vm.page == Page.WORK) vm.workLinks.map { "Link: $it" } else emptyList()
            QuestionBubble(vm, vm.pending, vm.pendingImages, links)
        }
        if (vm.stream.isNotBlank()) item { Markdown(vm.stream) }
        vm.stats?.let { s ->
            if (vm.pending.isNotBlank()) item {
                LinearProgressIndicator(progress = { (s.prompt + s.decoded).toFloat() / s.capacity }, modifier = Modifier.fillMaxWidth())
                Hint(s.label)
            }
        }
        item { Spacer(Modifier.height(2.dp)) }
    }
}

@Composable private fun VoicePage(vm: AgentModel, activity: MainActivity) {
    val capture by SnapshotService.status.collectAsState()
    val active = vm.busy && vm.preview == null
    val colors = MaterialTheme.colorScheme
    val view = LocalView.current
    if (active) DisposableEffect(view) {
        val previous = view.keepScreenOn
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = previous }
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = gap,
        horizontalAlignment = Alignment.CenterHorizontally) {
        Hint("${vm.activeVoice.label} · ${vm.personality.label} · ${if (vm.savingLive) "Saving transcript" else "Temporary"}")
        ModelIndicator(vm)
        val pulse = if (active) rememberInfiniteTransition(label = "Live").animateFloat(
            initialValue = .55f, targetValue = 1f,
            animationSpec = infiniteRepeatable(tween(if (vm.speaking) 540 else 980), RepeatMode.Reverse), label = "Voice").value else .35f
        val accent = if (vm.speaking) colors.secondary else colors.primary
        val action = when {
            vm.recording -> "Send this turn"
            active && vm.handsFree -> "Interrupt and listen"
            active -> "Interrupt"
            else -> "Resume Live"
        }
        Box(Modifier.size(164.dp).background(Brush.radialGradient(listOf(accent.copy(.55f * pulse), Color.Transparent))),
            contentAlignment = Alignment.Center) {
            Canvas(Modifier.fillMaxSize()) {
                drawCircle(accent.copy(alpha = .14f), radius = size.minDimension * (.36f + pulse * .09f))
                drawCircle(accent.copy(alpha = .2f), radius = size.minDimension * (.32f + (vm.levels.lastOrNull() ?: 0f) * .1f))
            }
            FilledIconButton(onClick = activity::talk, enabled = !vm.muted && vm.preview == null,
                modifier = Modifier.size(92.dp), colors = IconButtonDefaults.filledIconButtonColors(containerColor = accent, contentColor = colors.onPrimary)) {
                Icon(when {
                    vm.recording -> Icons.Rounded.GraphicEq
                    active -> Icons.Rounded.Stop
                    else -> Icons.Rounded.PlayArrow
                }, action, Modifier.size(42.dp))
            }
        }
        val waiting = vm.recording && vm.handsFree && vm.quietMs >= 400
        Heading(if (waiting) "Still listening" else vm.liveState)
        if (vm.recording) RecordingWave(vm)
        if (vm.recording && vm.handsFree) {
            LinearProgressIndicator(progress = { (vm.quietMs.toFloat() / vm.replyPause.ms).coerceIn(0f, 1f) },
                modifier = Modifier.fillMaxWidth(.7f))
        }
        Hint(when {
            vm.muted -> "Unmute to continue"
            waiting -> "Sending in %.1f s · Keep talking to continue".format((vm.replyPause.ms - vm.quietMs).coerceAtLeast(0) / 1000f)
            vm.recording && vm.handsFree -> "Pause for ${vm.replyPause.label} or tap to send"
            vm.preview != null -> "Playing a voice sample"
            else -> "Tap to ${action.lowercase()}"
        })
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
            if (active) OutlinedButton(onClick = vm::interrupt) { Text("Pause") }
            OutlinedButton(onClick = {
                vm.muted = !vm.muted
                vm.interrupt()
                if (!vm.muted) activity.talk()
            }, enabled = vm.preview == null) { Text(if (vm.muted) "Unmute" else "Mute") }
        }
        val hearing = vm.liveState in listOf("Listening", "Transcribing")
        if (hearing && vm.stream.isNotBlank()) Panel { Hint("Listening"); Text(vm.stream) }
        if (vm.captions.isNotBlank()) Panel {
            Hint("You")
            SelectionContainer { Text(vm.captions) }
            if (vm.liveState == "Processing" || vm.reply.isNotBlank()) {
                HorizontalDivider()
                Hint("Agent")
                SelectionContainer { Text(if (vm.liveState == "Processing") vm.stream.ifBlank { "Thinking…" } else vm.reply) }
            }
            TextButton(onClick = { vm.endLive(true) }) { Text("Send to Work") }
        }
        if (!active) Panel {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Hands-free", Modifier.weight(1f))
                Switch(checked = vm.handsFree, onCheckedChange = { vm.handsFree = it })
            }
            if (vm.handsFree) PausePreference(vm)
            HorizontalDivider()
            PersonalityPicker(vm)
            HorizontalDivider()
            VoicePreference(vm)
        }
        if (vm.selected?.vision == true) {
            Attachments(vm)
            Row(Modifier.horizontalScroll(rememberScrollState())) {
                if (vm.enabled("camera")) TextButton(onClick = { vm.interrupt(); activity.photo() }) { Text("Camera") }
                if (capture.isNotEmpty()) TextButton(onClick = vm::stopCapture) { Text("Stop sharing") }
                else if (vm.enabled("screen")) TextButton(onClick = { vm.interrupt(); activity.capture() }) { Text("Share one frame") }
            }
            if (capture.isNotEmpty()) Hint(capture)
            vm.sources.firstOrNull { it.image }?.data?.let { bytes ->
                val bitmap = remember(bytes) { BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap() }
                if (bitmap != null) Image(bitmap, "Shared image", Modifier.height(124.dp))
            }
        }
        Spacer(Modifier.height(16.dp))
    }
}
