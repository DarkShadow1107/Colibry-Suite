package com.colibry.files

import android.app.Activity
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val storageChannel = "com.colibry.files/storage"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStorageInfo" -> {
                        val path = call.argument<String>("path")
                        result.success(getStorageInfo(path))
                    }
                    "getExternalStoragePaths" -> result.success(getExternalStoragePaths())
                    "openManageStorageSettings" -> {
                        result.success(openManageStorageSettings())
                    }
                    "getSdkInt" -> {
                        result.success(Build.VERSION.SDK_INT.toString())
                    }
                    "canRequestPackageInstalls" -> result.success(canRequestPackageInstalls())
                    "openInstallSettings" -> result.success(openInstallSettings())
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        result.success(if (path == null) false else installApk(path))
                    }
                    "installApkTemporarily" -> {
                        val path = call.argument<String>("path")
                        result.success(if (path == null) false else installApkTemporarily(path))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun canRequestPackageInstalls(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }

    private fun openInstallSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
            intent.data = Uri.fromParts("package", packageName, null)
            startActivity(intent)
            true
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    private fun installApk(path: String): Boolean {
        return try {
            val file = File(path)
            if (!file.exists() || !file.isFile) return false
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    /**
     * Installs an APK without keeping it on the device.
     *
     * PackageInstaller copies the bytes into its own session storage, so the
     * temporary file can be deleted as soon as the session is committed.
     * Used for APKs opened from network locations or the trash.
     */
    private fun installApkTemporarily(path: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP) return false
        val file = File(path)
        if (!file.exists() || !file.isFile) return false
        if (!canRequestPackageInstalls()) return false
        return try {
            val installer = packageManager.packageInstaller
            val params = PackageInstaller.SessionParams(
                PackageInstaller.SessionParams.MODE_FULL_INSTALL
            )
            val sessionId = installer.createSession(params)
            installer.openSession(sessionId).use { session ->
                file.inputStream().use { input ->
                    session.openWrite("colibry-apk", 0, file.length()).use { output ->
                        input.copyTo(output)
                        session.fsync(output)
                    }
                }
                val intent = Intent(this, InstallResultReceiver::class.java).apply {
                    putExtra(PackageInstaller.EXTRA_SESSION_ID, sessionId)
                }
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
                val pending = PendingIntent.getBroadcast(this, sessionId, intent, flags)
                session.commit(pending.intentSender)
            }
            file.delete()
            true
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    private fun getExternalStoragePaths(): List<String> {
        val paths = mutableListOf<String>()
        try {
            paths.add(Environment.getExternalStorageDirectory().absolutePath)
            val dirs = getExternalFilesDirs(null)
            for (dir in dirs) {
                if (dir != null) {
                    val parent = dir.parentFile?.parentFile?.parentFile?.parentFile
                    if (parent != null && parent.absolutePath.contains("storage") && !paths.contains(parent.absolutePath)) {
                        paths.add(parent.absolutePath)
                    }
                }
            }
            val mountPattern = "storage"
            val mountsFile = java.io.File("/proc/mounts")
            if (mountsFile.exists() && mountsFile.canRead()) {
                mountsFile.forEachLine { line ->
                    val parts = line.split(" ")
                    if (parts.size >= 2) {
                        val mountPoint = parts[1]
                        if (mountPoint.startsWith("/$mountPattern/") &&
                            mountPoint != "/$mountPattern/emulated" &&
                            mountPoint != "/$mountPattern/self" &&
                            !paths.contains(mountPoint) &&
                            !mountPoint.contains("emulated")) {
                            val dir = java.io.File(mountPoint)
                            if (dir.exists() && dir.canRead()) {
                                paths.add(mountPoint)
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
        return paths.distinct()
    }

    private fun getStorageInfo(path: String?): Map<String, Any> {
        val result = HashMap<String, Any>()
        try {
            val targetPath = path ?: Environment.getExternalStorageDirectory().absolutePath
            val statFs = StatFs(targetPath)
            val blockSize = statFs.blockSizeLong
            val totalBlocks = statFs.blockCountLong
            val availableBlocks = statFs.availableBlocksLong
            val totalBytes = totalBlocks * blockSize
            val freeBytes = availableBlocks * blockSize
            val usedBytes = totalBytes - freeBytes
            result["totalSpace"] = totalBytes
            result["freeSpace"] = freeBytes
            result["usedSpace"] = usedBytes
            result["path"] = targetPath
        } catch (e: Exception) {
            result["error"] = e.message ?: "unknown"
        }
        return result
    }

    private fun openManageStorageSettings(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION)
                intent.data = Uri.fromParts("package", packageName, null)
                intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
                startActivity(intent)
            } else {
                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                intent.data = Uri.fromParts("package", packageName, null)
                intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
                startActivity(intent)
            }
            true
        } catch (e: Exception) {
            try {
                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                intent.data = Uri.fromParts("package", packageName, null)
                intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
                startActivity(intent)
                true
            } catch (e2: Exception) {
                false
            }
        }
    }
}
