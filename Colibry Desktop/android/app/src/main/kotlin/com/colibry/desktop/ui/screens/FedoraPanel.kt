package com.colibry.desktop.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.colibry.desktop.linux.FedoraEnvironment

@Composable
internal fun FedoraPanel(fedora: FedoraEnvironment, openDesktop: (() -> Unit)?) {
    val status by fedora.status.collectAsStateWithLifecycle()
    val distro = fedora.distro
    val name = distro.title
    val clipboard = LocalClipboardManager.current
    var command by remember { mutableStateOf("") }
    var showImport by remember { mutableStateOf(false) }
    var showRemove by remember { mutableStateOf(false) }
    var budget by remember { mutableStateOf(fedora.storageBudgetGiB.toString()) }
    var usedBytes by remember { mutableStateOf<Long?>(null) }
    LaunchedEffect(status.operation) {
        if (status.operation == null) usedBytes = runCatching { fedora.measureStorageBytes() }.getOrNull()
    }
    val export = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/x-xz")) {
        if (it != null) fedora.export(it)
    }
    val import = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) {
        if (it != null) fedora.import(it)
    }
    Card {
        Column(
            Modifier.fillMaxWidth().padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text("$name ${distro.release} · ARM64", style = MaterialTheme.typography.titleMedium)
            if (!fedora.supported) {
                Text("This Desktop build does not contain the ARM64 Linux runtime.")
                return@Column
            }
            Text(
                "$name runs inside Android’s app sandbox. " +
                    "Guest programs have access to Colibry’s own app data. Run software and restore backups you trust.",
                style = MaterialTheme.typography.bodySmall,
            )
            if (openDesktop != null) {
                Button(onClick = openDesktop) { Text("Open $name workspace") }
            }
            val operation = status.operation
            if (operation == null) {
                val enteredBudget = budget.toIntOrNull()?.takeIf { it in 0..1024 }
                OutlinedTextField(
                    budget, { budget = it.filter(Char::isDigit).take(4) },
                    label = { Text("Storage budget (GiB)") },
                    supportingText = {
                        val usage = usedBytes?.let { String.format(java.util.Locale.US, "%.1f GiB used. ", it / 1_073_741_824.0) }.orEmpty()
                        Text("${usage}0 means unlimited. Checked before starting or updating; writes during a session can exceed it.")
                    },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    modifier = Modifier.fillMaxWidth(),
                    singleLine = true,
                )
                TextButton(enabled = enteredBudget != null, onClick = {
                    if (enteredBudget != null) fedora.setStorageBudgetGiB(enteredBudget)
                }) { Text("Save storage budget") }
            }
            if (operation != null) {
                Text(operation, style = MaterialTheme.typography.titleSmall)
                if (operation != "Removing $name") TextButton(onClick = fedora::stop) { Text("Stop") }
            } else if (!status.installed && status.hasData) {
                Text("The saved $name environment is incomplete.")
                TextButton(onClick = { showRemove = true }) { Text("Remove incomplete environment") }
            } else if (!status.installed) {
                Text("Install downloads $name ARM64 and ${distro.desktop}. Keep at least ${distro.storageGb} GB free.")
                Button(onClick = { fedora.prepareDesktop() }) { Text("Install $name desktop") }
                TextButton(onClick = { showImport = true }) { Text("Import $name backup") }
            } else {
                OutlinedTextField(
                    command,
                    { command = it.take(8192) },
                    label = { Text("$name shell command") },
                    supportingText = { Text("Commands run in $name and return their output here.") },
                    modifier = Modifier.fillMaxWidth(),
                )
                Button(
                    enabled = command.isNotBlank(),
                    onClick = { fedora.runCommand(command); command = "" },
                ) { Text("Run command") }
                TextButton(onClick = { fedora.updatePackages() }) { Text("Update $name packages") }
                TextButton(onClick = { fedora.prepareDesktop(repair = true) }) {
                    Text(if (status.graphicsInstalled) "Repair $name desktop" else "Complete $name desktop setup")
                }
                TextButton(onClick = { export.launch("Colibry-$name.tar.xz") }) { Text("Export stopped environment") }
                TextButton(onClick = { showRemove = true }) { Text("Remove $name") }
            }
            status.error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            if (status.output.isNotBlank()) {
                TextButton(onClick = {
                    clipboard.setText(AnnotatedString(
                        listOfNotNull("$name ${distro.release}", status.error, status.output).joinToString("\n")
                    ))
                }) { Text("Copy guest output") }
                SelectionContainer {
                    Text(
                        status.output,
                        modifier = Modifier.fillMaxWidth().heightIn(max = 220.dp)
                            .verticalScroll(rememberScrollState()),
                        style = MaterialTheme.typography.bodySmall.copy(fontFamily = FontFamily.Monospace),
                    )
                }
            }
        }
    }
    if (showImport) AlertDialog(
        onDismissRequest = { showImport = false },
        title = { Text("Restore a $name backup?") },
        text = { Text("Choose a $name backup exported by Desktop that you trust. Colibry runs a shell from the restored environment to verify it.") },
        confirmButton = { TextButton(onClick = {
            showImport = false
            import.launch(arrayOf("application/x-xz", "application/octet-stream", "application/x-tar"))
        }) { Text("Choose backup") } },
        dismissButton = { TextButton(onClick = { showImport = false }) { Text("Cancel") } },
    )
    if (showRemove) AlertDialog(
        onDismissRequest = { showRemove = false },
        title = { Text("Remove $name?") },
        text = { Text("This removes the installed packages and files inside your $name environment.") },
        confirmButton = { TextButton(onClick = { showRemove = false; fedora.remove() }) { Text("Remove") } },
        dismissButton = { TextButton(onClick = { showRemove = false }) { Text("Cancel") } },
    )
}
