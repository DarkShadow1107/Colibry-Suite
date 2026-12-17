package com.colibry.desktop

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Bundle
import android.os.IBinder
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.colibry.desktop.engine.MirrorService
import com.colibry.desktop.linux.FedoraEnvironment
import com.colibry.desktop.ui.screens.HomeScreen
import com.colibry.desktop.ui.theme.ColibryDesktopTheme

class MainActivity : ComponentActivity() {
    private var service by mutableStateOf<MirrorService?>(null)
    private var bound = false
    private val notificationPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { }
    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            service = (binder as? MirrorService.LocalBinder)?.service
        }
        override fun onServiceDisconnected(name: ComponentName?) { service = null }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            ColibryDesktopTheme {
                Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    val owner = service
                    if (owner == null) Text("Connecting to display service…") else HomeScreen(owner)
                }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        if (!bound) bound = bindService(Intent(this, MirrorService::class.java), connection, Context.BIND_AUTO_CREATE)
    }

    fun requestNotificationPermission() { notificationPermission.launch(Manifest.permission.POST_NOTIFICATIONS) }

    override fun onDestroy() {
        if (isFinishing) {
            val app = application as ColibryDesktopApp
            val environment = app.busyDistro.value?.let(app.environments::getValue)
            if (environment?.status?.value?.operation !in setOf(FedoraEnvironment.GRAPHICAL_OPERATION, FedoraEnvironment.SETUP_OPERATION)) {
                environment?.stop()
            }
        }
        // Keep the binding during Android's consent picker. Unbinding in
        // onStop destroyed the idle service before the capture result returned.
        if (bound) { unbindService(connection); bound = false }
        service = null
        super.onDestroy()
    }
}
