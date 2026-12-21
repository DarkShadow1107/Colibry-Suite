package com.colibry.agent

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

@Composable fun SearchField(value: String, hint: String, change: (String) -> Unit,
                            enabled: Boolean = true, search: (() -> Unit)? = null) {
    val colors = MaterialTheme.colorScheme
    val focus = LocalFocusManager.current
    var focused by remember { mutableStateOf(false) }
    Surface(Modifier.fillMaxWidth(), shape = CircleShape, color = colors.onSurface.copy(alpha = .065f),
        border = BorderStroke(1.dp, if (focused) colors.primary else colors.outlineVariant)) {
        Row(Modifier.heightIn(min = 52.dp).padding(start = 16.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
            Icon(Icons.Rounded.Search, null, tint = if (focused) colors.primary else colors.onSurfaceVariant)
            BasicTextField(value, change, Modifier.weight(1f).onFocusChanged { focused = it.isFocused }
                .semantics { contentDescription = hint }.padding(vertical = 14.dp), singleLine = true, enabled = enabled,
                textStyle = MaterialTheme.typography.bodyLarge.copy(color = colors.onSurface),
                cursorBrush = SolidColor(colors.primary),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                keyboardActions = KeyboardActions(onSearch = {
                    focus.clearFocus()
                    if (value.isNotBlank()) search?.invoke()
                }), decorationBox = { inner ->
                    Box {
                        if (value.isEmpty()) Text(hint, color = colors.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        inner()
                    }
                })
            if (value.isNotEmpty()) Action(Icons.Rounded.Close, "Clear search", enabled) { change("") }
        }
    }
}

@Composable fun VoicePreference(vm: AgentModel) {
    val colors = MaterialTheme.colorScheme
    val available = !vm.busy || vm.preview != null
    val audio = vm.selected?.audio == true
    Column(Modifier.fillMaxWidth().selectableGroup(), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Speaking voice", style = MaterialTheme.typography.titleMedium)
        Hint("Preview ${vm.personality.label.lowercase()} delivery. Tap a voice to use it in Live and read-aloud.")
        Hint(if (audio) "Mira and Rowan use the selected model’s own voices." else "Select Audio or Omni to enable speech.")
        for (choice in AgentVoice.entries) {
            val chosen = audio && vm.activeVoice == choice
            val playing = vm.preview == choice
            val supported = audio
            Row(Modifier.fillMaxWidth().background(if (chosen) colors.primary.copy(.12f) else colors.surfaceContainer, soft)
                .padding(end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                Row(Modifier.weight(1f).selectable(chosen, enabled = supported && available, role = Role.RadioButton) {
                    if (vm.preview != null) vm.stop()
                    vm.chooseVoice(choice)
                }.padding(12.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                    RadioButton(chosen, onClick = null, enabled = supported && available)
                    Column(Modifier.weight(1f)) {
                        Text(choice.label, style = MaterialTheme.typography.titleMedium)
                        Hint(if (playing) "Playing sample…" else choice.detail)
                    }
                }
                Action(if (playing) Icons.Rounded.Stop else Icons.Rounded.PlayArrow,
                    if (playing) "Stop preview" else "Preview ${choice.label}", supported && available) {
                    vm.previewVoice(choice)
                }
            }
        }
    }
}

@Composable fun PausePreference(vm: AgentModel) {
    Text("Wait after speech", style = MaterialTheme.typography.titleMedium)
    Hint("In hands-free Live, keep talking to restart the timer. Tap the center to send sooner.")
    Row(Modifier.fillMaxWidth().selectableGroup(), horizontalArrangement = gap) {
        for (pause in ReplyPause.entries) {
            FilterChip(selected = pause == vm.replyPause, onClick = { vm.choosePause(pause) },
                label = { Text(pause.label) }, enabled = !vm.busy)
        }
    }
}

@Composable fun ToolPreferences(vm: AgentModel) {
    var expanded by remember { mutableStateOf(false) }
    var query by remember { mutableStateOf("") }
    Panel {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Heading("Web search in Chat")
                Hint("When unsure, Agent can propose a search. Review the keywords before sending. Temporary chats and attachments stay offline.")
                if (vm.engines.isEmpty()) Hint("Enable a search provider under Tools.")
            }
            Switch(vm.chatSearch, vm::allowChatSearch, enabled = !vm.busy)
        }
    }
    Panel {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Heading("Tools")
                Hint("${vm.enabledTools.size} of ${Tools.options.size} enabled")
            }
            TextButton({ expanded = !expanded }) {
                Text(if (expanded) "Done" else "Manage")
            }
        }
        if (expanded) {
            Hint("Online searches and Android actions still require your approval. Turning off a tool keeps earlier results.")
            SearchField(query, "Find a tool", { query = it.take(80) })
            val matches = Tools.options.filter { "${it.label} ${it.detail}".contains(query.trim(), true) }
            if (matches.isEmpty()) Hint("No matching tools.")
            for (option in matches) {
                val checked = vm.enabled(option.id)
                HorizontalDivider()
                Row(Modifier.fillMaxWidth().toggleable(checked, enabled = !vm.busy, role = Role.Switch) {
                    vm.setTool(option.id, it)
                }.padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = gap) {
                    Column(Modifier.weight(1f)) {
                        Text(option.label, style = MaterialTheme.typography.titleMedium)
                        Hint(if (option.id == "compare" && !vm.enabled("read")) "Also needs File attachments." else option.detail)
                    }
                    Switch(checked, onCheckedChange = null, enabled = !vm.busy)
                }
            }
        }
    }
}
