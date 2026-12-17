package com.colibry.island.ui

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.*
import com.colibry.island.core.system.AlarmCreationDispatch
import com.colibry.island.core.system.openAlarmCreation
import com.colibry.island.core.tr

/** Dedicated input window; never focus or repurpose the running island/notification windows. */
internal class SystemAlarmActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            IslandTheme {
                AppSystemBars()
                var failure by remember { mutableStateOf<String?>(null) }
                SystemAlarmDialog(onDismiss = { finish() }, error = failure, onConfirm = { request ->
                    when (openAlarmCreation(this, request, tr("Choose Clock"))) {
                        AlarmCreationDispatch.OPENED_CLOCK -> finish()
                        AlarmCreationDispatch.UNAVAILABLE -> failure = tr("No Clock app is available.")
                        AlarmCreationDispatch.FAILED -> failure = tr("Could not open Clock. Please try again.")
                    }
                })
            }
        }
    }
}
