package com.colibry.desktop

import android.app.Activity
import android.app.AlertDialog
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher
import com.colibry.desktop.engine.MirrorService
import com.colibry.desktop.linux.FedoraDesktopView
import com.colibry.desktop.linux.FedoraDesktopView.ConnectionState
import com.colibry.desktop.linux.FedoraDesktopView.TouchMode
import com.colibry.desktop.linux.FedoraEnvironment
import com.colibry.desktop.linux.LinuxDistro
import com.colibry.desktop.linux.LinuxViewportSize
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/** Full-screen guest on the Android device, independent of external presentations. */
class LinuxScreenActivity : Activity() {
    private enum class DisplayMode(val startupMessage: String) {
        MATCH_SCREEN("Starting Linux…"),
        MATCH_SCREEN_720("Retrying Linux at 720p…"),
        STANDARD_720("Trying standard 1280×720…"),
    }

    private val uiScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val showControls = OnBackInvokedCallback { showSessionControls() }
    private lateinit var guest: FedoraDesktopView
    private lateinit var environment: FedoraEnvironment
    private lateinit var surface: FrameLayout
    private lateinit var status: TextView
    private var connectionUpdates: Job? = null
    private var viewport: LinuxViewportSize? = null
    private var startAttempted = false
    private var started = false
    private var displayMode = DisplayMode.MATCH_SCREEN
    private val launchFailures = mutableListOf<String>()
    private var keepAwake = true
    private var error: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val distro = LinuxDistro.fromId(intent.getStringExtra("distro"))
        environment = (application as ColibryDesktopApp).environments.getValue(distro)

        window.setDecorFitsSystemWindows(false)
        window.attributes = window.attributes.apply {
            layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        status = TextView(this).apply {
            gravity = Gravity.CENTER
            textSize = 15f
            setTextColor(Color.WHITE)
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
            val padding = (24 * resources.displayMetrics.density).toInt()
            setPadding(padding, padding, padding, padding)
        }
        surface = FrameLayout(this).apply {
            addView(status, FrameLayout.LayoutParams(-1, -2, Gravity.CENTER))
            addOnLayoutChangeListener { view, _, _, _, _, _, _, _, _ ->
                updateViewport(view.width, view.height)
            }
        }
        attachViewer()
        setContentView(surface)
        hideSystemBars()
        onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT, showControls)
    }

    private fun updateViewport(width: Int, height: Int) {
        if (isFinishing || isDestroyed || error != null || width <= 1 || height <= 1) return
        viewport = LinuxViewportSize(width, height)
        guest.resizeDesktop(sessionSize())
        if (startAttempted) return

        startAttempted = true
        // Start after traversal, using the most recent measured viewport.
        surface.post {
            if (!isFinishing && !isDestroyed) startSession()
        }
    }

    private fun attachViewer() {
        connectionUpdates?.cancel()
        val view = FedoraDesktopView(this, onDevice = true, resizeWithWindow = displayMode == DisplayMode.MATCH_SCREEN)
        guest = view
        surface.addView(view, 0, FrameLayout.LayoutParams(-1, -1))
        view.requestFocus()
        connectionUpdates = uiScope.launch {
            view.connectionState.collect(::updateStatus)
        }
    }

    private fun sessionSize(): LinuxViewportSize {
        if (displayMode == DisplayMode.STANDARD_720) return STANDARD_SIZE
        val available = checkNotNull(viewport)
        val lowerLoad = displayMode == DisplayMode.MATCH_SCREEN_720 ||
            intent.getBooleanExtra(MirrorService.EXTRA_LOWER_DISPLAY_LOAD, false)
        return LinuxViewportSize.forOnDeviceViewport(available.width, available.height, lowerLoad)
    }

    private fun startSession() {
        val view = guest
        val size = sessionSize()
        view.resizeDesktop(size)
        Log.i(TAG, "Starting ${environment.distro.title} at ${size.width}×${size.height} ($displayMode)")
        try {
            started = environment.startGraphics(view, size.width, size.height, view::run) { failure ->
                if (!isFinishing && !isDestroyed && guest === view) onSessionEnded(view, size, failure)
            }
        } catch (failure: RuntimeException) {
            Log.e(TAG, "Could not launch the on-device Linux session", failure)
            showError(failure.message ?: "Android could not start the Linux viewer.")
            return
        }
        if (!started) showError("Linux is busy or unavailable. Close this session and try again after the other operation completes.")
    }

    private fun onSessionEnded(view: FedoraDesktopView, size: LinuxViewportSize, failure: String?) {
        started = false
        if (failure == null && view.receivedFrame) {
            finish()
            return
        }
        val detail = failure ?: "${environment.distro.title} exited before showing its desktop."
        val nextMode = when (displayMode) {
            DisplayMode.MATCH_SCREEN -> DisplayMode.MATCH_SCREEN_720
            DisplayMode.MATCH_SCREEN_720 -> DisplayMode.STANDARD_720.takeUnless { size == STANDARD_SIZE }
            DisplayMode.STANDARD_720 -> null
        }
        if (!view.receivedFrame && view.startedDisplayStream) {
            val protocol = if (displayMode == DisplayMode.MATCH_SCREEN) "auto resize" else "basic display"
            launchFailures += "${size.width}×${size.height} ($protocol): $detail"
        }
        if (nextMode != null && !view.receivedFrame && view.startedDisplayStream) {
            Log.w(TAG, "Retrying the on-device Linux session after: $detail")
            displayMode = nextMode
            connectionUpdates?.cancel()
            view.close()
            surface.removeView(view)
            attachViewer()
            startSession()
        } else {
            val hint = "Open ${environment.distro.title} recovery to see the guest output."
            val messages = if (!view.receivedFrame && view.startedDisplayStream) launchFailures
                else launchFailures + detail
            showError("${messages.joinToString("\n\n")}\n\n$hint")
        }
    }

    private fun showError(message: String) {
        Log.w(TAG, message)
        error = message
        guest.close()
        updateStatus(ConnectionState.CLOSED)
    }

    private fun updateStatus(state: ConnectionState) {
        status.text = error ?: when (state) {
            ConnectionState.CONNECTING -> displayMode.startupMessage
            ConnectionState.RECONNECTING -> "Reconnecting to Linux…"
            ConnectionState.CLOSED -> "Linux session ended."
            ConnectionState.READY -> ""
        }
        status.visibility = if (status.text.isNotEmpty()) View.VISIBLE else View.GONE
    }

    private fun showSessionControls() {
        if (error != null) {
            finish()
            return
        }
        AlertDialog.Builder(this).setTitle("Linux session")
            .setItems(arrayOf("Touch mode", if (keepAwake) "Allow screen sleep" else "Keep screen awake")) { _, item ->
                if (item == 0) showTouchModes() else {
                    keepAwake = !keepAwake
                    if (keepAwake) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
            }
            .setNegativeButton("Resume", null)
            .setPositiveButton("Close Linux") { _, _ -> finish() }
            .show()
    }

    private fun showTouchModes() {
        AlertDialog.Builder(this).setTitle("Touch mode")
            .setSingleChoiceItems(arrayOf("Direct touch", "Scroll with one finger", "Right-click next tap"),
                guest.touchMode.ordinal) { dialog, item ->
                guest.touchMode = TouchMode.entries[item]
                dialog.dismiss()
            }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun hideSystemBars() {
        window.insetsController?.let {
            it.systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            it.hide(WindowInsets.Type.systemBars())
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars() else if (::guest.isInitialized) guest.releaseInput()
    }

    override fun onStop() {
        guest.pauseFrames()
        super.onStop()
    }

    override fun onStart() {
        super.onStart()
        if (::guest.isInitialized) guest.resumeFrames()
    }

    override fun onDestroy() {
        onBackInvokedDispatcher.unregisterOnBackInvokedCallback(showControls)
        uiScope.cancel()
        if (started) environment.stopGraphics(guest)
        guest.close()
        super.onDestroy()
    }

    private companion object {
        const val TAG = "ColibryLinuxScreen"
        val STANDARD_SIZE = LinuxViewportSize(1280, 720)
    }
}
