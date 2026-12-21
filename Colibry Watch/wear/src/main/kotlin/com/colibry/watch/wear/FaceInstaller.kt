package com.colibry.watch.wear

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.wear.watchfacepush.WatchFacePushManager
import androidx.wear.watchfacepush.WatchFacePushManager.SetWatchFaceAsActiveException
import androidx.wear.watchfacepush.WatchFacePushManagerFactory
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.wear.sync.WearSync
import java.io.File
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Reuse the active Wear OS slot. Never persist its ID or the transferred package. */
object FaceInstaller {
    const val PERMISSION = "com.google.wear.permission.SET_PUSHED_WATCH_FACE_AS_ACTIVE"
    private val lock = Mutex()

    suspend fun apply(context: Context, config: WatchConfig, token: String, apk: ByteArray) = serialized {
        install(context.applicationContext, config, token, apk)
    }

    suspend fun activatePending(context: Context) = serialized {
        if (Build.VERSION.SDK_INT < 36) return@serialized "manual"
        val prefs = WatchPreferences(context)
        val config = prefs.installed ?: return@serialized "manual"
        if (prefs.prefs.getString("result", null) != "permission-required") return@serialized "manual"
        val manager = WatchFacePushManagerFactory.createWatchFacePushManager(context)
        val slot = manager.listWatchFaces().installedWatchFaceDetails.firstOrNull {
            it.packageName == "${context.packageName}.watchfacepush.${config.assetKey}"
        } ?: return@serialized "manual"
        finish(context, config, manager, slot.slotId, manager.isWatchFaceActive(slot.packageName))
    }

    private suspend fun serialized(action: suspend () -> String): String = withContext(Dispatchers.IO) {
        lock.withLock {
            try {
                action()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                "error:${e.message ?: "Watch Face Push unavailable"}"
            }
        }
    }

    private suspend fun install(context: Context, config: WatchConfig, token: String, apk: ByteArray): String {
        if (Build.VERSION.SDK_INT < 36) return "error:Watch Face Push requires Wear OS 6."
        val manager = WatchFacePushManagerFactory.createWatchFacePushManager(context)
        val key = config.assetKey
        val target = "${context.packageName}.watchfacepush.$key"
        val slots = manager.listWatchFaces()
        val installed = slots.installedWatchFaceDetails
        // Check *before* replacing. Wear OS reports stale active state during a swap.
        val active = installed.firstOrNull { manager.isWatchFaceActive(it.packageName) }
        val existing = active ?: installed.firstOrNull { it.packageName == target } ?: installed.firstOrNull()
        if (existing == null && slots.remainingSlotCount <= 0) return "error:No watch face slot available."
        val file = File(context.cacheDir, "incoming.apk")
        val slot = try {
            file.writeBytes(apk)
            val info = requireNotNull(context.packageManager.getPackageArchiveInfo(file.path, 0))
            require(info.packageName == target) { "Incorrect or incomplete face package." }
            if (existing != null && existing.packageName == target && existing.versionCode >= info.longVersionCode) {
                existing
            } else ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
                if (existing == null) manager.addWatchFace(fd, token)
                else manager.updateWatchFace(existing.slotId, fd, token)
            }
        } finally {
            file.delete()
        }

        return finish(context, config, manager, slot.slotId, active != null)
    }

    private suspend fun finish(
        context: Context, config: WatchConfig, manager: WatchFacePushManager, slotId: String, active: Boolean,
    ): String {
        val prefs = WatchPreferences(context)
        // Replacing an active slot keeps it active, even for a different package.
        // The separate, one-time activation API is only for initial setup.
        val result = when {
            active -> "active"
            prefs.activationUsed -> "manual"
            context.checkSelfPermission(PERMISSION) != PackageManager.PERMISSION_GRANTED ->
                if (prefs.permissionDenied) "manual" else "permission-required"
            else -> try {
                manager.setWatchFaceAsActive(slotId)
                prefs.activationUsed = true
                "active"
            } catch (error: SetWatchFaceAsActiveException) {
                if (error.errorCode == SetWatchFaceAsActiveException.ERROR_MAXIMUM_ATTEMPTS_REACHED) {
                    prefs.activationUsed = true
                }
                "manual"
            }
        }
        prefs.record(config, result)
        WearSync.publishStatus(context, config, ack = true)
        return "$result:${config.face.key}"
    }
}
