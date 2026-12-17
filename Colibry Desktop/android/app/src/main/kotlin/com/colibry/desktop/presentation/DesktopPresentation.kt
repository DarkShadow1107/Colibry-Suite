package com.colibry.desktop.presentation

import android.app.Presentation
import android.content.Context
import android.os.Bundle
import android.os.PowerManager
import android.view.Display
import android.view.KeyEvent
import android.view.WindowInsets
import android.view.WindowInsetsController

class DesktopPresentation(context: Context, display: Display, onError: (String) -> Unit) :
    Presentation(context, display) {
    // Keep the guest CPU running only while this display owns fullscreen Fedora.
    // A partial lock does not light the handset or dismiss its keyguard.
    private val cpu = context.getSystemService(PowerManager::class.java)
        .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Colibry:ExternalFedora").apply { setReferenceCounted(false) }
    val workspace = DesktopWorkspace(
        this.context, this.display, onError,
        onExternalAppOpened = { hide() },
        onWorkspaceRequested = { show() },
        onFedoraFullscreen = { active ->
            val bars = window?.insetsController
            if (active) {
                cpu.acquire()
                bars?.systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                bars?.hide(WindowInsets.Type.systemBars())
            } else {
                if (cpu.isHeld) cpu.release()
                bars?.show(WindowInsets.Type.systemBars())
            }
        },
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(workspace.createView())
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        workspace.handleKey(event) || super.dispatchKeyEvent(event)

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus) workspace.releaseInput()
    }

    override fun dismiss() {
        try {
            workspace.releaseWorkspace()
        } finally {
            if (cpu.isHeld) cpu.release()
            super.dismiss()
        }
    }

    override fun onDetachedFromWindow() {
        // A disconnected display can detach the presentation without dismiss();
        // never leak the guest session or the CPU wake lock.
        try {
            workspace.releaseWorkspace()
        } finally {
            if (cpu.isHeld) cpu.release()
            super.onDetachedFromWindow()
        }
    }
}
