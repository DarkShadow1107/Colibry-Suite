package com.colibry.agent

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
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
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import java.text.DateFormat
import java.util.Date
import kotlinx.coroutines.*

@Composable fun NewFileDialog(vm: AgentModel, initial: String) {
    var title by remember { mutableStateOf(vm.fileTitle) }
    var csv by remember { mutableStateOf(title.endsWith(".csv", true)) }
    val name = fileName(title, csv)
    val conflict = vm.files.any { it.project == vm.session.project && it.name.equals(name, true) }
    AlertDialog(onDismissRequest = { if (!vm.busy) vm.newFile = null }, title = { Text("New document") }, text = {
        Column(verticalArrangement = gap) {
            OutlinedTextField(title, { title = it.take(80) }, label = { Text("File name") }, singleLine = true)
            Row(horizontalArrangement = gap) {
                FilterChip(!csv, { csv = false }, { Text("Markdown") })
                FilterChip(csv, { csv = true }, { Text("CSV") })
            }
            Hint("${vm.session.project.ifBlank { "Personal" }} / $name · encrypted on this phone")
            if (initial.isNotEmpty()) Hint("Starts with ${initial.length} characters. The original stays unchanged.")
            if (conflict) Text("This name already exists.", color = MaterialTheme.colorScheme.error)
        }
    }, confirmButton = {
        Button({
            vm.saveFile(Document(name, vm.session.project, emptyList()).revise(initial, "Created"))
        }, enabled = title.isNotBlank() && !conflict && !vm.busy) { Text("Create") }
    }, dismissButton = { TextButton({ vm.newFile = null }, enabled = !vm.busy) { Text("Cancel") } })
}

@Composable fun FileShelf(vm: AgentModel) {
    var expanded by remember { mutableStateOf(false) }
    var query by remember { mutableStateOf("") }
    val all = vm.files
    val project = vm.session.project
    val matches by produceState(all, all, query, project) {
        val q = query.trim()
        if (q.isNotEmpty()) delay(150)
        value = withContext(Dispatchers.Default) {
            all.filter {
                ensureActive()
                it.name.contains(q, true) || it.project.ifBlank { "Personal" }.contains(q, true) || it.current.body.contains(q, true)
            }.sortedByDescending { it.project == project }
        }
    }
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Heading("Documents")
            Spacer(Modifier.weight(1f))
            TextButton({ vm.createFile() }, enabled = !vm.busy) {
                Icon(Icons.Rounded.Add, null)
                Text("New")
            }
        }
        if (all.isEmpty()) Hint("Keep a file here and refine it over multiple conversations.")
        if (all.isNotEmpty()) SearchField(query, "Search names, projects and text", { query = it.take(160) })
        if (matches.isEmpty() && all.isNotEmpty()) Hint("No matching documents.")
        for (file in matches.take(if (expanded) matches.size else 3)) {
            Surface(shape = soft, color = MaterialTheme.colorScheme.surfaceContainer) {
                Row(Modifier.fillMaxWidth().clickable(enabled = !vm.busy) { vm.openFile(file) }.padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                    Icon(if (file.csv) Icons.Rounded.TableChart else Icons.Rounded.Description, null, tint = MaterialTheme.colorScheme.primary)
                    Column(Modifier.weight(1f)) {
                        Text(file.name, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Hint("${file.project.ifBlank { "Personal" }} · ${file.current.body.length} characters")
                    }
                    Icon(Icons.Rounded.ChevronRight, null)
                }
            }
        }
        if (matches.size > 3) TextButton({ expanded = !expanded }) { Text(if (expanded) "Show fewer" else "Show all ${matches.size}") }
        for (source in vm.sources.filter { it.pages.isNotEmpty() }) {
            TextButton({ vm.createFile(source.pages.joinToString("\n\n"), source.name) }, enabled = !vm.busy) {
                Text("Import text · ${source.name}", maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        HorizontalDivider(Modifier.padding(vertical = 10.dp))
    }
}

@Composable fun DocumentPage(vm: AgentModel, activity: MainActivity, file: Document) {
    var leave by remember { mutableStateOf(false) }
    var delete by remember { mutableStateOf(false) }
    var versions by remember { mutableStateOf(false) }
    var preview by remember(file.id) { mutableStateOf(file.current.body.isNotEmpty()) }
    var restore by remember { mutableStateOf<Revision?>(null) }
    var menu by remember { mutableStateOf(false) }
    fun close() { if (vm.dirty) leave = true else vm.closeFile() }
    BackHandler(enabled = !vm.busy) { close() }
    Column(Modifier.fillMaxSize()) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Action(Icons.Rounded.ArrowBack, "All documents", !vm.busy) { close() }
            Column(Modifier.weight(1f)) {
                Text(file.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Hint(if (vm.dirty) "Unsaved edits" else "${file.project.ifBlank { "Personal" }} · Saved locally")
            }
            if (vm.dirty) TextButton({ vm.saveFile(file.revise(vm.editor.text, "Edited by you")) }, enabled = !vm.busy) { Text("Save") }
            else Action(if (preview) Icons.Rounded.Edit else Icons.Rounded.Visibility, "Toggle edit and preview", !vm.busy) { preview = !preview }
            Box {
                Action(Icons.Rounded.MoreVert, "File actions", !vm.busy) { menu = true }
                DropdownMenu(menu, { menu = false }) {
                    DropdownMenuItem({ Text("Version history") }, { menu = false; versions = true }, enabled = !vm.dirty)
                    DropdownMenuItem({ Text("Use in chat") }, {
                        menu = false
                        vm.attach(Source(file.name, listOf(file.current.body)))
                        vm.closeFile()
                        vm.page = Page.CHAT
                    }, enabled = !vm.dirty && vm.enabled("read") && file.current.body.isNotBlank())
                    DropdownMenuItem({ Text("Export a copy") }, { menu = false; activity.export(vm.editor.text, file.csv, file.name) })
                    if (vm.dirty) DropdownMenuItem({ Text("Discard edits") }, {
                        menu = false
                        vm.editSelection = TextRange.Zero
                        vm.editor = TextFieldValue(file.current.body)
                    })
                    DropdownMenuItem({ Text("Delete document") }, { menu = false; delete = true })
                }
            }
        }
        LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            items(EditScope.entries.toList()) { choice ->
                FilterChip(vm.scope == choice, {
                    vm.scope = choice
                    if (choice == EditScope.SELECTION) preview = false
                }, { Text(choice.label) }, enabled = !vm.busy)
            }
        }
        if (vm.scope == EditScope.SELECTION) {
            val range = vm.editSelection
            Hint(if (range.collapsed) "Select text in the editor, then describe the change below."
                else "${range.length} characters selected · ${vm.editor.text.substring(range.min, range.max).take(32)}")
        }
        if (vm.stream.isNotBlank()) {
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(vertical = 12.dp)) {
                Hint("Proposed changes · original preserved")
                Text(vm.stream)
            }
        } else if (preview) {
            Column(Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState()).padding(vertical = 10.dp), verticalArrangement = gap) {
                if (file.csv) SelectionContainer { Text(file.current.body) } else Markdown(file.current.body)
                if (file.current.sources.isNotEmpty()) {
                    HorizontalDivider()
                    Heading("Sources")
                    file.current.sources.forEach { SourceReference(it, activity) }
                }
            }
        } else {
            OutlinedTextField(vm.editor, {
                if (it.text.length <= DOC_LIMIT) {
                    if (vm.editor.text != it.text) vm.editSelection = TextRange.Zero
                    if (!it.selection.collapsed) vm.editSelection = it.selection
                    vm.editor = it
                } else vm.notice = "Document limit: $DOC_LIMIT characters."
            }, Modifier.fillMaxWidth().weight(1f).padding(vertical = 8.dp), readOnly = vm.busy,
                placeholder = { Text("Start writing, or ask Agent to draft this file below.") }, shape = soft)
        }
    }
    if (versions) AlertDialog(onDismissRequest = { versions = false }, title = { Text("Version history") }, text = {
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = gap) {
            for ((i, revision) in file.versions.withIndex()) {
                Hint(DateFormat.getDateTimeInstance().format(Date(revision.time)))
                Text(revision.note)
                Text(revision.body.take(140), maxLines = 3, overflow = TextOverflow.Ellipsis)
                if (i > 0) TextButton({ restore = revision; versions = false }) { Text("Review & restore") }
                else Hint("Current version")
                HorizontalDivider()
            }
        }
    }, confirmButton = { TextButton({ versions = false }) { Text("Done") } })
    restore?.let { old -> Confirm("Restore this version?", old.body, "Restore", { restore = null }) {
        restore = null
        vm.saveFile(file.revise(old.body, "Version restored", old.sources))
    } }
    if (delete) Confirm("Delete ${file.name}?", "This removes the file and all saved versions.", "Delete", { delete = false }) {
        delete = false; vm.deleteFile(file)
    }
    if (leave) Confirm("Discard unsaved edits?", "Your last saved version will stay here.", "Discard", { leave = false }) { vm.closeFile() }
    vm.change?.let { change ->
        AlertDialog(onDismissRequest = { if (!vm.busy) vm.change = null }, title = { Text("Review · ${file.name}") }, text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = gap) {
                if (change.before.isNotEmpty()) {
                    Hint("Replacing ${change.before.length} characters")
                    SelectionContainer { Text(change.before, color = MaterialTheme.colorScheme.onSurfaceVariant) }
                    HorizontalDivider()
                }
                Text("Proposed text · ${change.replacement.length} characters", color = MaterialTheme.colorScheme.primary)
                SelectionContainer { Text(change.replacement) }
                Hint("Check for omissions. The previous version will remain in history.")
            }
        }, confirmButton = {
            Button({ vm.saveFile(change.applyTo(file)) }, enabled = !vm.busy && file == change.file) { Text("Apply to file") }
        }, dismissButton = { TextButton({ vm.change = null }, enabled = !vm.busy) { Text("Keep original") } })
    }
}
