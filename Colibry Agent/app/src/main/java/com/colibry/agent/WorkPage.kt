package com.colibry.agent

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

@Composable fun WorkPage(vm: AgentModel, activity: MainActivity) {
    val file = vm.document
    if (file != null) {
        DocumentPage(vm, activity, file)
        return
    }
    val session = vm.session
    val steps = session.steps
    var editing by remember { mutableStateOf<Int?>(null) }
    var editDraft by remember { mutableStateOf(false) }
    var cancel by remember { mutableStateOf(false) }
    var replace by remember { mutableStateOf(false) }
    val next = steps.indexOfFirst { it.result.isEmpty() }
    val list = rememberLazyListState()
    LaunchedEffect(session.id, session.draft, vm.busy) {
        if (vm.busy) return@LaunchedEffect
        if (session.draft.isNotBlank() && next < 0) list.scrollToItem((if (vm.canEdit) 4 else 3) + steps.size)
        else list.scrollToItem(0)
    }
    LazyColumn(state = list, modifier = Modifier.fillMaxSize(), verticalArrangement = gap, contentPadding = PaddingValues(vertical = 12.dp)) {
        item { TextButton(vm::returnToConversation, enabled = !vm.busy) { Text("Back to conversation") } }
        if (vm.canEdit) item { FileShelf(vm) }
        item {
            Heading(if (steps.isEmpty()) "Plan a task" else if (next < 0) "Review results" else "Review plan")
            if (steps.isNotEmpty()) {
                val done = steps.count { it.result.isNotBlank() }
                LinearProgressIndicator(progress = { done.toFloat() / steps.size }, modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp))
                Hint("$done of ${steps.size} steps complete")
            }
            if (session.task.isNotBlank()) {
                RequestAttachments(vm, vm.availableImages.filter { it.name in session.sources || "Attachment: ${it.name}" in session.sources },
                    session.sources.filter { it.startsWith("https://") })
                SelectionContainer { Text(session.task) }
            }
            if (steps.isEmpty()) {
                Panel {
                    if (session.task.isNotBlank()) TextButton({ vm.input = session.task }, enabled = !vm.busy) {
                        Text("Edit request and retry")
                    }
                    if (vm.planTools.isEmpty()) Text("Enable tools in Settings to plan a task.")
                    else Text("Describe your goal, then review each step before running it.")
                    if (listOf("read", "calculate", "draft", "calendar").all { it in vm.planTools }) {
                        TextButton(onClick = { vm.input = "Compare these invoices, calculate the total, draft a summary with sources and prepare a reminder for the earlier due date." }, enabled = !vm.busy) {
                            Text("Try an invoice comparison")
                        }
                    }
                    TextButton(onClick = vm::manualPlan, enabled = !vm.busy && vm.input.isNotBlank() && vm.planTools.isNotEmpty()) { Text("Write plan manually") }
                }
            } else {
                Hint("Saved steps include their evidence. Reattach original documents or audio when a step needs them.")
            }
        }
        itemsIndexed(steps) { i, step ->
            Panel {
                val stage = when {
                    step.result == "Skipped by user." -> "Skipped"
                    step.result.isNotBlank() -> "Done"
                    i != next -> "Queued"
                    step.tool in Tools.external -> "Review required"
                    vm.busy -> "Running"
                    else -> "Next"
                }
                Text("${i+1} · ${Tools.label(step.tool)} · $stage", color = MaterialTheme.colorScheme.primary)
                if (step.result.isBlank() && step.tool !in vm.planTools) Hint("Disabled in Settings · Skip or replace this step")
                SelectionContainer { Text(step.arg) }
                if (step.result.isNotBlank()) {
                    if (step.result == session.draft) Hint("Completed · See draft below")
                    else if (step.result.startsWith("[Web ")) {
                        val hits = session.sources.filter { it.startsWith("[Web ") && it in step.result }
                        var expanded by remember(step) { mutableStateOf(false) }
                        if (hits.isEmpty()) SelectionContainer { Text(step.result) }
                        else {
                            TextButton({ expanded = !expanded }) {
                                Text(if (expanded) "Hide results" else "Review ${hits.size} sources")
                            }
                            if (expanded) hits.forEach { SourceReference(it, activity) }
                        }
                    } else if (step.tool == "calculate") {
                        SelectionContainer { Text(step.result, style = MaterialTheme.typography.titleLarge) }
                    } else if (step.result.length > 360) {
                        var expanded by remember(step) { mutableStateOf(false) }
                        SelectionContainer { Hint(if (expanded) step.result else step.result.take(360) + "…") }
                        TextButton({ expanded = !expanded }) { Text(if (expanded) "Show less" else "Show full result") }
                    } else SelectionContainer { Hint(step.result) }
                }
                else Row(verticalAlignment = Alignment.CenterVertically) {
                    Action(Icons.Rounded.Edit, "Edit step", !vm.busy && vm.planTools.isNotEmpty()) { editing = i }
                    Action(Icons.Rounded.DeleteOutline, "Remove step", !vm.busy) { vm.revise(i, null) }
                    TextButton(onClick = { vm.skip(i) }, enabled = !vm.busy) { Text("Skip") }
                    if (step.tool in Tools.external) Hint("Approval required")
                }
            }
        }
        if (session.task.isNotEmpty()) item {
            if (steps.size < 8) TextButton(onClick = { editing = steps.size }, enabled = !vm.busy && vm.planTools.isNotEmpty()) { Text("+ Add step") }
            if (next >= 0 && !vm.busy) {
                Button(onClick = { vm.runSteps(); activity.requestReplyAlerts() }, modifier = Modifier.fillMaxWidth()) {
                    Text(if (next == 0) "Run reviewed plan" else "Resume at step ${next+1}")
                }
            }
            if (vm.busy) OutlinedButton(onClick = vm::stop) { Text("Pause after completed steps") }
            if (next >= 0) TextButton(onClick = { cancel = true }) { Text("Cancel remaining steps") }
        }
        if (vm.stream.isNotBlank()) item { SelectionContainer { Text(vm.stream) } }
        if (session.draft.isNotEmpty()) item {
            Panel {
                Heading("Draft")
                val csv = steps.lastOrNull { it.tool in setOf("csv","draft") && it.result.isNotBlank() }?.tool == "csv"
                if (csv) SelectionContainer { Text(session.draft, fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace) }
                else Markdown(session.draft)
                if (session.sources.isNotEmpty()) {
                    var showSources by remember(session.id) { mutableStateOf(false) }
                    TextButton({ showSources = !showSources }) { Text(if (showSources) "Hide sources" else "Sources (${session.sources.size})") }
                    if (showSources) session.sources.forEach { SourceReference(it, activity) }
                }
                if (vm.canEdit) TextButton({
                    vm.createFile(session.draft, if (csv) "Report.csv" else "Draft.md")
                }, enabled = !vm.busy) { Text("Continue in Documents") }
                Row {
                    TextButton(onClick = { editDraft = true }, enabled = !vm.busy) { Text("Edit") }
                    TextButton(onClick = {
                        activity.export(session.draft, steps.lastOrNull { it.tool in setOf("csv","draft") && it.result.isNotBlank() }?.tool == "csv")
                    }) { Text("Save as") }
                    if (session.previous.isNotEmpty()) TextButton(onClick = { replace = true }, enabled = !vm.busy) { Text("Undo") }
                }
            }
        }
        if (session.actions.isNotEmpty()) item {
            Panel {
                Text("Action history")
                session.actions.forEach { Hint(it) }
            }
        }
    }
    editing?.let { i ->
        val original = steps.getOrNull(i)
        var tool by remember { mutableStateOf(original?.tool?.takeIf { it in vm.planTools } ?: vm.planTools.first()) }
        var arg by remember { mutableStateOf(original?.arg.orEmpty()) }
        AlertDialog(onDismissRequest = { editing = null }, title = { Text("Step ${i+1}") },
            text = { Column(verticalArrangement = gap) {
                LazyRow(horizontalArrangement = gap) {
                    items(vm.planTools) { name ->
                        FilterChip(tool == name, { tool = name }, { Text(Tools.label(name)) })
                    }
                }
                OutlinedTextField(arg, { arg = it.take(1200) }, label = { Text(when (tool) {
                    "calculate" -> "Example: 17.50 + 21.00"
                    "research", "web" -> "Public search query"
                    "link" -> "Public HTTPS link"
                    "calendar" -> "YYYY-MM-DD Event title"
                    "message" -> "Message body"
                    else -> "Instruction"
                }) })
            } }, confirmButton = { TextButton(onClick = { editing = null; vm.revise(i, Step(tool, arg.trim())) }) { Text("Save") } },
            dismissButton = { TextButton(onClick = { editing = null }) { Text("Cancel") } })
    }
    vm.confirmStep?.let { i ->
        val step = steps[i]
        val detail = when (step.tool) {
            "link" -> "Read this page and check related pages on the same site if blocked?\n\n${step.arg}"
            "web", "research" -> "Send this query to ${Tools.label(step.tool)} and read up to three public pages if enabled?\n\n${step.arg}"
            "calendar" -> {
                val event = eventDraft(step.arg)
                val whenText = event.date?.let { "$it · 09:00–09:15 local time" } ?: "Choose a date in Calendar"
                "Open a draft in Calendar? Review the alert before saving.\n\n${event.title}\n$whenText"
            }
            "message" -> "Open a draft in your messaging app? Choose the recipient there.\n\n${step.arg}"
            else -> "Open Android’s share chooser with this text?\n\n${session.draft.ifBlank { step.arg }}"
        }
        Confirm("Review ${Tools.label(step.tool)}", detail, "Continue", { vm.confirmStep = null }) {
            vm.approve(i, activity::handoff)
        }
    }
    if (cancel) Confirm("Cancel remaining steps?", "Saved output and completed actions will be kept.", "Cancel steps", { cancel = false }) {
        cancel = false
        vm.stop()
        vm.update(session.copy(steps = steps.filter { it.result.isNotEmpty() }, actions = session.actions + "Remaining steps canceled."))
    }
    val replacement = vm.replacement
    if (editDraft || replacement != null) {
        var draft by remember(replacement) { mutableStateOf(replacement?.second ?: session.draft) }
        fun review(accept: Boolean) {
            if (replacement != null) vm.reviewReplacement(accept)
            else if (accept) vm.editDraft(draft)
            editDraft = false
        }
        AlertDialog(onDismissRequest = { review(false) }, title = { Text("Review changes") }, text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = gap) {
                Row(horizontalArrangement = gap) {
                    Column(Modifier.weight(1f)) { Hint("Before"); Text(session.draft) }
                    Column(Modifier.weight(1f)) { Hint("After"); Text(draft) }
                }
                if (replacement == null) OutlinedTextField(draft, { draft = it.take(25000) }, label = { Text("Edit") })
                val old = session.draft.lines()
                val new = draft.lines()
                (old - new.toSet()).take(10).forEach { Text("− $it", color = MaterialTheme.colorScheme.error) }
                (new - old.toSet()).take(10).forEach { Text("+ $it", color = MaterialTheme.colorScheme.primary) }
            }
        }, confirmButton = { TextButton(onClick = { review(true) }, enabled = draft.isNotBlank()) { Text("Apply") } },
            dismissButton = { TextButton(onClick = { review(false) }) { Text("Keep original") } })
    }
    if (replace) Confirm("Restore previous draft?", session.previous, "Restore", { replace = false }) {
        vm.editDraft(session.previous)
        replace = false
    }
}
