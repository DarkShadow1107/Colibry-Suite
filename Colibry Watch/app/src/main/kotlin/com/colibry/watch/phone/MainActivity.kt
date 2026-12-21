package com.colibry.watch.phone

import android.os.BatteryManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.colibry.watch.phone.data.AppPreferences
import com.colibry.watch.phone.data.WatchController
import com.colibry.watch.phone.ui.AmbientBackground
import com.colibry.watch.phone.ui.ColibryWatchTheme
import com.colibry.watch.phone.ui.FaceSheet
import com.colibry.watch.phone.ui.HomeScreen
import com.colibry.watch.phone.ui.SettingsSheet
import com.colibry.watch.phone.ui.ThemeSheet
import com.colibry.watch.shared.FaceCategory
import com.colibry.watch.shared.SuiteTheme
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.shared.WatchFaceId

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent { ColibryWatchRoot() }
    }
}

@Composable
private fun ColibryWatchRoot() {
    val context = LocalContext.current
    val preferences = remember { AppPreferences(context) }
    var suite by remember { mutableStateOf(SuiteTheme.byId(preferences.themeId)) }
    var faceThemes by remember { mutableStateOf(WatchFaceId.all.associateWith(preferences::faceTheme)) }
    var autoPush by remember { mutableStateOf(preferences.autoPush) }
    var livePreviews by remember { mutableStateOf(preferences.livePreviews) }
    var reduceMotion by remember { mutableStateOf(preferences.reduceMotion) }
    val controller = remember { WatchController(context) }
    DisposableEffect(controller) {
        controller.start()
        onDispose { controller.stop() }
    }
    val devices by controller.devices.collectAsState()
    val status by controller.status.collectAsState()
    val pushing by controller.pushing.collectAsState()
    val note by controller.note.collectAsState()
    val device = devices.firstOrNull()

    var filter by remember { mutableStateOf<FaceCategory?>(null) }
    var openFace by remember { mutableStateOf<WatchFaceId?>(null) }
    var showTheme by remember { mutableStateOf(false) }
    var showSettings by remember { mutableStateOf(false) }
    val phoneBattery = rememberPhoneBattery()
    val previewBattery = status?.battery?.takeIf { it >= 0 } ?: phoneBattery

    fun themeFor(face: WatchFaceId) = faceThemes[face]
        ?: status?.takeIf { it.face == face }?.theme ?: preferences.defaultFaceTheme

    fun push(face: WatchFaceId) {
        val target = device ?: return
        controller.push(WatchConfig(face, themeFor(face), System.currentTimeMillis()), target)
    }

    fun selectTheme(theme: SuiteTheme) {
        suite = theme
        preferences.themeId = theme.id
    }

    fun chooseFace(face: WatchFaceId) {
        openFace = face
        if (autoPush) push(face)
    }

    ColibryWatchTheme(suite) {
        Box(Modifier.fillMaxSize()) {
            AmbientBackground(suite, reduceMotion)
            Box(Modifier.fillMaxSize().safeDrawingPadding()) {
                HomeScreen(
                    suite = suite,
                    themeFor = ::themeFor,
                    device = device,
                    deviceCount = devices.size,
                    status = status,
                    pushing = pushing,
                    note = note,
                    filter = filter,
                    livePreviews = livePreviews && openFace == null && !showSettings && !showTheme,
                    reduceMotion = reduceMotion,
                    batteryPercent = previewBattery,
                    onFilter = { filter = it },
                    onFace = ::chooseFace,
                    onTheme = { showTheme = true },
                    onSettings = { showSettings = true },
                    onRefresh = controller::refresh,
                    onPushCurrent = { push(status?.face ?: WatchFaceId.TETRIS) },
                    onDismissNote = controller::dismissNote,
                )
            }
        }
        openFace?.let { face ->
            FaceSheet(
                face = face,
                suite = themeFor(face),
                device = device,
                status = status,
                note = note,
                batteryPercent = previewBattery,
                pushing = pushing,
                livePreviews = livePreviews,
                reduceMotion = reduceMotion,
                onDismiss = { openFace = null },
                onSend = { push(face) },
                onSave = { controller.saveFaceApk(WatchConfig(face, themeFor(face))) },
                onTheme = { theme ->
                    preferences.setFaceTheme(face, theme)
                    faceThemes = faceThemes + (face to theme)
                    controller.dismissNote()
                    if (autoPush) push(face)
                },
            )
        }
        if (showTheme) {
            ThemeSheet(suite = suite, onSelect = ::selectTheme, onDismiss = { showTheme = false })
        }
        if (showSettings) {
            SettingsSheet(
                suite = suite,
                autoPush = autoPush,
                livePreviews = livePreviews,
                reduceMotion = reduceMotion,
                onAutoPush = { autoPush = it; preferences.autoPush = it },
                onLivePreviews = { livePreviews = it; preferences.livePreviews = it },
                onReduceMotion = { reduceMotion = it; preferences.reduceMotion = it },
                onDismiss = { showSettings = false },
            )
        }
    }
}

@Composable
private fun rememberPhoneBattery(): Int {
    val context = LocalContext.current
    return remember(context) {
        context.getSystemService(BatteryManager::class.java)
            ?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: -1
    }
}
