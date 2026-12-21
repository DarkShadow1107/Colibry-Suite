package com.colibry.agent

import android.content.Intent
import android.net.Uri
import android.os.SystemClock
import androidx.compose.animation.core.*
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

@Composable fun ToolRow(icon: ImageVector, title: String, description: String, click: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = click).padding(horizontal = 16.dp, vertical = 13.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        Icon(icon, null, tint = MaterialTheme.colorScheme.primary)
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.titleMedium)
            Hint(description)
        }
        Icon(Icons.Rounded.ChevronRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable fun ToolSheet(vm: AgentModel, activity: MainActivity, close: () -> Unit) {
    ModalBottomSheet(onDismissRequest = close, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = MaterialTheme.colorScheme.surfaceContainer) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(bottom = 16.dp)) {
            Text("Tools", Modifier.padding(horizontal = 16.dp), style = MaterialTheme.typography.titleLarge)
            if (vm.page == Page.CHAT && !vm.temporary && vm.engines.isNotEmpty()) {
                Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Web search in Chat")
                        Hint("Review each query before it leaves this phone.")
                    }
                    Switch(vm.chatSearch, vm::allowChatSearch, enabled = !vm.busy)
                }
            }
            if (vm.enabled("read")) ToolRow(Icons.Rounded.AttachFile, "Add files", "Choose files from this device") { close(); activity.attach() }
            if (vm.enabled("camera")) ToolRow(Icons.Rounded.CameraAlt, "Camera", if (vm.selected?.vision == true) "Add a snapshot" else "Requires Omni") {
                close(); if (vm.selected?.vision == true) activity.photo() else vm.models()
            }
            HorizontalDivider()
            if (vm.page == Page.WORK && vm.canEdit && !vm.dirty) {
                ToolRow(Icons.Rounded.Description, "Documents", "Create, reopen or revise a file") { close(); vm.showDocuments = true }
            }
            if (vm.page == Page.WORK && vm.document == null && vm.planTools.isNotEmpty()) {
                ToolRow(Icons.Rounded.EditNote, if (vm.showPlan) "Back to conversation" else "Multi-step task",
                    if (vm.showPlan) "Continue chatting with tools" else "Review a plan, search projects or prepare Android actions") {
                    close()
                    if (vm.showPlan) vm.returnToConversation() else vm.showPlan = true
                }
            }
            if (!vm.dirty) ToolRow(Icons.Rounded.GraphicEq, "Live conversation", "Listen and reply hands-free") { close(); activity.startLive() }
            HorizontalDivider()
            ToolRow(Icons.Rounded.Memory, "Context & device", "Choose a window or run a local test") { close(); vm.contextPanel = true }
            ToolRow(Icons.Rounded.FileDownload, "Export conversation", "Save a Markdown copy") { close(); activity.export(vm.session.markdown()) }
            if (!vm.dirty) ToolRow(Icons.Rounded.Settings, "Settings", "Manage tools, personality and voices") { close(); vm.library(Page.SETTINGS) }
        }
    }
}

@Composable fun SourceReference(text: String, activity: MainActivity) {
    val parts = remember(text) { text.split('\n', limit = 3) }
    val url = if (text.startsWith("[Web ")) parts.getOrNull(1)?.takeIf { it.startsWith("https://") } else null
    val body = if (url == null) text else parts.getOrNull(2).orEmpty()
    var expanded by remember(text) { mutableStateOf(false) }
    HorizontalDivider()
    if (url != null) {
        SelectionContainer { Text(parts.first(), style = MaterialTheme.typography.titleSmall) }
        SelectionContainer { Hint(url) }
    }
    SelectionContainer { Text(if (expanded || body.length <= 320) body else body.take(320) + "…",
        style = MaterialTheme.typography.bodyMedium) }
    if (body.length > 320) TextButton({ expanded = !expanded }) {
        Text(if (expanded) "Show less" else "Read full excerpt")
    }
    if (url != null) {
        val uri = Uri.parse(url)
        TextButton({
            runCatching { activity.startActivity(Intent(Intent.ACTION_VIEW, uri)) }
                .onFailure { activity.vm.notice = "Could not open this link." }
        }) { Text("Open ${uri.host} ↗") }
    }
}

@Composable fun AddLinkDialog(vm: AgentModel, initial: String = "", close: () -> Unit) {
    var value by remember { mutableStateOf(initial) }
    val editing = initial in vm.workLinks
    var copy by remember { mutableStateOf(vm.pageCopy(initial)) }
    val activity = androidx.compose.ui.platform.LocalContext.current
    val invalid = remember(value) { value.isNotBlank() && runCatching { workUrl(value) }.isFailure }
    AlertDialog(onDismissRequest = close, title = { Text("Add a link") }, text = {
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = gap) {
            OutlinedTextField(value, { value = it.take(1201) }, Modifier.fillMaxWidth(),
                singleLine = true, readOnly = editing, shape = soft, isError = invalid, placeholder = { Text("https://example.com") })
            if (invalid) Text("Enter a public site without credentials or a custom port.", color = MaterialTheme.colorScheme.error)
            if (!invalid && value.isNotBlank()) {
                TextButton({
                    runCatching { activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(workUrl(value)))) }
                        .onFailure { vm.notice = "Could not open this link." }
                }) { Text("Open in browser ↗") }
            }
            OutlinedTextField(copy, { copy = it.take(80000) }, Modifier.fillMaxWidth(), shape = soft,
                minLines = 2, maxLines = 6, label = { Text("Paste page text (optional)") })
            Hint(if (copy.isNotBlank()) "Work uses this copy locally and skips online lookup for this link."
                else "If direct reading is blocked, Work can use a saved excerpt, ask about an open Browser tab or try enabled search providers.")
        }
    }, confirmButton = {
        Button({
            if (vm.addWorkLink(value, copy)) close()
        }, enabled = value.isNotBlank() && !invalid && value.length <= 1200) { Text("Attach") }
    }, dismissButton = { TextButton(close) { Text("Cancel") } })
}

@Composable fun WorkLinks(vm: AgentModel) {
    if (!vm.enabled("link")) return
    var edit by remember { mutableStateOf<String?>(null) }
    edit?.let { url -> AddLinkDialog(vm, url) { edit = null } }
    if (vm.workLinks.isNotEmpty()) {
        androidx.compose.foundation.lazy.LazyRow(horizontalArrangement = gap) {
            items(vm.workLinks.size) { i ->
                val url = vm.workLinks[i]
                InputChip(true, { edit = url }, {
                    Text((Uri.parse(url).host ?: url) + if (vm.pageCopy(url).isBlank()) "" else " · Copied text")
                }, enabled = !vm.busy, trailingIcon = {
                    Icon(Icons.Rounded.Close, "Remove link", Modifier.clickable(enabled = !vm.busy) { vm.removeWorkLink(url) })
                })
            }
        }
    }
    if (!vm.hasWorkLinks && pastedLink(vm.input) != null)
        Hint("Send reads public pages. For a blocked site, use Add a link to paste page text.")
}

@Composable fun RecordingWave(vm: AgentModel) {
    val start = remember { SystemClock.elapsedRealtime() }
    var seconds by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) {
        while (true) {
            seconds = ((SystemClock.elapsedRealtime() - start) / 1000).toInt()
            delay(200)
        }
    }
    val pulse by rememberInfiniteTransition(label = "Recording").animateFloat(
        initialValue = .45f, targetValue = 1f, animationSpec = infiniteRepeatable(tween(640), RepeatMode.Reverse), label = "Mic pulse")
    val tint = MaterialTheme.colorScheme.primary
    val red = MaterialTheme.colorScheme.error
    Row(Modifier.fillMaxWidth().padding(horizontal = 10.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
        Canvas(Modifier.size(12.dp)) { drawCircle(red.copy(alpha = pulse)) }
        Text("%d:%02d".format(seconds / 60, seconds % 60), style = MaterialTheme.typography.labelLarge)
        Canvas(Modifier.height(42.dp).weight(1f).semantics { contentDescription = "Recording microphone input" }) {
            val samples = vm.levels
            val spacing = size.width / 44
            for (i in 0 until 44) {
                val value = samples.getOrNull(samples.size - 44 + i) ?: 0f
                val h = (0.05f + .86f * kotlin.math.sqrt(value)) * size.height / 2
                val x = (i + .5f) * spacing
                drawLine(tint.copy(alpha = .35f + .65f * i / 44f), Offset(x, center.y - h), Offset(x, center.y + h),
                    spacing * .58f, StrokeCap.Round)
            }
        }
    }
}
