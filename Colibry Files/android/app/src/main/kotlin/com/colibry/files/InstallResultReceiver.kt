package com.colibry.files

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.widget.Toast

/**
 * Result of a PackageInstaller session committed by
 * [MainActivity.installApkTemporarily]. The APK itself is already gone; this
 * only reports a failure to the user.
 */
class InstallResultReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val status = intent.getIntExtra(
            PackageInstaller.EXTRA_STATUS,
            PackageInstaller.STATUS_FAILURE
        )
        if (status == PackageInstaller.STATUS_SUCCESS) return
        val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        Toast.makeText(
            context,
            message ?: "The app could not be installed",
            Toast.LENGTH_LONG
        ).show()
    }
}
