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
import com.google.android.gms.wearable.DataMap
import com.google.android.gms.wearable.MessageClient
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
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

/**
 * Talks to the Wear OS companion through the Wear Data Layer.
 *
 * Node discovery is live while the UI is visible; pushes write the selected
 * face to a data item and also send a message so an already-running watch face
 * updates immediately. Nothing polls in the background.
 */
class WatchController(context: Context) {
    private val appContext = context.applicationContext
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val nodeClient = Wearable.getNodeClient(appContext)
    private val capabilityClient = Wearable.getCapabilityClient(appContext)
    private val dataClient = Wearable.getDataClient(appContext)
    private val messageClient = Wearable.getMessageClient(appContext)

    private val messageListener = MessageClient.OnMessageReceivedListener { event ->
        if (event.path == SyncContract.PATH_WATCHFACE_STATUS) {
            _note.value = statusText(event.data.toString(Charsets.UTF_8))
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
        messageClient.addListener(messageListener)
        refresh()
    }

    fun stop() {
        messageClient.removeListener(messageListener)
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

    /**
     * Sends the selected Watch Face Format package over a Wear channel and
     * asks the watch bridge to install and activate it. The watch face is not
     * a normal app install: the bridge owns the system Watch Face Push call.
     */
    fun push(config: WatchConfig, device: WatchDevice) {
        if (_pushing.value) return
        scope.launch {
            _pushing.value = true
            try {
                val apk = appContext.assets.open("watchfaces/${config.face.key}.apk").readBytes()
                val token = readToken(config.face.key)
                if (token.isNullOrEmpty()) {
                    throw IllegalStateException("This face has not been validated for Watch Face Push yet.")
                }
                // Keep the watch preview selection in sync as well.
                runCatching {
                    dataClient.putDataItem(
                        PutDataMapRequest.create(SyncContract.PATH_CONFIG).apply {
                            dataMap.putString(SyncContract.KEY_FACE, config.face.key)
                            dataMap.putString(SyncContract.KEY_THEME, config.theme.id)
                            dataMap.putLong(SyncContract.KEY_REVISION, config.revision)
                            dataMap.putLong(SyncContract.KEY_SENT_AT, System.currentTimeMillis())
                        }.asPutDataRequest(),
                    ).awaitResult()
                }

                // MessageClient carries the whole package in one ordered
                // message; WFF APKs are small enough for the payload limit.
                val header = "${config.face.key}\n$token\ntrue\n".toByteArray(Charsets.UTF_8)
                val payload = ByteArray(header.size + apk.size)
                header.copyInto(payload)
                apk.copyInto(payload, header.size)
                messageClient.sendMessage(
                    device.id,
                    SyncContract.PATH_WATCHFACE_INSTALL,
                    payload,
                ).awaitResult()
                _note.value = "Sending ${config.face.title} to ${device.name}…"
            } catch (error: Exception) {
                _note.value = error.message ?: "The watch did not accept the face."
            } finally {
                _pushing.value = false
            }
        }
    }

    /**
     * Copies the bundled Watch Face Format package to Downloads so it can be
     * sideloaded when Watch Face Push is unavailable (older Wear OS, or a
     * watch that does not support the push API). Returns the saved location.
     */
    fun saveFaceApk(face: WatchFaceId): String? {
        return try {
            val fileName = "Colibry-${face.key}.apk"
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
                appContext.assets.open("watchfaces/${face.key}.apk").use { it.copyTo(output) }
            } ?: return null
            _note.value = "Saved $displayPath - sideload it on the watch."
            displayPath
        } catch (error: Exception) {
            _note.value = error.message ?: "Could not save the face package."
            null
        }
    }

    private fun readToken(face: String): String? = try {        val json = JSONObject(
            appContext.assets.open("watchfaces/tokens.json").readBytes().toString(Charsets.UTF_8),
        )
        json.optString(face).takeIf { it.isNotEmpty() }
    } catch (_: Exception) {
        null
    }

    private fun statusText(payload: String): String = when {
        payload.startsWith("active:") -> "Watch face installed and active."
        payload.startsWith("installed:") -> "Installed. Open Watch on the watch to activate it."
        payload.startsWith("permission-required:") ->
            "Allow Watch to change the watch face."
        payload.startsWith("error:") -> "Watch: ${payload.removePrefix("error:")}"
        else -> payload
    }

    private suspend fun readStatus(nodeId: String): WatchStatus? {
        val uri = Uri.parse("wear://$nodeId${SyncContract.PATH_STATUS}")
        val item = runCatching { dataClient.getDataItem(uri).awaitResult() }.getOrNull() ?: return null
        val data = DataMap.fromByteArray(item.data ?: return null)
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
