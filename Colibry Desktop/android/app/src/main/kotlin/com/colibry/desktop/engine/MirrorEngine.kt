package com.colibry.desktop.engine

import android.app.Activity
import android.app.Presentation
import android.content.Context
import android.content.Intent
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Handler
import android.os.Looper
import android.view.Surface
import android.view.WindowManager
import com.colibry.desktop.display.AdaptiveResolutionController
import com.colibry.desktop.display.ResolutionProbe
import com.colibry.desktop.display.TargetDisplayInfo
import com.colibry.desktop.presentation.DesktopPresentation
import com.colibry.desktop.presentation.DesktopWorkspace
import com.colibry.desktop.presentation.MirrorPresentation
import com.colibry.desktop.presentation.FedoraPresentation
import com.colibry.desktop.linux.FedoraEnvironment
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

enum class EngineState { IDLE, MIRRORING, PAUSED, DESKTOP }

class MirrorEngine(private val context: Context, private val onStopped: () -> Unit = {}) {
    private val manager = context.getSystemService(MediaProjectionManager::class.java)
    private val displays = context.getSystemService(DisplayManager::class.java)
    private val handler = Handler(Looper.getMainLooper())
    private var projection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var captureSurface: Surface? = null // Borrowed from SurfaceHolder; never release it here.
    private var presentation: Presentation? = null
    private var stopping = false
    private var capturedWidth = 0
    private var capturedHeight = 0
    private val _state = MutableStateFlow(EngineState.IDLE)
    val state: StateFlow<EngineState> = _state
    private val _activeTarget = MutableStateFlow<TargetDisplayInfo?>(null)
    val activeTarget: StateFlow<TargetDisplayInfo?> = _activeTarget
    private val _error = MutableStateFlow<String?>(null)
    val error: StateFlow<String?> = _error
    val adaptiveController = AdaptiveResolutionController()
    var resolutionLimit = context.getSharedPreferences("mirror", 0).getInt("resolutionLimit", 1920)
        private set

    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(id: Int) { }
        override fun onDisplayRemoved(id: Int) {
            if (_activeTarget.value?.displayId == id) reportFailure("The external display disconnected.")
        }
        override fun onDisplayChanged(id: Int) {
            if (_activeTarget.value?.displayId == id) displays.getDisplay(id)?.let {
                _activeTarget.value = ResolutionProbe.probe(context, it)
            }
        }
    }
    private val callback = object : MediaProjection.Callback() {
        override fun onStop() { stop() }
        override fun onCapturedContentResize(width: Int, height: Int) {
            if (width <= 0 || height <= 0 || projection == null) return
            capturedWidth = width
            capturedHeight = height
            (presentation as? MirrorPresentation)?.setContentSize(width, height)
            val (captureWidth, captureHeight) = captureSize(width, height)
            try {
                virtualDisplay?.resize(captureWidth, captureHeight, context.resources.displayMetrics.densityDpi)
            } catch (error: Exception) {
                reportFailure(error.message ?: "Unable to resize screen capture")
            }
        }
    }

    init { displays.registerDisplayListener(displayListener, handler) }
    fun createScreenCaptureIntent(): Intent = manager.createScreenCaptureIntent()
    fun setResolutionLimit(value: Int) {
        resolutionLimit = value.coerceIn(1280, 3840)
        context.getSharedPreferences("mirror", 0).edit().putInt("resolutionLimit", resolutionLimit).apply()
    }
    fun reportFailure(message: String) { stop(); _error.value = message }
    fun clearError() { _error.value = null }

    private fun captureSize(width: Int, height: Int): Pair<Int, Int> {
        val scale = minOf(1f, resolutionLimit.toFloat() / maxOf(width, height))
        return (width * scale).toInt().coerceAtLeast(1) to (height * scale).toInt().coerceAtLeast(1)
    }

    fun startCapture(resultCode: Int, data: Intent, displayId: Int) {
        require(_state.value == EngineState.IDLE) { "Stop the current session first" }
        val display = displays.getDisplay(displayId) ?: error("Display disconnected")
        require(resultCode == Activity.RESULT_OK) { "Screen capture was not allowed" }
        val target = ResolutionProbe.probe(context, display)
        val bounds = context.getSystemService(WindowManager::class.java).maximumWindowMetrics.bounds
        capturedWidth = bounds.width().coerceAtLeast(1)
        capturedHeight = bounds.height().coerceAtLeast(1)
        projection = manager.getMediaProjection(resultCode, data)
        projection!!.registerCallback(callback, handler)
        _activeTarget.value = target
        _state.value = EngineState.MIRRORING
        _error.value = null
        lateinit var view: MirrorPresentation
        view = MirrorPresentation(context, display, onSurfaceReady = { surface ->
            if (presentation !== view || projection == null || stopping) return@MirrorPresentation
            try {
                captureSurface = surface
                if (virtualDisplay == null) {
                    val (captureWidth, captureHeight) = captureSize(capturedWidth, capturedHeight)
                    virtualDisplay = projection!!.createVirtualDisplay("ColibryDesktop-${target.displayId}",
                        captureWidth, captureHeight, context.resources.displayMetrics.densityDpi,
                        DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                        if (_state.value == EngineState.MIRRORING) surface else null, null, handler)
                } else if (_state.value == EngineState.MIRRORING) virtualDisplay?.surface = surface
            } catch (error: Exception) { reportFailure(error.message ?: "Capture surface failed") }
        }, onSurfaceLost = {
            if (presentation === view) {
                virtualDisplay?.surface = null
                captureSurface = null
            }
        })
        presentation = view
        view.setContentSize(capturedWidth, capturedHeight)
        view.setOnDismissListener { if (!stopping && presentation === view) stop() }
        view.show()
    }

    fun startDesktop(displayId: Int, openFedora: Boolean = false) {
        require(_state.value == EngineState.IDLE) { "Stop the current session first" }
        val display = displays.getDisplay(displayId) ?: error("Display disconnected")
        _activeTarget.value = ResolutionProbe.probe(context, display)
        val desktop = DesktopPresentation(context, display) { message -> _error.value = message }
        presentation = desktop
        _state.value = EngineState.DESKTOP
        _error.value = null
        desktop.setOnDismissListener { if (!stopping && presentation === desktop) stop() }
        desktop.show()
        if (openFedora) desktop.workspace.openFedora()
    }
    fun desktop(): DesktopWorkspace? = (presentation as? DesktopPresentation)?.workspace

    internal fun fedoraDisplay(): FedoraPresentation? = presentation as? FedoraPresentation

    internal fun startLinux(displayId: Int, fedora: FedoraEnvironment, lowerDisplayLoad: Boolean) {
        require(_state.value == EngineState.IDLE) { "Stop the current session first" }
        val display = displays.getDisplay(displayId) ?: error("Display disconnected")
        check(fedora.supported && fedora.status.value.graphicsInstalled) { "Install ${fedora.distro.title} desktop first." }
        _activeTarget.value = ResolutionProbe.probe(context, display)
        val view = FedoraPresentation(context, display, fedora, lowerDisplayLoad) { error ->
            if (error == null) stop() else reportFailure(error)
        }
        presentation = view
        _state.value = EngineState.DESKTOP
        _error.value = null
        view.setOnDismissListener { if (!stopping && presentation === view) stop() }
        view.show()
    }

    fun pause() {
        if (_state.value != EngineState.MIRRORING) return
        virtualDisplay?.surface = null
        (presentation as? MirrorPresentation)?.showPaused(true)
        _state.value = EngineState.PAUSED
    }
    fun resume() {
        if (_state.value != EngineState.PAUSED) return
        val surface = captureSurface
        if (surface == null || !surface.isValid) { _error.value = "The display surface is unavailable"; return }
        virtualDisplay?.surface = surface
        (presentation as? MirrorPresentation)?.showPaused(false)
        _state.value = EngineState.MIRRORING
    }
    fun stop() {
        if (stopping) return
        stopping = true
        val wasActive = _state.value != EngineState.IDLE || projection != null
        _state.value = EngineState.IDLE
        virtualDisplay?.release(); virtualDisplay = null
        captureSurface = null
        capturedWidth = 0; capturedHeight = 0
        val oldPresentation = presentation; presentation = null
        oldPresentation?.dismiss()
        val oldProjection = projection; projection = null
        oldProjection?.unregisterCallback(callback)
        oldProjection?.stop()
        _activeTarget.value = null
        adaptiveController.reset()
        stopping = false
        if (wasActive) onStopped()
    }
    fun dispose() { stop(); displays.unregisterDisplayListener(displayListener); handler.removeCallbacksAndMessages(null) }
    fun getActiveDisplay(): TargetDisplayInfo? = _activeTarget.value
}
