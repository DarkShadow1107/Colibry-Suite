package com.colibry.desktop

import android.app.Activity
import android.app.ActivityManager
import android.app.ActivityOptions
import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Bundle
import android.view.Display
import android.view.KeyEvent
import android.view.View
import android.widget.FrameLayout
import android.widget.Toast
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.colibry.desktop.presentation.DesktopWorkspace
import com.colibry.desktop.cast.WorkspaceBrowserReceiver

/** Android manages this workspace as a resizable task, including on DeX. */
class DesktopActivity : Activity() {
    private lateinit var workspace: DesktopWorkspace
    private lateinit var surface: View
    private var receiver: WorkspaceBrowserReceiver? = null
    private var receiverDetails: String? = null
    private var receiverDialog: AlertDialog? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val target = display ?: run { finish(); return }
        workspace = DesktopWorkspace(this, target, onError = { message ->
            Toast.makeText(this, message, Toast.LENGTH_LONG).show()
        }, onExit = ::finish, onBrowserSharing = ::shareWorkspace, onFedoraFullscreen = { active ->
            val bars = window.insetsController
            if (active) {
                bars?.systemBarsBehavior = android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                bars?.hide(android.view.WindowInsets.Type.systemBars())
            } else bars?.show(android.view.WindowInsets.Type.systemBars())
        })
        val container = FrameLayout(this)
        surface = workspace.createView()
        container.addView(surface)
        ViewCompat.setOnApplyWindowInsetsListener(container) { view, insets ->
            val room = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout() or
                    WindowInsetsCompat.Type.ime(),
            )
            view.setPadding(room.left, room.top, room.right, room.bottom)
            insets
        }
        setContentView(container)
        if (savedInstanceState == null) handleRequest(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (::workspace.isInitialized) handleRequest(intent)
    }

    private fun handleRequest(request: Intent) {
        val openFedora = request.getBooleanExtra(OPEN_FEDORA, false)
        val share = request.getBooleanExtra(SHARE_WORKSPACE, false)
        request.removeExtra(OPEN_FEDORA)
        request.removeExtra(SHARE_WORKSPACE)
        surface.post {
            if (isFinishing || isDestroyed || !surface.isShown) return@post
            if (openFedora) workspace.openFedora()
            if (share) shareWorkspace()
        }
    }

    private fun shareWorkspace() {
        if (receiver == null) {
            receiver = WorkspaceBrowserReceiver(this, surface, onReady = { url, code ->
                receiverDetails = "On the receiving display, open $url and enter:\n\n$code\n\n" +
                    "Only this workspace is shared, without audio. Use a trusted local network; the link uses HTTP."
                surface.keepScreenOn = true
                showReceiverDetails()
            }, onFailure = { error ->
                stopSharing()
                Toast.makeText(this, error, Toast.LENGTH_LONG).show()
            }).also { it.start() }
        }
        showReceiverDetails()
    }

    private fun showReceiverDetails() {
        receiverDialog?.dismiss()
        receiverDialog = AlertDialog.Builder(this)
            .setTitle("Wireless browser sharing")
            .setMessage(receiverDetails ?: "Finding a local network address…")
            .setPositiveButton("Back to workspace", null)
            .setNegativeButton("Stop sharing") { _, _ -> stopSharing() }
            .show()
    }

    private fun stopSharing() {
        receiverDialog?.dismiss()
        receiverDialog = null
        receiver?.close()
        receiver = null
        receiverDetails = null
        if (::surface.isInitialized) surface.keepScreenOn = false
    }

    override fun onStart() {
        super.onStart()
        if (::workspace.isInitialized) workspace.setForeground(true)
    }

    override fun onStop() {
        stopSharing()
        if (::workspace.isInitialized) workspace.setForeground(false)
        super.onStop()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus && ::workspace.isInitialized) workspace.releaseInput()
    }

    override fun onDestroy() {
        if (::workspace.isInitialized) workspace.releaseWorkspace()
        super.onDestroy()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        (::workspace.isInitialized && workspace.handleKey(event)) || super.dispatchKeyEvent(event)

    companion object {
        private const val OPEN_FEDORA = "open_fedora"
        private const val SHARE_WORKSPACE = "share_workspace"

        fun open(context: Context, displayId: Int = context.display?.displayId ?: Display.DEFAULT_DISPLAY,
            fedora: Boolean = false, share: Boolean = false) {
            val intent = Intent(context, DesktopActivity::class.java).apply {
                // A document per display lets Android reuse an existing workspace
                // without pulling the phone's workspace onto the monitor.
                data = Uri.parse("colibry-workspace://display/$displayId")
                addFlags(Intent.FLAG_ACTIVITY_NEW_DOCUMENT)
                putExtra(OPEN_FEDORA, fedora)
                putExtra(SHARE_WORKSPACE, share)
            }
            try {
                val display = context.getSystemService(DisplayManager::class.java)?.getDisplay(displayId)
                check(display?.isValid == true) { "The selected display disconnected." }
                val manager = context.getSystemService(ActivityManager::class.java)
                check(manager?.isActivityStartAllowedOnDisplay(context, displayId, intent) == true) {
                    "Android does not allow an app window on this display."
                }
                context.startActivity(intent, ActivityOptions.makeBasic().apply {
                    launchDisplayId = displayId
                }.toBundle())
            } catch (failure: RuntimeException) {
                Toast.makeText(context, failure.message ?: "Could not open the workspace.", Toast.LENGTH_LONG).show()
            }
        }
    }
}
