package com.colibry.pdf

import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.colibry.pdf.pdfbox.PdfPlugin

class MainActivity : FlutterActivity() {
    private val refreshChannelName = "zenith/pdf/refresh_rate"
    private val intentChannelName = "zenith/pdf/intents"
    private var pendingUri: String? = null
    private var intentChannel: MethodChannel? = null
    private var saveDestinationResult: MethodChannel.Result? = null
    private var openDocumentResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        rememberDocumentIntent(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        flutterEngine.plugins.add(PdfPlugin())

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, refreshChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestHighRefreshRate" -> {
                        requestHighRefreshRate()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        intentChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            intentChannelName,
        )
        intentChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "pickDocument" -> {
                    if (openDocumentResult != null || saveDestinationResult != null) {
                        result.error("PICKER_BUSY", "A document dialog is already open", null)
                    } else {
                        openDocumentResult = result
                        try {
                            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/pdf"
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                            }, 9042)
                        } catch (error: Exception) {
                            openDocumentResult = null
                            result.error("PICKER_FAILED", error.message, null)
                        }
                    }
                }
                "createDocument" -> {
                    if (saveDestinationResult != null || openDocumentResult != null) {
                        result.error("PICKER_BUSY", "A save dialog is already open", null)
                    } else {
                        saveDestinationResult = result
                        try {
                            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/pdf"
                                putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "document.pdf")
                                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                            }, 9041)
                        } catch (error: Exception) {
                            saveDestinationResult = null
                            result.error("PICKER_FAILED", error.message, null)
                        }
                    }
                }
                "getInitialUri" -> {
                    result.success(pendingUri)
                    pendingUri = null
                }
                "persistUri" -> {
                    val raw = call.argument<String>("uri")
                    if (raw.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        result.success(persistUri(Uri.parse(raw)))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        rememberDocumentIntent(intent)
        val uri = intent.data?.toString() ?: return
        intentChannel?.invokeMethod("openPdf", mapOf("uri" to uri))
    }

    private fun rememberDocumentIntent(intent: Intent?) {
        val uri = intent?.data ?: return
        pendingUri = uri.toString()
        if (uri.scheme == "content") {
            try {
                val takeFlags = intent.flags and
                    (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                if (takeFlags != 0) {
                    contentResolver.takePersistableUriPermission(uri, takeFlags)
                }
            } catch (_: SecurityException) {
                // Some providers grant temporary access only; the current
                // session can still open the document.
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 9042) {
            val pending = openDocumentResult
            openDocumentResult = null
            val uri = if (resultCode == RESULT_OK) data?.data else null
            if (uri != null) persistUri(uri)
            pending?.success(uri?.toString())
            return
        }
        if (requestCode != 9041) return
        val pending = saveDestinationResult
        saveDestinationResult = null
        val uri = if (resultCode == RESULT_OK) data?.data else null
        if (uri != null) persistUri(uri)
        pending?.success(uri?.toString())
    }

    override fun onDestroy() {
        openDocumentResult?.error("ACTIVITY_CLOSED", "The open dialog was closed", null)
        openDocumentResult = null
        saveDestinationResult?.error("ACTIVITY_CLOSED", "The save dialog was closed", null)
        saveDestinationResult = null
        super.onDestroy()
    }

    private fun persistUri(uri: Uri): Boolean {
        if (uri.scheme != "content") return true
        val read = Intent.FLAG_GRANT_READ_URI_PERMISSION
        val write = Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        return try {
            contentResolver.takePersistableUriPermission(uri, read or write)
            true
        } catch (_: SecurityException) {
            try {
                contentResolver.takePersistableUriPermission(uri, read)
                true
            } catch (_: SecurityException) {
                false
            }
        }
    }

    private fun requestHighRefreshRate() {
        runOnUiThread {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val display = display ?: return@runOnUiThread
                val supported = display.supportedModes
                var bestMode = display.mode
                for (mode in supported) {
                    if (mode.modeId == bestMode.modeId) continue
                    if (mode.refreshRate > bestMode.refreshRate) bestMode = mode
                }
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                window.attributes = params
            } else {
                @Suppress("DEPRECATION")
                val display = windowManager.defaultDisplay
                var bestMode = display.mode
                for (mode in display.supportedModes) {
                    if (mode.modeId == bestMode.modeId) continue
                    if (mode.refreshRate > bestMode.refreshRate) bestMode = mode
                }
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                window.attributes = params
            }
        }
    }
}

