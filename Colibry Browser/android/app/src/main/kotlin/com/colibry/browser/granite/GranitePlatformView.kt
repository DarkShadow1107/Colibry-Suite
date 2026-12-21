package com.colibry.browser.granite

import android.content.Context
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.URLUtil
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.mozilla.geckoview.AllowOrDeny
import org.mozilla.geckoview.GeckoResult
import org.mozilla.geckoview.GeckoRuntime
import org.mozilla.geckoview.GeckoSession
import org.mozilla.geckoview.GeckoView
import org.mozilla.geckoview.GeckoSessionSettings
import org.mozilla.geckoview.WebResponse
import java.io.File
import java.io.IOException
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max

class GranitePlatformView(
    context: Context,
    viewId: Int,
    messenger: BinaryMessenger,
    initialUrl: String?,
    privateMode: Boolean,
    settings: Map<*, *>?,
) : PlatformView, MethodChannel.MethodCallHandler {

    private val appContext = context.applicationContext
    private val geckoView: GeckoView
    private val session: GeckoSession
    private val reader: PageReader?
    private var active = true
    private var pageReady = false
    private val channel: MethodChannel
    private val delegate = Delegate()
    private var currentUrl: String = "about:blank"
    private var lastSentProgress = -1
    private var findGeneration = 0
    private var loadFailed = false
    private var canGoBack: Boolean = false
    private var canGoForward: Boolean = false
    private var pendingInitialUrl: String? = initialUrl
    private var disposed = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private val downloadExecutor = Executors.newFixedThreadPool(2)
    private val downloads = ConcurrentHashMap<String, DownloadTask>()

    private data class ReservedDownload(
        val target: File,
        val temporary: File,
        val reservation: File,
    )

    private data class DownloadTask(
        val body: java.io.InputStream,
        val target: File,
        val temporary: File,
        val reservation: File,
        val bytesTotal: Long,
        val cancelled: AtomicBoolean = AtomicBoolean(false),
    )

    init {
        val runtime = GeckoRuntime.getDefault(context)
        geckoView = GeckoView(context)
        session = GeckoSession(GeckoSessionSettings.Builder().usePrivateMode(privateMode).build()).apply {
            contentDelegate = delegate
            navigationDelegate = delegate
            progressDelegate = delegate
            permissionDelegate = delegate
        }
        geckoView.setSession(session)
        session.open(runtime)
        reader = if (privateMode) null else PageReader(session, { !disposed && pageReady && !loadFailed }) {
            // Flutter can host AndroidView in a non-focusable virtual display.
            // The activity checks window focus separately before sending to Agent.
            active && geckoView.isShown
        }.also { it.install(runtime) }
        channel = MethodChannel(messenger, "zenith/granite/gecko/$viewId")
        channel.setMethodCallHandler(this)
        applySettings(settings)

        // Wait for the Dart handler before requesting its navigation policy.
    }

    override fun getView(): View = geckoView

    override fun dispose() {
        if (disposed) return
        disposed = true
        reader?.close()
        findGeneration++
        channel.setMethodCallHandler(null)
        downloads.values.forEach { task ->
            task.cancelled.set(true)
            try { task.body.close() } catch (_: Exception) {}
        }
        downloads.clear()
        downloadExecutor.shutdownNow()
        try {
            geckoView.releaseSession()
        } catch (_: Throwable) {}
        runCatching { session.close() }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed) {
            result.error("CLOSED", "Tab closed", null)
            return
        }
        try {
            handleCommand(call, result)
        } catch (error: RuntimeException) {
            result.error("COMMAND_FAILED", error.message, null)
        }
    }

    private fun handleCommand(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "applySettings" -> { applySettings(call.arguments as? Map<*, *>); result.success(null) }
            "attach" -> {
                val url = call.argument<String>("url") ?: pendingInitialUrl
                pendingInitialUrl = null
                if (!url.isNullOrBlank() && url != "about:blank") {
                    if (reader == null) session.loadUri(url)
                    else reader.whenReady { if (currentUrl == "about:blank") session.loadUri(url) }
                }
                result.success(null)
            }
            "loadUrl" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrEmpty()) {
                    result.error("BAD_URL", "url is null or empty", null)
                    return
                }
                session.loadUri(url)
                currentUrl = url
                result.success(null)
            }
            "reload" -> {
                session.reload()
                result.success(null)
            }
            "stopLoading" -> {
                session.stop()
                result.success(null)
            }
            "goBack" -> {
                session.goBack()
                result.success(null)
            }
            "goForward" -> {
                session.goForward()
                result.success(null)
            }
            "canGoBack" -> result.success(canGoBack)
            "canGoForward" -> result.success(canGoForward)
            "currentUrl" -> result.success(currentUrl)
            "setActive" -> {
                active = call.argument<Boolean>("active") ?: true
                session.setActive(active)
                result.success(null)
            }
            "findAll" -> {
                find(call.argument<String>("query"), GeckoSession.FINDER_FIND_FORWARD)
                result.success(null)
            }
            "findNext" -> {
                find(null, if (call.argument<Boolean>("forward") != false) GeckoSession.FINDER_FIND_FORWARD else GeckoSession.FINDER_FIND_BACKWARDS)
                result.success(null)
            }
            "clearFind" -> {
                findGeneration++
                session.finder.clear()
                result.success(null)
            }
            "setShouldHandleExternalLinks" -> {
                result.success(null)
            }
            "cancelDownload" -> {
                val id = call.argument<String>("id")
                val task = id?.let { downloads[it] }
                if (task == null) {
                    result.success(false)
                } else {
                    task.cancelled.set(true)
                    try { task.body.close() } catch (_: Exception) {}
                    result.success(true)
                }
            }
            "readPage" -> if (reader != null) reader.read(result) else result.success(null)
            "evaluateJavascript" -> {
                result.error("UNSUPPORTED", "Page scripting is not exposed by this Gecko bridge", null)
            }
            else -> result.notImplemented()
        }
    }

    private fun find(query: String?, flags: Int) {
        val generation = ++findGeneration
        session.finder.setDisplayFlags(GeckoSession.FINDER_DISPLAY_HIGHLIGHT_ALL)
        session.finder.find(query, flags).accept { match ->
            if (!disposed && generation == findGeneration && match != null) {
                channel.invokeMethod("onFindResult", mapOf("active" to match.current, "total" to match.total.coerceAtLeast(0)))
            }
        }
    }

    private fun applySettings(values: Map<*, *>?) {
        session.settings.apply {
            allowJavascript = values?.get("javaScript") != false
            useTrackingProtection = values?.get("blockTrackers") != false
            suspendMediaWhenInactive = true
            val desktop = values?.get("desktopMode") == true
            userAgentMode = if (desktop) GeckoSessionSettings.USER_AGENT_MODE_DESKTOP else GeckoSessionSettings.USER_AGENT_MODE_MOBILE
            viewportMode = if (desktop) GeckoSessionSettings.VIEWPORT_MODE_DESKTOP else GeckoSessionSettings.VIEWPORT_MODE_MOBILE
            userAgentOverride = (values?.get("userAgent") as? String)?.takeIf { it.isNotBlank() && it != "Default" }
        }
    }

    private inner class Delegate : GeckoSession.ContentDelegate,
                                   GeckoSession.NavigationDelegate,
                                   GeckoSession.ProgressDelegate,
                                   GeckoSession.PermissionDelegate {

        override fun onTitleChange(session: GeckoSession, title: String?) {
            channel.invokeMethod("onTitleChanged", title)
        }

        override fun onExternalResponse(session: GeckoSession, response: WebResponse) {
            val body = response.body
            val scheme = try {
                android.net.Uri.parse(response.uri).scheme?.lowercase()
            } catch (_: Exception) {
                null
            }
            if (body == null || (scheme != "http" && scheme != "https") || disposed) {
                try { body?.close() } catch (_: Exception) {}
                return
            }

            val contentDisposition = response.header("Content-Disposition")
            val contentType = response.header("Content-Type")?.substringBefore(';')
            val guessedName = URLUtil.guessFileName(
                response.uri,
                contentDisposition,
                contentType,
            )
            val id = UUID.randomUUID().toString()
            val reserved = try {
                reserveDownload(id, guessedName)
            } catch (_: Exception) {
                null
            }
            if (reserved == null) {
                try { body.close() } catch (_: Exception) {}
                return
            }
            val target = reserved.target
            val temporary = reserved.temporary
            val bytesTotal = response.header("Content-Length")?.toLongOrNull()?.coerceAtLeast(0) ?: 0L
            try {
                response.setReadTimeoutMillis(60_000)
            } catch (_: Exception) {}

            channel.invokeMethod(
                "onExternalResponse",
                mapOf(
                    "id" to id,
                    "url" to response.uri,
                    "filename" to target.name,
                    "mimeType" to contentType,
                    "bytesTotal" to bytesTotal,
                    "savedPath" to target.absolutePath,
                ),
                object : MethodChannel.Result {
                    override fun success(value: Any?) {
                        if (value != true || disposed) {
                            closeRejectedDownload(body, reserved)
                            return
                        }
                        val task = DownloadTask(
                            body,
                            target,
                            temporary,
                            reserved.reservation,
                            bytesTotal,
                        )
                        downloads[id] = task
                        try {
                            downloadExecutor.execute { transferDownload(id, task) }
                        } catch (_: Exception) {
                            downloads.remove(id)
                            closeRejectedDownload(body, reserved)
                            reportDownload(
                                id,
                                "failed",
                                0,
                                bytesTotal,
                                target,
                                "Could not start the download.",
                            )
                        }
                    }

                    override fun error(code: String, message: String?, details: Any?) {
                        closeRejectedDownload(body, reserved)
                    }

                    override fun notImplemented() {
                        closeRejectedDownload(body, reserved)
                    }
                },
            )
        }

        override fun onCanGoBack(session: GeckoSession, canGoBack: Boolean) {
            if (disposed || this@GranitePlatformView.canGoBack == canGoBack) return
            this@GranitePlatformView.canGoBack = canGoBack
            channel.invokeMethod("onCanGoBack", canGoBack)
        }

        override fun onCanGoForward(session: GeckoSession, canGoForward: Boolean) {
            if (disposed || this@GranitePlatformView.canGoForward == canGoForward) return
            this@GranitePlatformView.canGoForward = canGoForward
            channel.invokeMethod("onCanGoForward", canGoForward)
        }

        override fun onLoadRequest(
            session: GeckoSession,
            request: GeckoSession.NavigationDelegate.LoadRequest,
        ): GeckoResult<AllowOrDeny> {
            val decision = GeckoResult<AllowOrDeny>()
            channel.invokeMethod(
                "onLoadRequest",
                mapOf(
                    "url" to request.uri,
                    "isRedirect" to request.isRedirect,
                    "hasUserGesture" to request.hasUserGesture,
                    "triggerUri" to request.triggerUri,
                ), object : MethodChannel.Result {
                    override fun success(value: Any?) { decision.complete(if (value == true) AllowOrDeny.ALLOW else AllowOrDeny.DENY) }
                    override fun error(code: String, message: String?, details: Any?) { decision.complete(AllowOrDeny.DENY) }
                    override fun notImplemented() { decision.complete(AllowOrDeny.DENY) }
                },
            )
            return decision
        }

        override fun onNewSession(
            session: GeckoSession,
            uri: String,
        ): GeckoResult<GeckoSession> {
            channel.invokeMethod("onNewSession", uri)
            val result = GeckoResult<GeckoSession>()
            result.complete(null)
            return result
        }

        override fun onLoadError(
            session: GeckoSession,
            uri: String?,
            error: org.mozilla.geckoview.WebRequestError,
        ): GeckoResult<String> {
            loadFailed = true
            if (!disposed) channel.invokeMethod("onLoadError", uri ?: currentUrl)
            // Gecko expects an error page URI here. Returning the failing
            // address asks the engine to fetch it a second time.
            return GeckoResult<String>().apply { complete(null) }
        }

        override fun onProgressChange(session: GeckoSession, progress: Int) {
            // Gecko emits progress very often; the Flutter side only draws a
            // 2 dp bar, so send at most one message per 5% (and always 100).
            val clamped = progress.coerceIn(0, 100)
            if (disposed || loadFailed || clamped == lastSentProgress) return
            if (clamped == 100 ||
                lastSentProgress < 0 ||
                kotlin.math.abs(clamped - lastSentProgress) >= 5
            ) {
                lastSentProgress = clamped
                channel.invokeMethod("onProgressChanged", clamped)
            }
        }

        override fun onLocationChange(session: GeckoSession, url: String?,
                                      perms: List<GeckoSession.PermissionDelegate.ContentPermission>, hasUserGesture: Boolean) {
            if (!disposed && !url.isNullOrBlank()) reader?.location(url)
        }

        override fun onPageStart(session: GeckoSession, url: String) {
            if (disposed) return
            pageReady = false
            reader?.invalidate()
            loadFailed = false
            findGeneration++
            currentUrl = url
            lastSentProgress = -1
            channel.invokeMethod("onLoadStart", url)
        }

        override fun onPageStop(session: GeckoSession, success: Boolean) {
            pageReady = success && !loadFailed
            if (!disposed && !loadFailed) {
                channel.invokeMethod(if (success) "onLoadStop" else "onLoadCancelled", currentUrl)
            }
        }

        override fun onContentPermissionRequest(
            session: GeckoSession,
            perm: GeckoSession.PermissionDelegate.ContentPermission,
        ): GeckoResult<Int> {
            val kind = when (perm.permission) {
                GeckoSession.PermissionDelegate.PERMISSION_GEOLOCATION -> "location"
                GeckoSession.PermissionDelegate.PERMISSION_DESKTOP_NOTIFICATION -> "notifications"
                GeckoSession.PermissionDelegate.PERMISSION_AUTOPLAY_INAUDIBLE -> return GeckoResult.fromValue(GeckoSession.PermissionDelegate.ContentPermission.VALUE_ALLOW)
                else -> return GeckoResult.fromValue(GeckoSession.PermissionDelegate.ContentPermission.VALUE_DENY)
            }
            val result = GeckoResult<Int>()
            requestPermission("onSitePermission", mapOf("uri" to perm.uri, "kinds" to listOf(kind))) { allowed ->
                result.complete(if (allowed) GeckoSession.PermissionDelegate.ContentPermission.VALUE_ALLOW else GeckoSession.PermissionDelegate.ContentPermission.VALUE_DENY)
            }
            return result
        }

        override fun onAndroidPermissionsRequest(session: GeckoSession, permissions: Array<out String>?, callback: GeckoSession.PermissionDelegate.Callback) {
            requestPermission("onAndroidPermissions", permissions?.toList() ?: emptyList<String>()) { allowed ->
                if (allowed) callback.grant() else callback.reject()
            }
        }

        override fun onMediaPermissionRequest(
            session: GeckoSession,
            uri: String,
            video: Array<out GeckoSession.PermissionDelegate.MediaSource>?,
            audio: Array<out GeckoSession.PermissionDelegate.MediaSource>?,
            callback: GeckoSession.PermissionDelegate.MediaCallback,
        ) {
            val kinds = mutableListOf<String>()
            if (!video.isNullOrEmpty()) kinds.add("camera")
            if (!audio.isNullOrEmpty()) kinds.add("microphone")
            requestPermission("onSitePermission", mapOf("uri" to uri, "kinds" to kinds)) { allowed ->
                if (allowed) callback.grant(video?.firstOrNull()?.id, audio?.firstOrNull()?.id) else callback.reject()
            }
        }
    }

    private fun WebResponse.header(name: String): String? =
        headers.entries.firstOrNull { it.key.equals(name, ignoreCase = true) }?.value

    private fun reserveDownload(id: String, guessedName: String): ReservedDownload? {
        val directory = appContext.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
            ?: File(appContext.filesDir, "Downloads")
        if (!directory.exists() && !directory.mkdirs()) return null
        val safeName = guessedName
            .replace(Regex("[\\\\/:*?\"<>|\\u0000-\\u001f]"), "_")
            .trim()
            .trim('.')
            .take(180)
            .ifBlank { "download" }
        val dot = safeName.lastIndexOf('.')
        val stem = if (dot > 0) safeName.substring(0, dot) else safeName
        val extension = if (dot > 0) safeName.substring(dot) else ""
        synchronized(downloadFileLock) {
            for (index in 0..9999) {
                val candidate = if (index == 0) safeName else "$stem ($index)$extension"
                val target = File(directory, candidate)
                if (target.exists()) continue
                val reservation = File(directory, ".$candidate.zenith-reserved")
                if (!reservation.createNewFile()) continue
                val temporary = File(directory, ".$id.part")
                if (temporary.createNewFile()) {
                    return ReservedDownload(target, temporary, reservation)
                }
                reservation.delete()
                return null
            }
        }
        return null
    }

    private fun closeRejectedDownload(body: java.io.InputStream, reserved: ReservedDownload) {
        try { body.close() } catch (_: Exception) {}
        reserved.temporary.delete()
        reserved.reservation.delete()
    }

    private fun transferDownload(id: String, task: DownloadTask) {
        var downloaded = 0L
        var lastReportAt = 0L
        try {
            task.body.use { input ->
                task.temporary.outputStream().buffered().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (!task.cancelled.get()) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                        downloaded += count
                        val now = System.currentTimeMillis()
                        if (now - lastReportAt >= 750) {
                            lastReportAt = now
                            reportDownload(
                                id,
                                "downloading",
                                downloaded,
                                task.bytesTotal,
                                task.target,
                            )
                        }
                    }
                }
            }
            if (task.cancelled.get()) {
                task.temporary.delete()
                task.reservation.delete()
                reportDownload(id, "cancelled", downloaded, task.bytesTotal, task.target)
            } else {
                val finalized = synchronized(downloadFileLock) {
                    val moved = !task.target.exists() && task.temporary.renameTo(task.target)
                    if (moved) task.reservation.delete()
                    moved
                }
                if (!finalized) {
                    throw IOException("Could not finalize the downloaded file.")
                }
                reportDownload(
                    id,
                    "completed",
                    downloaded,
                    max(task.bytesTotal, downloaded),
                    task.target,
                )
            }
        } catch (error: Exception) {
            task.temporary.delete()
            task.reservation.delete()
            val status = if (task.cancelled.get()) "cancelled" else "failed"
            reportDownload(
                id,
                status,
                downloaded,
                task.bytesTotal,
                task.target,
                if (status == "failed") error.localizedMessage ?: "Download failed." else null,
            )
        } finally {
            downloads.remove(id, task)
        }
    }

    private fun reportDownload(
        id: String,
        status: String,
        bytesDownloaded: Long,
        bytesTotal: Long,
        target: File,
        error: String? = null,
    ) {
        val message = mutableMapOf<String, Any?>(
            "id" to id,
            "status" to status,
            "bytesDownloaded" to bytesDownloaded,
            "bytesTotal" to bytesTotal,
            "savedPath" to target.absolutePath,
        )
        if (error != null) message["error"] = error
        mainHandler.post {
            if (!disposed) channel.invokeMethod("onDownloadUpdate", message)
        }
    }

    private companion object {
        val downloadFileLock = Any()
    }

    private fun requestPermission(method: String, arguments: Any, answer: (Boolean) -> Unit) {
        channel.invokeMethod(method, arguments, object : MethodChannel.Result {
            override fun success(value: Any?) { answer(value == true) }
            override fun error(code: String, message: String?, details: Any?) { answer(false) }
            override fun notImplemented() { answer(false) }
        })
    }
}

class GranitePlatformViewFactory(
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val params = args as? Map<*, *>
        val initialUrl = params?.get("initialUrl") as? String
        return GranitePlatformView(context, viewId, messenger, initialUrl, params?.get("privateMode") == true, params?.get("settings") as? Map<*, *>)
    }
}
