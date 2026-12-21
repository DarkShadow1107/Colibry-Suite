package com.colibry.wear

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import java.io.File

/** Explicit, non-exported callback so confirmation also works after activity recreation. */
open class InstallReceiver : BroadcastReceiver() {
    companion object {
        const val PERMISSION = 91

        fun askPermission(activity: Activity): Boolean {
            val uri = Uri.parse("package:${activity.packageName}")
            for (action in listOf(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Settings.ACTION_APPLICATION_DETAILS_SETTINGS)) {
                try {
                    activity.startActivityForResult(Intent(action, uri), PERMISSION)
                    return true
                } catch (_: Exception) { /* Some watches omit the per-source screen. */ }
            }
            return false
        }

        /** Call on a worker thread. Android owns the staged copy after commit. */
        fun submit(
            context: Context,
            apk: File,
            receiver: Class<out InstallReceiver> = InstallReceiver::class.java,
            beforeCommit: (Int) -> Unit = {},
        ) {
            check(context.packageManager.canRequestPackageInstalls()) { "Allow app installs in Settings first." }
            val installer = context.packageManager.packageInstaller
            val size = apk.length()
            check(size > 0) { "Empty or missing APK" }
            val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
                setSize(size)
                if (Build.VERSION.SDK_INT >= 31) {
                    setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED)
                }
            }
            val id = installer.createSession(params)
            try {
                installer.openSession(id).use { session ->
                    session.openWrite("base.apk", 0, size).use { output ->
                        apk.inputStream().use { check(it.copyTo(output) == size) { "Incomplete APK" } }
                        session.fsync(output)
                    }
                    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                        (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                    val callback = Intent(context, receiver).putExtra(PackageInstaller.EXTRA_SESSION_ID, id)
                    val result = PendingIntent.getBroadcast(context, id, callback, flags)
                    beforeCommit(id)
                    session.commit(result.intentSender)
                }
            } catch (e: Exception) {
                runCatching { installer.abandonSession(id) }
                throw e
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        val message = when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = intent.getParcelableExtra(Intent.EXTRA_INTENT) as? Intent
                try {
                    context.startActivity(checkNotNull(confirm).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    return
                } catch (_: Exception) {
                    val id = intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -1)
                    runCatching { context.packageManager.packageInstaller.abandonSession(id) }
                    "This watch could not open the system installer."
                }
            }
            PackageInstaller.STATUS_SUCCESS -> "App installed"
            PackageInstaller.STATUS_FAILURE_ABORTED -> "Installation canceled"
            else -> intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: "Installation failed ($status)"
        }
        Toast.makeText(context, message, Toast.LENGTH_LONG).show()
        finished(context, intent, status == PackageInstaller.STATUS_SUCCESS)
    }

    protected open fun finished(context: Context, intent: Intent, success: Boolean) = Unit
}
