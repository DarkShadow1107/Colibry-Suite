package com.colibry.watch.wear.sync

import android.content.Intent
import android.content.pm.PackageManager
import android.os.ParcelFileDescriptor
import androidx.wear.watchfacepush.WatchFacePushManager
import androidx.wear.watchfacepush.WatchFacePushManagerFactory
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.SyncContract
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.shared.WatchFaceId
import com.colibry.watch.wear.WatchPreferences
import com.colibry.watch.wear.WearFacePickerActivity
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMap
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import java.io.File
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Wear-side bridge for Watch Face Push.
 *
 * The phone sends the Watch Face Format APK through the Wear Data Layer and
 * asks this service to install it. The service is the component that owns the
 * system [WatchFacePushManager] call; the pushed watch face itself is not a
 * separately installed app the user has to launch.
 */
class WearSyncService : WearableListenerService() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val pushManager: WatchFacePushManager by lazy {
        WatchFacePushManagerFactory.createWatchFacePushManager(this)
    }

    override fun onCreate() {
        super.onCreate()
        WearSync.advertise(this)
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    override fun onDataChanged(dataEvents: DataEventBuffer) {
        val preferences = WatchPreferences(this)
        for (event in dataEvents) {
            if (event.type != DataEvent.TYPE_CHANGED) continue
            val item = event.dataItem
            if (item.uri.path != SyncContract.PATH_CONFIG) continue
            val data = DataMap.fromByteArray(item.data ?: continue)
            val config = WatchConfig(
                face = WatchFaceId.byKey(data.getString(SyncContract.KEY_FACE)),
                theme = SuiteTheme.byId(data.getString(SyncContract.KEY_THEME)),
                revision = data.getLong(SyncContract.KEY_REVISION),
            )
            preferences.config = config
            preferences.lastSyncAt = System.currentTimeMillis()
            WearSync.publishStatus(this, config, ack = true)
        }
    }

    override fun onMessageReceived(messageEvent: MessageEvent) {
        val node = messageEvent.sourceNodeId ?: return
        when (messageEvent.path) {
            SyncContract.PATH_WATCHFACE_INSTALL -> {
                val payload = messageEvent.data
                scope.launch { install(node, payload) }
            }
            SyncContract.PATH_WATCHFACE_ACTIVATE -> scope.launch { activate(node) }
            SyncContract.PATH_REQUEST_STATUS -> scope.launch {
                val preferences = WatchPreferences(this@WearSyncService)
                WearSync.publishStatus(this@WearSyncService, preferences.config, ack = true)
                status(node, "face:${preferences.pushedFace.ifEmpty { preferences.config.face.key }}")
            }
            SyncContract.PATH_CONFIG -> {
                val config = WatchConfig.decode(messageEvent.data.toString(Charsets.UTF_8))
                val preferences = WatchPreferences(this)
                preferences.config = config
                preferences.lastSyncAt = System.currentTimeMillis()
                WearSync.publishStatus(this, config, ack = true)
            }
        }
    }

    /**
     * Payload: `face\nvalidationToken\nactivate\n` followed by the raw APK.
     * MessageClient keeps the whole transfer in one ordered message, which is
     * reliable for the small Watch Face Format packages.
     */
    private suspend fun install(node: String, payload: ByteArray) {
        fun nextSeparator(start: Int): Int {
            var index = start
            while (index < payload.size) {
                if (payload[index] == '\n'.code.toByte()) return index
                index++
            }
            return -1
        }

        val first = nextSeparator(0)
        val second = if (first >= 0) nextSeparator(first + 1) else -1
        val third = if (second >= 0) nextSeparator(second + 1) else -1
        if (first < 0 || second < 0 || third < 0) {
            status(node, "error:malformed-package")
            return
        }
        val face = payload.decodeToString(0, first)
        val token = payload.decodeToString(first + 1, second)
        val activate = payload.decodeToString(second + 1, third).toBoolean()
        val apkBytes = payload.copyOfRange(third + 1, payload.size)
        if (face.isEmpty() || token.isEmpty() || apkBytes.isEmpty()) {
            status(node, "error:malformed-package")
            return
        }

        val preferences = WatchPreferences(this)
        val facePackage = "$packageName.watchfacepush.$face"
        val directory = File(filesDir, "watchface-push").apply { mkdirs() }
        val apk = File(directory, "$face.apk")
        apk.writeBytes(apkBytes)
        try {
            ParcelFileDescriptor.open(apk, ParcelFileDescriptor.MODE_READ_ONLY).use { descriptor ->
                val installed = pushManager.listWatchFaces().installedWatchFaceDetails
                val existing = installed.firstOrNull { it.packageName == facePackage }
                val slotId = if (existing != null) {
                    pushManager.updateWatchFace(existing.slotId, descriptor, token)
                    existing.slotId
                } else {
                    pushManager.addWatchFace(descriptor, token).slotId
                }
                preferences.pushedFace = face
                preferences.lastPushStatus = "Installed $face"
                if (activate) {
                    if (hasActivePermission()) {
                        pushManager.setWatchFaceAsActive(slotId)
                        preferences.lastPushStatus = "Activated $face"
                        status(node, "active:$face")
                    } else {
                        status(node, "permission-required:$face")
                        openPushActivity()
                    }
                } else {
                    status(node, "installed:$face")
                }
            }
        } catch (error: WatchFacePushManager.AddWatchFaceException) {
            status(node, "error:add-failed:${error.message}")
        } catch (error: WatchFacePushManager.UpdateWatchFaceException) {
            status(node, "error:update-failed:${error.message}")
        } catch (error: WatchFacePushManager.SetWatchFaceAsActiveException) {
            status(node, "error:activate-failed:${error.message}")
        } catch (error: WatchFacePushManager.ListWatchFacesException) {
            status(node, "error:list-failed:${error.message}")
        } catch (error: Exception) {
            status(node, "error:${error.message}")
        } finally {
            apk.delete()
        }
    }

    private suspend fun activate(node: String) {
        val preferences = WatchPreferences(this)
        val face = preferences.pushedFace
        if (face.isEmpty()) {
            status(node, "error:nothing-pushed")
            return
        }
        if (!hasActivePermission()) {
            status(node, "permission-required:$face")
            openPushActivity()
            return
        }
        val facePackage = "$packageName.watchfacepush.$face"
        try {
            val slot = pushManager.listWatchFaces().installedWatchFaceDetails
                .firstOrNull { it.packageName == facePackage }
            if (slot == null) {
                status(node, "error:not-installed")
                return
            }
            pushManager.setWatchFaceAsActive(slot.slotId)
            preferences.lastPushStatus = "Activated $face"
            status(node, "active:$face")
        } catch (error: WatchFacePushManager.SetWatchFaceAsActiveException) {
            status(node, "error:activate-failed:${error.message}")
        } catch (error: WatchFacePushManager.ListWatchFacesException) {
            status(node, "error:list-failed:${error.message}")
        }
    }

    private suspend fun status(node: String, payload: String) {
        runCatching {
            Wearable.getMessageClient(this)
                .sendMessage(node, SyncContract.PATH_WATCHFACE_STATUS, payload.toByteArray(Charsets.UTF_8))
                .await()
        }
    }

    private fun hasActivePermission(): Boolean =
        checkSelfPermission(PERMISSION_SET_ACTIVE) == PackageManager.PERMISSION_GRANTED

    private fun openPushActivity() {
        try {
            startActivity(
                Intent(this, WearFacePickerActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    .putExtra(WearFacePickerActivity.EXTRA_ACTIVATE, true),
            )
        } catch (_: Exception) {
            // Background activity starts can be restricted; the phone also
            // shows guidance for opening the watch app manually.
        }
    }

    private companion object {
        const val PERMISSION_SET_ACTIVE = "com.google.wear.permission.SET_PUSHED_WATCH_FACE_AS_ACTIVE"
    }
}
