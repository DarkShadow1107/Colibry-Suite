package com.colibry.watch.phone.data

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.SyncContract
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.shared.WatchFaceId
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataMap
import com.google.android.gms.wearable.Wearable
import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject

data class WatchDevice(
    val id: String,
    val name: String,
    val hasApp: Boolean,
)

data class WatchStatus(
    val face: WatchFaceId,
    val theme: SuiteTheme,
    val battery: Int,
    val revision: Long,
    val acknowledged: Boolean,
    val sentAt: Long,
)

/** Send the selected package to one watch and observe confirmed installs. */
class WatchController(context: Context) {
    private val appContext = context.applicationContext
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val nodeClient = Wearable.getNodeClient(appContext)
    private val capabilityClient = Wearable.getCapabilityClient(appContext)
    private val dataClient = Wearable.getDataClient(appContext)
    private val messageClient = Wearable.getMessageClient(appContext)

    private val statusListener = DataClient.OnDataChangedListener { events ->
        for (event in events) {
            val item = event.dataItem
            if (event.type == DataEvent.TYPE_CHANGED && item.uri.path == SyncContract.PATH_STATUS &&
                item.uri.host == devices.value.firstOrNull()?.id) {
                item.data?.let { _status.value = decodeStatus(it) }
            }
        }
    }

    private val _devices = MutableStateFlow<List<WatchDevice>>(emptyList())
    val devices: StateFlow<List<WatchDevice>> = _devices.asStateFlow()
    private val _status = MutableStateFlow<WatchStatus?>(null)
    val status: StateFlow<WatchStatus?> = _status.asStateFlow()
    private val _pushing = MutableStateFlow(false)
    val pushing: StateFlow<Boolean> = _pushing.asStateFlow()
    private val _note = MutableStateFlow<String?>(null)
    val note: StateFlow<String?> = _note.asStateFlow()

    fun start() {
        dataClient.addListener(statusListener)
        refresh()
    }

    fun stop() {
        dataClient.removeListener(statusListener)
        scope.cancel()
    }

    fun dismissNote() {
        _note.value = null
    }

    fun refresh() {
        scope.launch {
            try {
                val nodes = nodeClient.connectedNodes.awaitResult().orEmpty()
                val capable = runCatching {
                    capabilityClient.getCapability(SyncContract.CAPABILITY, CapabilityClient.FILTER_REACHABLE)
                        .awaitResult()
                        ?.nodes?.map { it.id }?.toSet().orEmpty()
                }.getOrDefault(emptySet())
                _devices.value = nodes.map { node ->
                    WatchDevice(
                        id = node.id,
                        name = node.displayName.takeIf { it.isNotBlank() } ?: "Wear OS watch",
                        hasApp = node.id in capable,
                    )
                }
                _status.value = _devices.value.firstOrNull()?.let { readStatus(it.id) }
                if (nodes.isEmpty()) _note.value = null
            } catch (error: Exception) {
                _note.value = error.message ?: "Could not reach the Wear OS service."
            }
        }
    }

    private var queued: Pair<WatchConfig, WatchDevice>? = null

    fun push(config: WatchConfig, device: WatchDevice) {
        if (_pushing.value) {
            queued = config to device
            return
        }
        scope.launch {
            _pushing.value = true
            _note.value = "Sending ${config.face.title} to ${device.name}…"
            try {
                val response = transfer(config, device)
                _note.value = when (response.substringBefore(':')) {
                    "active" -> "${config.face.title} is active."
                    "manual" -> "Installed. Touch and hold the current watch face, then choose ${config.face.title}."
                    "permission-required" -> "Installed. Open Watch on your watch and allow activation."
                    "error" -> "Watch: ${response.substringAfter(':')}"
                    else -> "Update Watch on both devices and try again."
                }
            } catch (error: Exception) {
                _note.value = "No reply. Check the connection and update Watch on both devices."
            } finally {
                _pushing.value = false
                queued?.let { (next, target) ->
                    queued = null
                    push(next, target)
                }
            }
        }
    }

    private suspend fun transfer(config: WatchConfig, device: WatchDevice): String = withContext(Dispatchers.IO) {
        val assets = appContext.assets
        val token = assets.open("watchfaces/tokens.json").bufferedReader().use {
            JSONObject(it.readText()).getString(config.assetKey)
        }
        val apk = assets.open("watchfaces/${config.assetKey}.apk").use { it.readBytes() }
        require(apk.size in 1..SyncContract.MAX_PACKAGE_BYTES)
        for (start in apk.indices step SyncContract.CHUNK_BYTES) {
            val count = minOf(SyncContract.CHUNK_BYTES, apk.size - start)
            val bytes = ByteArrayOutputStream()
            DataOutputStream(bytes).use {
                it.writeUTF(config.encode())
                it.writeUTF(token)
                it.writeInt(apk.size)
                it.writeInt(start)
                it.write(apk, start, count)
            }
            val answer = messageClient.sendRequest(device.id, SyncContract.PATH_PACKAGE, bytes.toByteArray())
                .awaitResult()?.decodeToString().orEmpty()
            if (answer != "next") return@withContext answer
        }
        "error:Incomplete transfer. Send the face again."
    }

    /**
     * Copies the bundled Watch Face Format package to Downloads so it can be
     * sideloaded when Watch Face Push is unavailable (older Wear OS, or a
     * watch that does not support the push API). Returns the saved location.
     */
    fun saveFaceApk(config: WatchConfig): String? {
        return try {
            val fileName = "Colibry-${config.assetKey}.apk"
            val resolver = appContext.contentResolver
            val target: Uri
            val displayPath: String
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/vnd.android.package-archive")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                }
                target = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: return null
                displayPath = "Downloads/$fileName"
            } else {
                val directory = appContext.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
                    ?: appContext.filesDir
                val file = java.io.File(directory, fileName)
                target = Uri.fromFile(file)
                displayPath = file.absolutePath
            }
            resolver.openOutputStream(target)?.use { output ->
                appContext.assets.open("watchfaces/${config.assetKey}.apk").use { it.copyTo(output) }
            } ?: return null
            _note.value = "Saved $displayPath - sideload it on the watch."
            displayPath
        } catch (error: Exception) {
            _note.value = error.message ?: "Could not save the face package."
            null
        }
    }

    private suspend fun readStatus(nodeId: String): WatchStatus? {
        val uri = Uri.parse("wear://$nodeId${SyncContract.PATH_STATUS}")
        val item = runCatching { dataClient.getDataItem(uri).awaitResult() }.getOrNull() ?: return null
        return item.data?.let { decodeStatus(it) }
    }

    private fun decodeStatus(bytes: ByteArray): WatchStatus {
        val data = DataMap.fromByteArray(bytes)
        return WatchStatus(
            face = WatchFaceId.byKey(data.getString(SyncContract.KEY_FACE)),
            theme = SuiteTheme.byId(data.getString(SyncContract.KEY_THEME)),
            battery = data.getInt(SyncContract.KEY_BATTERY, -1),
            revision = data.getLong(SyncContract.KEY_REVISION),
            acknowledged = data.getBoolean(SyncContract.KEY_ACK, false),
            sentAt = data.getLong(SyncContract.KEY_SENT_AT),
        )
    }
}
