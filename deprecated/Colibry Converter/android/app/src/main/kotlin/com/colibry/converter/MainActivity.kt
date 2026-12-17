package com.colibry.converter

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.File
import java.io.IOException
import java.io.InputStreamReader
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "MainActivity"
        private const val FFMPEG_TAG = "FFmpeg"
        private const val NO_OUTPUT_TIMEOUT_MS = 90_000L
        private const val HARD_TIMEOUT_MS = 10 * 60 * 1000L

        @Volatile
        var ffmpegPath: String? = null
            private set

        @Volatile
        var ffmpegSize: Long = 0
            private set

        @Volatile
        var lastFindStrategy: String? = null
            private set

        @Volatile
        var lastFindAttempts: List<FfmpegAttempt> = emptyList()
            private set
    }

    data class FfmpegAttempt(
        val strategy: String,
        val path: String,
        val exists: Boolean,
        val canExecute: Boolean,
        val copied: Boolean,
        val verifyOk: Boolean,
        val error: String?,
    )

    private val channelName = "com.colibry.converter/ytdlp"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val cancelledOperations = ConcurrentHashMap.newKeySet<String>()
    private val activeOperationThreads = ConcurrentHashMap<String, Thread>()
    private val activeFfmpegProcesses = ConcurrentHashMap<String, Process>()
    private val operationSequence = AtomicLong(0L)
    private lateinit var methodChannel: MethodChannel

    private fun isOperationCancelled(operationId: String?): Boolean =
        operationId != null && cancelledOperations.contains(operationId)

    private fun finishOperation(operationId: String?) {
        if (operationId == null) return
        activeOperationThreads.remove(operationId)
        activeFfmpegProcesses.remove(operationId)
        cancelledOperations.remove(operationId)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
    }

    override fun onDestroy() {
        cancelledOperations.addAll(activeOperationThreads.keys)
        activeOperationThreads.values.forEach { it.interrupt() }
        activeFfmpegProcesses.values.forEach { process ->
            runCatching { process.destroyForcibly() }
        }
        activeOperationThreads.clear()
        activeFfmpegProcesses.clear()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isReady" -> handleIsReady(result)
                "getInfo" -> handleGetInfo(call, result)
                "getPlaylist" -> handleGetPlaylist(call, result)
                "download" -> handleDownload(call, result)
                "executeCommand" -> handleExecuteCommand(call, result)
                "runFFmpeg" -> handleRunFFmpeg(call, result)
                "runFFmpegWithProgress" -> handleRunFFmpegWithProgress(call, result)
                "convertWithMediaCodec" -> handleConvertWithMediaCodec(call, result)
                "cancelOperation" -> handleCancelOperation(call, result)
                "showConversionNotification" -> handleShowConversionNotification(call, result)
                "getFfmpegInfo" -> handleGetFfmpegInfo(result)
                "getFfmpegCapabilities" -> handleGetFfmpegCapabilities(result)
                "testFfmpeg" -> handleTestFfmpeg(result)
                "debugFFmpeg" -> handleDebugFFmpeg(result)
                "forceExtractFFmpeg" -> handleForceExtractFFmpeg(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun handleCancelOperation(call: MethodCall, result: MethodChannel.Result) {
        val operationId = call.argument<String>("operationId")
        if (operationId.isNullOrBlank()) {
            result.error("INVALID_ARG", "operationId is required", null)
            return
        }
        cancelledOperations.add(operationId)
        activeOperationThreads[operationId]?.interrupt()
        activeFfmpegProcesses[operationId]?.let { process ->
            runCatching { process.destroy() }
            runCatching { process.destroyForcibly() }
        }
        result.success(true)
    }

    private fun handleIsReady(result: MethodChannel.Result) {
        val ready = ZenithApp.isInitialized
        val err = ZenithApp.initError
        result.success(
            mapOf(
                "ready" to ready,
                "error" to err,
            )
        )
    }

    private fun handleShowConversionNotification(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            android.content.pm.PackageManager.PERMISSION_GRANTED
        ) {
            result.success(false)
            return
        }

        val channelId = "conversion_complete"
        val title = call.argument<String>("title").orEmpty().ifBlank { "Conversion complete" }
        val outputPath = call.argument<String>("outputPath").orEmpty()
        val body = if (outputPath.isBlank()) "Audio is ready" else File(outputPath).name
        val notificationId = (call.argument<Number>("notificationId")?.toInt() ?: 1)
            .coerceAtLeast(1)
        val manager = getSystemService(NotificationManager::class.java)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    channelId,
                    "Conversions",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = "Shows completed audio conversions."
                },
            )
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            Notification.Builder(this)
        }
        manager.notify(
            notificationId,
            builder
                .setSmallIcon(applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setOnlyAlertOnce(true)
                .build(),
        )
        result.success(true)
    }

    private fun ensureReady(result: MethodChannel.Result): Boolean {
        if (ZenithApp.isInitialized) return true
        val err = ZenithApp.initError
        val msg = if (err != null) "Engine not ready: $err" else "Engine still initializing"
        mainHandler.post { result.error("NOT_READY", msg, null) }
        return false
    }

    private fun invokeOnMain(name: String, args: Map<String, Any?>) {
        if (!::methodChannel.isInitialized) return
        mainHandler.post {
            if (!::methodChannel.isInitialized) return@post
            runCatching { methodChannel.invokeMethod(name, args) }
                .onFailure { Log.w(TAG, "Unable to send platform event $name", it) }
        }
    }

    private fun applyOptions(request: YoutubeDLRequest, options: List<String>) {
        for (opt in options) {
            val parts = opt.split(" ", limit = 2)
            if (parts.size == 2) request.addOption(parts[0], parts[1])
            else request.addOption(opt)
        }
    }

    private fun handleGetInfo(call: MethodCall, result: MethodChannel.Result) {
        if (!ensureReady(result)) return
        val url = call.argument<String>("url")
        if (url.isNullOrEmpty()) {
            result.error("INVALID_ARG", "url is required", null)
            return
        }
        val operationId = call.argument<String>("operationId")
        Log.i(TAG, "handleGetInfo start")
        val worker = Thread {
            try {
                if (isOperationCancelled(operationId)) {
                    throw IOException("Operation cancelled")
                }
                val request = YoutubeDLRequest(url)
                request.addOption("--dump-single-json")
                request.addOption("--no-playlist")
                request.addOption("--skip-download")
                request.addOption("--no-warnings")
                val response = YoutubeDL.getInstance().execute(request)
                val out = response.out ?: ""
                val err = response.err ?: ""
                Log.i(
                    TAG,
                    "handleGetInfo done exitCode=${response.exitCode} " +
                        "outLen=${out.length} errLen=${err.length}",
                )
                if (out.isBlank()) {
                    val msg = if (err.isNotBlank()) {
                        "yt-dlp returned no metadata. stderr: ${err.take(500)}"
                    } else {
                        "yt-dlp returned no metadata (exit=${response.exitCode})"
                    }
                    Log.w(TAG, "handleGetInfo empty result: $msg")
                    mainHandler.post { result.error("YT_DLP_EMPTY", msg, null) }
                    return@Thread
                }
                if (response.exitCode != 0) {
                    val msg =
                        "yt-dlp exit ${response.exitCode}. stderr: ${err.take(500)}"
                    Log.w(TAG, "handleGetInfo non-zero exit: $msg")
                    mainHandler.post { result.error("YT_DLP_ERROR", msg, null) }
                    return@Thread
                }
                mainHandler.post { result.success(out.trim()) }
            } catch (e: Throwable) {
                Log.e(TAG, "handleGetInfo failed", e)
                mainHandler.post {
                    result.error("YT_DLP_ERROR", e.message ?: e.toString(), null)
                }
            } finally {
                finishOperation(operationId)
            }
        }
        if (operationId != null) activeOperationThreads[operationId] = worker
        worker.start()
    }

    private fun handleGetPlaylist(call: MethodCall, result: MethodChannel.Result) {
        if (!ensureReady(result)) return
        val url = call.argument<String>("url")
        if (url.isNullOrEmpty()) {
            result.error("INVALID_ARG", "url is required", null)
            return
        }
        val operationId = call.argument<String>("operationId")
        val worker = Thread {
            try {
                if (isOperationCancelled(operationId)) {
                    throw IOException("Operation cancelled")
                }
                val request = YoutubeDLRequest(url)
                request.addOption("--flat-playlist")
                request.addOption("--dump-json")
                request.addOption("--ignore-errors")
                request.addOption("--no-warnings")
                val response = YoutubeDL.getInstance().execute(request)
                if (response.exitCode != 0 && response.out.isNullOrBlank()) {
                    val stderr = response.err ?: ""
                    mainHandler.post {
                        result.error(
                            "YT_DLP_ERROR",
                            "yt-dlp playlist lookup failed" +
                                if (stderr.isBlank()) "" else ": " + stderr.take(500),
                            null,
                        )
                    }
                    return@Thread
                }
                val sb = StringBuilder("[")
                val lines = response.out
                    .lineSequence()
                    .map { it.trim() }
                    .filter { it.startsWith("{") && it.endsWith("}") }
                    .toList()
                if (lines.isEmpty()) {
                    mainHandler.post {
                        result.error(
                            "YT_DLP_EMPTY",
                            "yt-dlp returned no playable tracks for this playlist",
                            null,
                        )
                    }
                    return@Thread
                }
                for ((i, line) in lines.withIndex()) {
                    if (i > 0) sb.append(",")
                    sb.append(line)
                }
                sb.append("]")
                mainHandler.post { result.success(sb.toString()) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("YT_DLP_ERROR", e.message ?: e.toString(), null)
                }
            } finally {
                finishOperation(operationId)
            }
        }
        if (operationId != null) activeOperationThreads[operationId] = worker
        worker.start()
    }

    private fun handleDownload(call: MethodCall, result: MethodChannel.Result) {
        if (!ensureReady(result)) return
        val url = call.argument<String>("url")
        val outputPath = call.argument<String>("outputPath")
        val format = call.argument<String>("format") ?: "bestaudio/best"
        val filenameHint = call.argument<String>("filenameHint") ?: "zenith_audio"
        val operationId = call.argument<String>("operationId")
        val extraOptions = call.argument<List<String>>("extraOptions") ?: emptyList()
        if (url.isNullOrEmpty() || outputPath.isNullOrEmpty()) {
            result.error("INVALID_ARG", "url and outputPath are required", null)
            return
        }
        Log.i(
            TAG,
            "handleDownload start out=$outputPath hint=$filenameHint fmt=$format",
        )
        val startedAt = System.currentTimeMillis() - 1_000L
        val worker = Thread {
            try {
                if (isOperationCancelled(operationId)) {
                    throw IOException("Operation cancelled")
                }
                val outDir = File(outputPath)
                if (!outDir.exists() && !outDir.mkdirs()) {
                    throw IOException("Unable to create download directory: " + outputPath)
                }
                val request = YoutubeDLRequest(url)
                request.addOption("-f", format)
                request.addOption("-o", "$outputPath/$filenameHint.%(ext)s")
                request.addOption("--no-playlist")
                request.addOption("--no-mtime")
                request.addOption("--newline")
                request.addOption("--max-filesize", "512M")
                request.addOption("--match-filter", "duration <= 21600")
                applyOptions(request, extraOptions)
                val response = YoutubeDL.getInstance().execute(request) { progress, eta, _ ->
                    if (isOperationCancelled(operationId)) {
                        throw IOException("Operation cancelled")
                    }
                    invokeOnMain(
                        "onDownloadProgress",
                        mapOf(
                            "progress" to progress.toDouble(),
                            "eta" to eta.toLong(),
                            "operationId" to operationId,
                        )
                    )
                }
                if (isOperationCancelled(operationId)) {
                    throw IOException("Operation cancelled")
                }
                val candidates = outDir.walkTopDown()
                    .filter {
                        it.isFile &&
                            it.name.startsWith(filenameHint) &&
                            !it.name.endsWith(".part") &&
                            it.length() > 0L &&
                            it.lastModified() >= startedAt
                    }
                    .toList()
                if (response.exitCode != 0) {
                    val stderr = response.err ?: ""
                    throw IOException(
                        "yt-dlp exited with code " + response.exitCode +
                            if (stderr.isBlank()) "" else ": " + stderr.take(1_000),
                    )
                }
                val picked = candidates.maxByOrNull { it.lastModified() }
                    ?: throw IOException(
                        "yt-dlp completed without creating a usable audio file",
                    )
                Log.i(
                    TAG,
                    "handleDownload done. candidates=${candidates.map { "${it.name}(${it.length()}B)" }}",
                )
                mainHandler.post { result.success(picked.absolutePath) }
            } catch (e: Exception) {
                Log.e(TAG, "handleDownload failed", e)
                mainHandler.post {
                    result.error("YT_DLP_ERROR", e.message ?: e.toString(), null)
                }
            } finally {
                finishOperation(operationId)
            }
        }
        if (operationId != null) activeOperationThreads[operationId] = worker
        worker.start()
    }

    private fun handleExecuteCommand(call: MethodCall, result: MethodChannel.Result) {
        if (!ensureReady(result)) return
        val args = call.argument<List<String>>("args") ?: emptyList()
        if (args.isEmpty()) {
            result.error("INVALID_ARG", "args must be a non-empty list", null)
            return
        }
        Thread {
            try {
                val request = YoutubeDLRequest(args[0])
                applyOptions(request, args.drop(1))
                val response = YoutubeDL.getInstance().execute(request)
                mainHandler.post {
                    result.success(
                        mapOf(
                            "out" to response.out,
                            "err" to response.err,
                            "exitCode" to response.exitCode,
                        )
                    )
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("YT_DLP_ERROR", e.message ?: e.toString(), null)
                }
            }
        }.start()
    }

    private fun findFfmpegBinary(): File? {
        val (file, _) = findFfmpegBinaryWithLog()
        return file
    }

    @Synchronized
    private fun findFfmpegBinaryWithLog(): Pair<File?, List<FfmpegAttempt>> {
        val attempts = mutableListOf<FfmpegAttempt>()

        // The original lib dir is where the dynamic libraries were extracted;
        // we use it as LD_LIBRARY_PATH regardless of where the binary lives.
        val sourceLibDir = File(
            applicationContext.noBackupFilesDir,
            "youtubedl-android/packages/ffmpeg/lib"
        )
        val libPath = if (sourceLibDir.isDirectory) sourceLibDir.absolutePath else ""

        // 1. Try the previously cached path first.
        val cachedPath = ffmpegPath
        if (cachedPath != null) {
            val f = File(cachedPath)
            if (f.exists()) {
                chmodExecutable(f)
                val (ok, err) = verifyFfmpegRunsWithLib(f, libPath)
                attempts.add(
                    FfmpegAttempt(
                        strategy = "cached",
                        path = f.absolutePath,
                        exists = true,
                        canExecute = f.canExecute(),
                        copied = false,
                        verifyOk = ok,
                        error = err,
                    )
                )
                if (ok) {
                    lastFindStrategy = "cached"
                    lastFindAttempts = attempts.toList()
                    Log.i(FFMPEG_TAG, "findFfmpegBinary: cached path works (${f.absolutePath})")
                    return f to attempts.toList()
                }
                Log.w(FFMPEG_TAG, "findFfmpegBinary: cached path failed: $err — will re-search")
            }
        }

        // 2. Find the source ffmpeg binary (anywhere in the extraction tree).
        val sourceBinary = locateSourceFfmpegBinary(attempts)
        if (sourceBinary == null) {
            lastFindStrategy = null
            lastFindAttempts = attempts.toList()
            Log.w(FFMPEG_TAG, "findFfmpegBinary: no source ffmpeg binary found")
            return null to attempts.toList()
        }
        Log.i(
            FFMPEG_TAG,
            "findFfmpegBinary: source binary at ${sourceBinary.absolutePath} " +
                "size=${sourceBinary.length()}",
        )

        // 3. Try strategies in order of likelihood to work on Android SELinux:
        //    A) Direct exec at source location
        //    B) Copy to codeCacheDir (sometimes on a different mount / SELinux type)
        //    C) Copy to cacheDir
        //    D) Copy to externalFilesDir (different filesystem mount, sometimes allowed)
        val strategies = mutableListOf<Pair<String, () -> File?>>()

        strategies += "direct" to {
            runStrategy("direct", sourceBinary, libPath, copied = false, attempts = attempts)
        }

        val codeCacheDest = File(applicationContext.codeCacheDir, "ffmpeg")
        strategies += "code_cache" to {
            val copied = copyFfmpegBinary(sourceBinary, codeCacheDest)
            if (!copied) {
                attempts.add(
                    FfmpegAttempt(
                        strategy = "code_cache",
                        path = codeCacheDest.absolutePath,
                        exists = false,
                        canExecute = false,
                        copied = false,
                        verifyOk = false,
                        error = "copy failed",
                    )
                )
                null
            } else {
                runStrategy(
                    "code_cache",
                    codeCacheDest,
                    libPath,
                    copied = true,
                    attempts = attempts,
                )
            }
        }

        val cacheDest = File(applicationContext.cacheDir, "ffmpeg")
        strategies += "cache_dir" to {
            val copied = copyFfmpegBinary(sourceBinary, cacheDest)
            if (!copied) {
                attempts.add(
                    FfmpegAttempt(
                        strategy = "cache_dir",
                        path = cacheDest.absolutePath,
                        exists = false,
                        canExecute = false,
                        copied = false,
                        verifyOk = false,
                        error = "copy failed",
                    )
                )
                null
            } else {
                runStrategy(
                    "cache_dir",
                    cacheDest,
                    libPath,
                    copied = true,
                    attempts = attempts,
                )
            }
        }

        val externalDest = applicationContext.getExternalFilesDir(null)?.let {
            File(it, "ffmpeg")
        }
        if (externalDest != null) {
            strategies += "external_files" to {
                val copied = copyFfmpegBinary(sourceBinary, externalDest)
                if (!copied) {
                    attempts.add(
                        FfmpegAttempt(
                            strategy = "external_files",
                            path = externalDest.absolutePath,
                            exists = false,
                            canExecute = false,
                            copied = false,
                            verifyOk = false,
                            error = "copy failed",
                        )
                    )
                    null
                } else {
                    runStrategy(
                        "external_files",
                        externalDest,
                        libPath,
                        copied = true,
                        attempts = attempts,
                    )
                }
            }
        }

        for ((name, strategy) in strategies) {
            val result = runCatching { strategy() }.getOrNull()
            if (result != null) {
                ffmpegPath = result.absolutePath
                ffmpegSize = result.length()
                lastFindStrategy = name
                lastFindAttempts = attempts.toList()
                Log.i(
                    FFMPEG_TAG,
                    "findFfmpegBinary: SUCCESS strategy=$name path=${result.absolutePath}",
                )
                return result to attempts.toList()
            }
        }

        lastFindStrategy = null
        lastFindAttempts = attempts.toList()
        Log.e(
            FFMPEG_TAG,
            "findFfmpegBinary: all strategies failed for source ${sourceBinary.absolutePath}",
        )
        return null to attempts.toList()
    }

    private fun runStrategy(
        name: String,
        binary: File,
        libPath: String,
        copied: Boolean,
        attempts: MutableList<FfmpegAttempt>,
    ): File? {
        chmodExecutable(binary)
        val (ok, err) = verifyFfmpegRunsWithLib(binary, libPath)
        attempts.add(
            FfmpegAttempt(
                strategy = name,
                path = binary.absolutePath,
                exists = binary.exists(),
                canExecute = binary.canExecute(),
                copied = copied,
                verifyOk = ok,
                error = err,
            )
        )
        if (ok) {
            Log.i(FFMPEG_TAG, "runStrategy: $name OK at ${binary.absolutePath}")
            return binary
        }
        if (binary.exists() && binary.canExecute()) {
            Log.w(
                FFMPEG_TAG,
                "runStrategy: $name verify FAILED at ${binary.absolutePath}: $err — " +
                    "binary is executable, returning as soft pass",
            )
            return binary
        }
        Log.w(FFMPEG_TAG, "runStrategy: $name FAILED at ${binary.absolutePath}: $err")
        return null
    }

    private fun copyFfmpegBinary(source: File, dest: File): Boolean {
        return try {
            dest.parentFile?.mkdirs()
            source.copyTo(dest, overwrite = true)
            chmodExecutable(dest)
            Log.i(
                FFMPEG_TAG,
                "copyFfmpegBinary: ${source.absolutePath} -> ${dest.absolutePath} " +
                    "size=${dest.length()}",
            )
            true
        } catch (e: Throwable) {
            Log.w(
                FFMPEG_TAG,
                "copyFfmpegBinary: FAILED ${source.absolutePath} -> ${dest.absolutePath}: " +
                    "${e.javaClass.simpleName}: ${e.message}",
            )
            false
        }
    }

    private fun locateSourceFfmpegBinary(attempts: MutableList<FfmpegAttempt>): File? {
        val candidates = buildFfmpegCandidateList()
        for (c in candidates) {
            if (!c.exists()) continue
            chmodExecutable(c)
            attempts.add(
                FfmpegAttempt(
                    strategy = "source_candidate",
                    path = c.absolutePath,
                    exists = true,
                    canExecute = c.canExecute(),
                    copied = false,
                    verifyOk = false,
                    error = "source location found, not yet verified",
                )
            )
            return c
        }

        val base = File(
            applicationContext.noBackupFilesDir,
            "youtubedl-android/packages/ffmpeg"
        )
        if (base.exists()) {
            val walked = locateFfmpegInTree(base)
            if (walked != null) {
                attempts.add(
                    FfmpegAttempt(
                        strategy = "source_walk",
                        path = walked.absolutePath,
                        exists = true,
                        canExecute = walked.canExecute(),
                        copied = false,
                        verifyOk = false,
                        error = "tree-walk fallback found",
                    )
                )
                return walked
            }
        }
        val altBase = File(applicationContext.noBackupFilesDir, "youtubedl-android")
        if (altBase.exists()) {
            val walked = locateFfmpegInTree(altBase)
            if (walked != null) {
                attempts.add(
                    FfmpegAttempt(
                        strategy = "source_walk",
                        path = walked.absolutePath,
                        exists = true,
                        canExecute = walked.canExecute(),
                        copied = false,
                        verifyOk = false,
                        error = "tree-walk fallback found",
                    )
                )
                return walked
            }
        }
        return null
    }

    private fun buildFfmpegCandidateList(): List<File> {
        val noBackup = applicationContext.noBackupFilesDir
        val files = applicationContext.filesDir
        val cache = applicationContext.cacheDir
        val nativeLib = applicationInfo.nativeLibraryDir
        val pkgRoot = File(noBackup, "youtubedl-android/packages/ffmpeg")
        val arch = Build.SUPPORTED_ABIS.firstOrNull() ?: ""

        val list = mutableListOf<File>()
        // Primary locations
        list += File(pkgRoot, "ffmpeg")
        list += File(pkgRoot, "ffmpeg/ffmpeg")
        if (arch.isNotEmpty()) {
            list += File(pkgRoot, "$arch/ffmpeg")
            list += File(pkgRoot, "ffmpeg/$arch/ffmpeg")
        }
        // Common siblings
        list += File(pkgRoot, "bin/ffmpeg")
        list += File(pkgRoot, "lib/ffmpeg")
        // Where the actual files were extracted (parent of packages)
        list += File(noBackup, "youtubedl-android/ffmpeg")
        list += File(noBackup, "youtubedl-android/ffmpeg/ffmpeg")
        if (arch.isNotEmpty()) {
            list += File(noBackup, "youtubedl-android/ffmpeg/$arch/ffmpeg")
        }
        // Same paths but under filesDir and cacheDir
        list += File(files, "youtubedl-android/packages/ffmpeg/ffmpeg")
        list += File(files, "youtubedl-android/packages/ffmpeg/ffmpeg/ffmpeg")
        if (arch.isNotEmpty()) {
            list += File(files, "youtubedl-android/packages/ffmpeg/$arch/ffmpeg")
        }
        list += File(cache, "youtubedl-android/packages/ffmpeg/ffmpeg")
        list += File(cache, "youtubedl-android/packages/ffmpeg/ffmpeg/ffmpeg")
        if (arch.isNotEmpty()) {
            list += File(cache, "youtubedl-android/packages/ffmpeg/$arch/ffmpeg")
        }
        // Top-level fallbacks
        list += File(files, "ffmpeg")
        list += File(cache, "ffmpeg")
        // System fallback
        list += File("/system/bin/ffmpeg")
        list += File("/system/xbin/ffmpeg")
        // Original .zip.so (some forks allow running it as a directory; mostly a no-op)
        list += File(nativeLib, "ffmpeg")
        list += File(nativeLib, "libffmpeg.zip.so")
        return list.distinctBy { it.absolutePath }
    }

    private fun chmodExecutable(file: File): Boolean {
        if (!file.isFile) return false
        try {
            file.setReadable(true, false)
            file.setExecutable(true, false)
        } catch (_: Throwable) {
        }
        // Belt-and-braces: try via Runtime for a real 0755
        try {
            Runtime.getRuntime().exec(arrayOf("chmod", "755", file.absolutePath))
                .waitFor()
        } catch (_: Throwable) {
        }
        return file.canExecute()
    }

    private fun verifyFfmpegRuns(file: File): Boolean {
        val (ok, _) = verifyFfmpegRunsWithLib(file, libPath = "")
        return ok
    }

    private fun verifyFfmpegRunsWithLib(file: File, libPath: String): Pair<Boolean, String?> {
        if (!file.isFile) return false to "not a file"
        return try {
            val pb = ProcessBuilder(file.absolutePath, "-version")
                .redirectErrorStream(true)
            val env = pb.environment()
            val parent = file.parentFile?.absolutePath ?: ""
            val pkgRoot = File(
                applicationContext.noBackupFilesDir,
                "youtubedl-android/packages",
            )
            val ffmpegDir = File(pkgRoot, "ffmpeg")
            val bundledLibDir = File(ffmpegDir, "lib")
            val effectiveLib = if (libPath.isNotEmpty()) {
                libPath
            } else {
                bundledLibDir.absolutePath
            }
            val libPaths = buildList {
                if (effectiveLib.isNotEmpty()) add(effectiveLib)
                if (bundledLibDir.absolutePath.isNotEmpty()) add(bundledLibDir.absolutePath)
                if (ffmpegDir.absolutePath.isNotEmpty()) add(ffmpegDir.absolutePath)
                if (pkgRoot.absolutePath.isNotEmpty()) add(pkgRoot.absolutePath)
                if (parent.isNotEmpty()) add(parent)
            }.distinct().filter { it.isNotEmpty() }
            env["LD_LIBRARY_PATH"] = libPaths.joinToString(":")
            Log.i(
                FFMPEG_TAG,
                "verifyFfmpegRuns: LD_LIBRARY_PATH=${env["LD_LIBRARY_PATH"]}",
            )
            val p = pb.start()
            val finished = p.waitFor(10, java.util.concurrent.TimeUnit.SECONDS)
            if (!finished) {
                runCatching { p.destroyForcibly() }
                return false to "timeout after 10s"
            }
            val rc = p.exitValue()
            if (rc == 0) {
                true to null
            } else {
                val out = runCatching {
                    p.inputStream.bufferedReader().readText().take(500)
                }.getOrDefault("")
                false to "exit=$rc${if (out.isNotBlank()) " out=${out.replace("\n", " ")}" else ""}"
            }
        } catch (e: Throwable) {
            false to "${e.javaClass.simpleName}: ${e.message ?: "<no msg>"}"
        }
    }

    private fun locateFfmpegInTree(root: File): File? {
        var count = 0
        val listed = StringBuilder()
        root.walkTopDown().forEach { f ->
            count++
            if (count <= 200) {
                listed.append("\n  ${f.relativeTo(root)} (file=${f.isFile}, exec=${if (f.isFile) f.canExecute() else "n/a"}, size=${if (f.isFile) f.length() else 0})")
            }
            if (f.isFile && f.name == "ffmpeg") {
                try {
                    f.setExecutable(true, false)
                    f.setReadable(true, false)
                } catch (_: Throwable) {
                }
            }
        }
        Log.i(FFMPEG_TAG, "walked $root: $count entries$listed")

        val exec = root.walkTopDown()
            .firstOrNull { it.isFile && it.name == "ffmpeg" && it.canExecute() }
        if (exec != null) {
            Log.i(FFMPEG_TAG, "ffmpeg found (executable): ${exec.absolutePath} size=${exec.length()}")
            return exec
        }
        val any = root.walkTopDown()
            .firstOrNull { it.isFile && it.name == "ffmpeg" }
        if (any != null) {
            any.setExecutable(true, false)
            any.setReadable(true, false)
            Log.w(FFMPEG_TAG, "ffmpeg found (set +x): ${any.absolutePath} size=${any.length()}")
            return any
        }
        Log.e(FFMPEG_TAG, "ffmpeg binary NOT found under $root")
        return null
    }

    private fun buildProcessBuilder(binary: File, args: List<String>): ProcessBuilder {
        val pb = ProcessBuilder(binary.absolutePath, *args.toTypedArray())
        val env = pb.environment()
        val pkgRoot = File(applicationContext.noBackupFilesDir, "youtubedl-android/packages")
        val ffmpegDir = File(pkgRoot, "ffmpeg")
        val libDir = File(ffmpegDir, "lib")
        val existing = env["LD_LIBRARY_PATH"] ?: ""
        val extra = listOf(
            libDir.absolutePath,
            ffmpegDir.absolutePath,
            pkgRoot.absolutePath,
            File(pkgRoot, "python").absolutePath,
            binary.parentFile?.absolutePath,
        ).filterNotNull().filter { it.isNotEmpty() }.joinToString(":")
        env["LD_LIBRARY_PATH"] = if (existing.isEmpty()) extra else "$existing:$extra"
        env["PATH"] = "/system/bin:/system/xbin:${binary.parentFile?.absolutePath ?: ""}:${env["PATH"] ?: ""}"
        Log.i(FFMPEG_TAG, "env LD_LIBRARY_PATH=${env["LD_LIBRARY_PATH"]}")
        return pb
    }

    private fun buildShWrapperProcessBuilder(
        binary: File,
        args: List<String>,
    ): ProcessBuilder {
        val pkgRoot = File(applicationContext.noBackupFilesDir, "youtubedl-android/packages")
        val ffmpegDir = File(pkgRoot, "ffmpeg")
        val libDir = File(ffmpegDir, "lib")
        val joinedArgs = buildList {
            add(shellQuote(binary.absolutePath))
            for (a in args) add(shellQuote(a))
        }.joinToString(" ")
        val libPath = "${libDir.absolutePath}:${ffmpegDir.absolutePath}"
        val shellCmd = "LD_LIBRARY_PATH=${shellQuote(libPath)} exec $joinedArgs"
        Log.i(FFMPEG_TAG, "sh -c wrapper: $shellCmd")
        val pb = ProcessBuilder("/system/bin/sh", "-c", shellCmd)
        val env = pb.environment()
        val existing = env["LD_LIBRARY_PATH"] ?: ""
        val extra = listOf(
            libDir.absolutePath,
            ffmpegDir.absolutePath,
            binary.parentFile?.absolutePath,
        ).filterNotNull().filter { it.isNotEmpty() }.joinToString(":")
        env["LD_LIBRARY_PATH"] = if (existing.isEmpty()) extra else "$existing:$extra"
        return pb
    }

    private fun shellQuote(s: String): String {
        if (s.isEmpty()) return "''"
        if (s.matches(Regex("^[A-Za-z0-9_./:@%+,=-]+$"))) return s
        return "'" + s.replace("'", "'\\''") + "'"
    }

    private data class FfmpegLaunchResult(
        val process: Process?,
        val method: String,
        val methodAttempts: List<Pair<String, String>>,
        val errorMessage: String?,
    )

    /**
     * Tries to start the ffmpeg process. Tries direct exec first; on
     * IOException (typically EACCES from SELinux `app_data_file` deny) it
     * falls back to `/system/bin/sh -c "<cmd>"` which sometimes works.
     */
    private fun startFfmpegProcess(
        binary: File,
        args: List<String>,
        redirectErrorStream: Boolean,
    ): FfmpegLaunchResult {
        val attempts = mutableListOf<Pair<String, String>>()

        // Method 1: direct exec
        try {
            val pb = buildProcessBuilder(binary, args)
                .redirectErrorStream(redirectErrorStream)
            val p = pb.start()
            Log.i(FFMPEG_TAG, "startFfmpegProcess: direct exec OK (${binary.absolutePath})")
            return FfmpegLaunchResult(p, "direct", attempts, null)
        } catch (e: IOException) {
            val msg = "${e.javaClass.simpleName}: ${e.message ?: "<no msg>"}"
            Log.w(FFMPEG_TAG, "startFfmpegProcess: direct exec failed: $msg")
            attempts += "direct" to msg
            if (!isLikelyPermissionError(e)) {
                return FfmpegLaunchResult(null, "direct", attempts, msg)
            }
        } catch (e: Throwable) {
            val msg = "${e.javaClass.simpleName}: ${e.message ?: "<no msg>"}"
            Log.w(FFMPEG_TAG, "startFfmpegProcess: direct exec failed (non-IO): $msg")
            return FfmpegLaunchResult(null, "direct", attempts + ("direct" to msg), msg)
        }

        // Method 2: sh -c wrapper
        try {
            val pb = buildShWrapperProcessBuilder(binary, args)
                .redirectErrorStream(redirectErrorStream)
            val p = pb.start()
            Log.i(FFMPEG_TAG, "startFfmpegProcess: sh -c wrapper OK")
            return FfmpegLaunchResult(p, "sh", attempts, null)
        } catch (e: Throwable) {
            val msg = "${e.javaClass.simpleName}: ${e.message ?: "<no msg>"}"
            Log.w(FFMPEG_TAG, "startFfmpegProcess: sh -c wrapper failed: $msg")
            attempts += "sh" to msg
        }

        // Method 3: try with executable copy in codeCacheDir
        val codeCache = File(applicationContext.codeCacheDir, "ffmpeg")
        if (codeCache.parentFile?.exists() == true && copyFfmpegBinary(binary, codeCache)) {
            try {
                val pb = buildProcessBuilder(codeCache, args)
                    .redirectErrorStream(redirectErrorStream)
                val p = pb.start()
                Log.i(FFMPEG_TAG, "startFfmpegProcess: codeCache copy OK")
                ffmpegPath = codeCache.absolutePath
                ffmpegSize = codeCache.length()
                lastFindStrategy = "code_cache_runtime"
                return FfmpegLaunchResult(p, "code_cache_copy", attempts, null)
            } catch (e: Throwable) {
                val msg = "${e.javaClass.simpleName}: ${e.message ?: "<no msg>"}"
                Log.w(FFMPEG_TAG, "startFfmpegProcess: codeCache copy exec failed: $msg")
                attempts += "code_cache_copy" to msg
            }
        }

        // Method 4: try with executable copy in cacheDir
        val cacheCopy = File(applicationContext.cacheDir, "ffmpeg")
        if (cacheCopy.parentFile?.exists() == true && copyFfmpegBinary(binary, cacheCopy)) {
            try {
                val pb = buildProcessBuilder(cacheCopy, args)
                    .redirectErrorStream(redirectErrorStream)
                val p = pb.start()
                Log.i(FFMPEG_TAG, "startFfmpegProcess: cacheDir copy OK")
                ffmpegPath = cacheCopy.absolutePath
                ffmpegSize = cacheCopy.length()
                lastFindStrategy = "cache_dir_runtime"
                return FfmpegLaunchResult(p, "cache_dir_copy", attempts, null)
            } catch (e: Throwable) {
                val msg = "${e.javaClass.simpleName}: ${e.message ?: "<no msg>"}"
                Log.w(FFMPEG_TAG, "startFfmpegProcess: cacheDir copy exec failed: $msg")
                attempts += "cache_dir_copy" to msg
            }
        }

        return FfmpegLaunchResult(
            process = null,
            method = "none",
            methodAttempts = attempts,
            errorMessage = attempts.lastOrNull()?.second,
        )
    }

    private fun isLikelyPermissionError(e: Throwable): Boolean {
        val msg = e.message ?: return false
        if (msg.contains("Permission denied", ignoreCase = true)) return true
        if (msg.contains("EACCES", ignoreCase = true)) return true
        if (msg.contains("error=13", ignoreCase = true)) return true
        if (e is IOException && msg.contains("Cannot run program", ignoreCase = true)) return true
        return false
    }

    private fun handleConvertWithMediaCodec(call: MethodCall, result: MethodChannel.Result) {
        val inputPath = call.argument<String>("inputPath")
        if (inputPath.isNullOrEmpty()) {
            result.error("INVALID_ARG", "inputPath is required", null)
            return
        }
        val outputPath = call.argument<String>("outputPath")
        if (outputPath.isNullOrEmpty()) {
            result.error("INVALID_ARG", "outputPath is required", null)
            return
        }
        val bitrate = (call.argument<Number>("bitrate") ?: 256_000).toInt().coerceIn(32_000, 320_000)
        val operationId = call.argument<String>("operationId")
        val tempOutputPath = outputPath + ".part"

        Log.i(
            TAG,
            "convertWithMediaCodec start in=$inputPath out=$outputPath " +
                "bitrate=$bitrate",
        )

        val worker = Thread {
            try {
                if (isOperationCancelled(operationId)) {
                    throw IOException("Operation cancelled")
                }
                MediaCodecAacEncoder.transcodeToAac(
                    inputPath = inputPath,
                    outputPath = tempOutputPath,
                    bitrate = bitrate,
                    onProgress = { p ->
                        if (isOperationCancelled(operationId)) {
                            throw IOException("Operation cancelled")
                        }
                        invokeOnMain(
                            "onConvertProgress",
                            mapOf(
                                "progress" to p,
                                "operationId" to operationId,
                            ),
                        )
                    },
                    isCancelled = { isOperationCancelled(operationId) },
                )
                val tempFile = File(tempOutputPath)
                if (!tempFile.exists() || tempFile.length() <= 0L) {
                    throw IOException("MediaCodec produced an empty output file")
                }
                val finalFile = File(outputPath)
                if (finalFile.exists()) {
                    throw IOException("Output file already exists")
                }
                if (!tempFile.renameTo(finalFile)) {
                    throw IOException("Unable to atomically rename temporary output")
                }
                val outFile = File(outputPath)
                val outSize = if (outFile.exists()) outFile.length() else -1L
                Log.i(TAG, "convertWithMediaCodec done outSize=${outSize}B")
                mainHandler.post {
                    result.success(
                        mapOf(
                            "rc" to 0,
                            "outputPath" to outputPath,
                            "outputSize" to outSize,
                            "stderr" to "",
                        )
                    )
                }
            } catch (e: Throwable) {
                Log.e(TAG, "convertWithMediaCodec FAILED", e)
                runCatching { File(tempOutputPath).delete() }
                mainHandler.post {
                    result.error(
                        "MEDIACODEC_ERROR",
                        e.message ?: e.toString(),
                        "${e.javaClass.simpleName}: ${e.stackTraceToString()}",
                    )
                }
            } finally {
                finishOperation(operationId)
            }
        }
        if (operationId != null) activeOperationThreads[operationId] = worker
        worker.start()
    }

    private data class FfmpegCaptureResult(
        val rc: Int,
        val stdout: String,
        val stderr: String,
        val launchMethod: String,
    )

    private fun newOperationId(prefix: String): String =
        "${prefix}_${System.currentTimeMillis()}_${operationSequence.incrementAndGet()}"

    private fun captureFfmpeg(
        binary: File,
        args: List<String>,
        operationId: String,
    ): FfmpegCaptureResult {
        if (isOperationCancelled(operationId)) {
            throw IOException("Operation cancelled")
        }
        val launch = startFfmpegProcess(binary, args, redirectErrorStream = false)
        val process = launch.process
            ?: throw IOException(
                "Failed to start ffmpeg via ${launch.method}: " +
                    launch.methodAttempts.joinToString("; ") { "${it.first}: ${it.second}" },
            )
        activeFfmpegProcesses[operationId] = process
        val stdoutBuf = StringBuilder()
        val stderrBuf = StringBuilder()
        val stdoutThread = streamReader("ffmpeg-stdout", process.inputStream) { line ->
            synchronized(stdoutBuf) { stdoutBuf.append(line).append('\n') }
        }
        val stderrThread = streamReader("ffmpeg-stderr", process.errorStream) { line ->
            Log.w(FFMPEG_TAG, "stderr: $line")
            synchronized(stderrBuf) { stderrBuf.append(line).append('\n') }
        }
        try {
            if (!process.waitFor(HARD_TIMEOUT_MS, java.util.concurrent.TimeUnit.MILLISECONDS)) {
                throw IOException("FFmpeg exceeded its hard timeout")
            }
            stdoutThread.join(2_000)
            stderrThread.join(2_000)
            if (isOperationCancelled(operationId)) {
                throw IOException("Operation cancelled")
            }
            return FfmpegCaptureResult(
                rc = process.exitValue(),
                stdout = synchronized(stdoutBuf) { stdoutBuf.toString() },
                stderr = synchronized(stderrBuf) { stderrBuf.toString() },
                launchMethod = launch.method,
            )
        } finally {
            if (process.isAlive) {
                runCatching { process.destroy() }
                runCatching { process.destroyForcibly() }
            }
            runCatching { process.inputStream.close() }
            runCatching { process.errorStream.close() }
            stdoutThread.interrupt()
            stderrThread.interrupt()
            activeFfmpegProcesses.remove(operationId)
        }
    }

    private fun handleRunFFmpeg(call: MethodCall, result: MethodChannel.Result) {
        if (!ensureReady(result)) return
        val args = call.argument<List<String>>("args") ?: emptyList()
        if (args.isEmpty()) {
            result.error("INVALID_ARG", "args must be a non-empty list", null)
            return
        }
        val operationId = call.argument<String>("operationId")
            ?.takeIf { it.isNotBlank() }
            ?: newOperationId("ffmpeg")
        val binary = findFfmpegBinary()
        if (binary == null) {
            val details = buildFfmpegSearchDebugInfo()
            mainHandler.post {
                result.error(
                    "FFMPEG_NOT_FOUND",
                    "ffmpeg binary not found on device. ${details.summary}",
                    details.full,
                )
            }
            return
        }
        Log.i(FFMPEG_TAG, "runFFmpeg op=$operationId bin=${binary.absolutePath}")
        val worker = Thread {
            try {
                if (isOperationCancelled(operationId)) throw IOException("Operation cancelled")
                val captured = captureFfmpeg(binary, args, operationId)
                mainHandler.post {
                    result.success(
                        mapOf(
                            "rc" to captured.rc,
                            "stdout" to captured.stdout,
                            "stderr" to captured.stderr,
                            "durationMs" to 0L,
                            "launchMethod" to captured.launchMethod,
                            "operationId" to operationId,
                        )
                    )
                }
            } catch (e: Throwable) {
                Log.e(FFMPEG_TAG, "runFFmpeg failed op=$operationId", e)
                val cancelled = isOperationCancelled(operationId)
                mainHandler.post {
                    result.error(
                        if (cancelled) "FFMPEG_CANCELLED" else "FFMPEG_ERROR",
                        e.message ?: e.toString(),
                        null,
                    )
                }
            } finally {
                finishOperation(operationId)
            }
        }
        activeOperationThreads[operationId] = worker
        worker.start()
    }

    private fun handleRunFFmpegWithProgress(call: MethodCall, result: MethodChannel.Result) {
        if (!ensureReady(result)) return
        val args = call.argument<List<String>>("args") ?: emptyList()
        if (args.isEmpty()) {
            result.error("INVALID_ARG", "args must be a non-empty list", null)
            return
        }
        val totalDurationSec = (call.argument<Number>("totalDuration") ?: 0).toDouble()
        val operationId = call.argument<String>("operationId")
            ?.takeIf { it.isNotBlank() }
            ?: newOperationId("ffmpeg")
        val binary = findFfmpegBinary()
        if (binary == null) {
            val details = buildFfmpegSearchDebugInfo()
            mainHandler.post {
                result.error(
                    "FFMPEG_NOT_FOUND",
                    "ffmpeg binary not found on device. ${details.summary}",
                    details.full,
                )
            }
            return
        }

        val worker = Thread {
            var process: Process? = null
            var watchdog: Thread? = null
            val stdoutBuf = StringBuilder()
            val stderrBuf = StringBuilder()
            val done = AtomicBoolean(false)
            val startedMs = System.currentTimeMillis()
            val lastActivityMs = AtomicLong(startedMs)
            try {
                if (isOperationCancelled(operationId)) throw IOException("Operation cancelled")
                val launch = startFfmpegProcess(binary, args, redirectErrorStream = false)
                process = launch.process
                    ?: throw IOException(
                        "Failed to start ffmpeg via ${launch.method}: " +
                            launch.methodAttempts.joinToString("; ") { "${it.first}: ${it.second}" },
                    )
                val runningProcess = process!!
                activeFfmpegProcesses[operationId] = runningProcess
                var reportedProgress = 0.0
                val stdoutThread = streamReader("ffmpeg-progress", runningProcess.inputStream) { line ->
                    lastActivityMs.set(System.currentTimeMillis())
                    synchronized(stdoutBuf) { stdoutBuf.append(line).append('\n') }
                    val progress = parseFfmpegProgress(line, totalDurationSec)
                    if (progress != null &&
                        progress >= reportedProgress &&
                        (progress - reportedProgress >= 0.01 || progress >= 1.0)
                    ) {
                        reportedProgress = progress
                        invokeOnMain(
                            "onFFmpegProgress",
                            mapOf(
                                "progress" to progress,
                                "operationId" to operationId,
                            ),
                        )
                    }
                }
                val stderrThread = streamReader("ffmpeg-stderr", runningProcess.errorStream) { line ->
                    lastActivityMs.set(System.currentTimeMillis())
                    Log.w(FFMPEG_TAG, "stderr: $line")
                    synchronized(stderrBuf) { stderrBuf.append(line).append('\n') }
                }

                watchdog = thread(start = true, isDaemon = true, name = "ffmpeg-watchdog") {
                    try {
                        while (!done.get()) {
                            Thread.sleep(1_000)
                            val now = System.currentTimeMillis()
                            if (isOperationCancelled(operationId) ||
                                now - lastActivityMs.get() > NO_OUTPUT_TIMEOUT_MS ||
                                now - startedMs > HARD_TIMEOUT_MS
                            ) {
                                Log.e(FFMPEG_TAG, "stopping stalled/cancelled ffmpeg op=$operationId")
                                runCatching { runningProcess.destroy() }
                                runCatching { runningProcess.destroyForcibly() }
                                break
                            }
                        }
                    } catch (_: InterruptedException) {
                    }
                }

                if (!runningProcess.waitFor(HARD_TIMEOUT_MS, java.util.concurrent.TimeUnit.MILLISECONDS)) {
                    runCatching { runningProcess.destroyForcibly() }
                    throw IOException("FFmpeg exceeded its hard timeout")
                }
                stdoutThread.join(2_000)
                stderrThread.join(2_000)
                if (isOperationCancelled(operationId)) throw IOException("Operation cancelled")
                val totalMs = System.currentTimeMillis() - startedMs
                mainHandler.post {
                    result.success(
                        mapOf(
                            "rc" to runningProcess.exitValue(),
                            "stdout" to synchronized(stdoutBuf) { stdoutBuf.toString() },
                            "stderr" to synchronized(stderrBuf) { stderrBuf.toString() },
                            "durationMs" to totalMs,
                            "launchMethod" to launch.method,
                            "operationId" to operationId,
                        )
                    )
                }
            } catch (e: Throwable) {
                Log.e(FFMPEG_TAG, "ffmpeg run failed op=$operationId", e)
                process?.let {
                    runCatching { it.destroy() }
                    runCatching { it.destroyForcibly() }
                }
                val cancelled = isOperationCancelled(operationId)
                mainHandler.post {
                    result.error(
                        if (cancelled) "FFMPEG_CANCELLED" else "FFMPEG_ERROR",
                        e.message ?: e.toString(),
                        synchronized(stderrBuf) { stderrBuf.toString() }.ifEmpty { null },
                    )
                }
            } finally {
                done.set(true)
                watchdog?.interrupt()
                watchdog?.join(500)
                process?.let {
                    runCatching { it.inputStream.close() }
                    runCatching { it.errorStream.close() }
                }
                activeFfmpegProcesses.remove(operationId)
                finishOperation(operationId)
            }
        }
        activeOperationThreads[operationId] = worker
        worker.start()
    }

    private fun parseFfmpegProgress(line: String, totalDurationSec: Double): Double? {
        if (line == "progress=end") return 1.0
        if (totalDurationSec <= 0.0) return null
        val raw = when {
            line.startsWith("out_time_us=") -> line.substringAfter('=').toLongOrNull()
                ?.let { it / 1_000_000.0 }
            line.startsWith("out_time_ms=") -> line.substringAfter('=').toLongOrNull()
                ?.let { it / 1_000_000.0 }
            else -> null
        } ?: return null
        if (!raw.isFinite() || raw < 0.0) return null
        return (raw / totalDurationSec).coerceIn(0.0, 1.0)
    }

    private fun handleGetFfmpegCapabilities(result: MethodChannel.Result) {
        val operationId = newOperationId("codec_probe")
        val worker = Thread {
            waitForEngineInitialization()
            if (isOperationCancelled(operationId)) {
                finishOperation(operationId)
                return@Thread
            }
            val mediaCodecAac = probeMediaCodecAac()
            try {
                val binary = findFfmpegBinary()
                if (binary == null) {
                    mainHandler.post {
                        result.success(
                            mapOf(
                                "known" to true,
                                "ffmpegFound" to false,
                                "probeOk" to false,
                                "mediaCodecAac" to mediaCodecAac,
                                "encoders" to emptyList<String>(),
                                "muxers" to emptyList<String>(),
                                "error" to "FFmpeg executable is unavailable",
                            )
                        )
                    }
                    return@Thread
                }
                val encoderProbe = captureFfmpeg(
                    binary,
                    listOf("-hide_banner", "-encoders"),
                    operationId,
                )
                val muxerProbe = captureFfmpeg(
                    binary,
                    listOf("-hide_banner", "-muxers"),
                    operationId,
                )
                val probeOk = encoderProbe.rc == 0 && muxerProbe.rc == 0
                val encoderText = encoderProbe.stdout + encoderProbe.stderr
                val muxerText = muxerProbe.stdout + muxerProbe.stderr
                val error = if (probeOk) {
                    null
                } else {
                    (encoderProbe.stderr + muxerProbe.stderr).trim().takeLast(2_000)
                        .ifEmpty { "FFmpeg capability probe failed" }
                }
                mainHandler.post {
                    result.success(
                        mapOf(
                            "known" to true,
                            "ffmpegFound" to true,
                            "probeOk" to probeOk,
                            "mediaCodecAac" to mediaCodecAac,
                            "path" to binary.absolutePath,
                            "encoders" to parseFfmpegNames(encoderText),
                            "muxers" to parseFfmpegNames(muxerText),
                            "error" to error,
                        )
                    )
                }
            } catch (e: Throwable) {
                Log.e(FFMPEG_TAG, "FFmpeg capability probe failed", e)
                mainHandler.post {
                    result.success(
                        mapOf(
                            "known" to true,
                            "ffmpegFound" to false,
                            "probeOk" to false,
                            "mediaCodecAac" to mediaCodecAac,
                            "encoders" to emptyList<String>(),
                            "muxers" to emptyList<String>(),
                            "error" to (e.message ?: e.toString()),
                        )
                    )
                }
            } finally {
                finishOperation(operationId)
            }
        }
        activeOperationThreads[operationId] = worker
        worker.start()
    }

    private fun waitForEngineInitialization(timeoutMs: Long = 60_000L) {
        val deadline = System.currentTimeMillis() + timeoutMs
        while (!ZenithApp.isInitialized &&
            ZenithApp.initError == null &&
            System.currentTimeMillis() < deadline
        ) {
            try {
                Thread.sleep(100L)
            } catch (_: InterruptedException) {
                return
            }
        }
    }

    private fun parseFfmpegNames(text: String): List<String> {
        val names = linkedSetOf<String>()
        for (line in text.lineSequence()) {
            val fields = line.trim().split(Regex("\\s+"))
            if (fields.size < 2) continue
            if (!fields[0].matches(Regex("[A-Z.]+"))) continue
            if (!fields[1].matches(Regex("[A-Za-z0-9_]+"))) continue
            names.add(fields[1])
        }
        return names.toList()
    }

    private fun probeMediaCodecAac(): Boolean {
        val codecInfos = runCatching {
            MediaCodecList(MediaCodecList.ALL_CODECS).codecInfos.toList()
        }.getOrElse {
            Log.w(TAG, "Unable to enumerate MediaCodec AAC encoders", it)
            return false
        }
        for (info in codecInfos) {
            if (!info.isEncoder ||
                info.supportedTypes.none { it.equals("audio/mp4a-latm", ignoreCase = true) }
            ) {
                continue
            }
            var codec: MediaCodec? = null
            var started = false
            try {
                codec = MediaCodec.createByCodecName(info.name)
                val format = MediaFormat.createAudioFormat(
                    "audio/mp4a-latm",
                    44_100,
                    2,
                )
                format.setInteger(
                    MediaFormat.KEY_AAC_PROFILE,
                    MediaCodecInfo.CodecProfileLevel.AACObjectLC,
                )
                format.setInteger(MediaFormat.KEY_BIT_RATE, 256_000)
                codec.configure(
                    format,
                    null,
                    null,
                    MediaCodec.CONFIGURE_FLAG_ENCODE,
                )
                codec.start()
                started = true
                Log.i(TAG, "MediaCodec AAC probe succeeded with ${info.name}")
                return true
            } catch (e: Throwable) {
                Log.w(TAG, "MediaCodec AAC probe failed for ${info.name}: ${e.message}")
            } finally {
                if (started) runCatching { codec?.stop() }
                runCatching { codec?.release() }
            }
        }
        return false
    }

    private fun handleGetFfmpegInfo(result: MethodChannel.Result) {
        val (binary, attempts) = findFfmpegBinaryWithLog()
        if (binary == null) {
            val details = buildFfmpegSearchDebugInfo()
            mainHandler.post {
                result.success(
                    mapOf(
                        "found" to false,
                        "path" to null,
                        "size" to 0L,
                        "executable" to false,
                        "error" to details.summary,
                        "details" to details.full,
                        "findStrategy" to (lastFindStrategy ?: "<none>"),
                        "attempts" to attempts.map { attemptToMap(it) },
                    )
                )
            }
            return
        }
        val canExec = runCatching { binary.canExecute() }.getOrDefault(false)
        val size = runCatching { binary.length() }.getOrDefault(0L)
        mainHandler.post {
            result.success(
                mapOf(
                    "found" to true,
                    "path" to binary.absolutePath,
                    "size" to size,
                    "executable" to canExec,
                    "findStrategy" to (lastFindStrategy ?: "<none>"),
                    "attempts" to attempts.map { attemptToMap(it) },
                )
            )
        }
    }

    private data class FfmpegSearchDebug(
        val summary: String,
        val full: String,
    )

    private fun buildFfmpegSearchDebugInfo(): FfmpegSearchDebug {
        val base = File(
            applicationContext.noBackupFilesDir,
            "youtubedl-android/packages/ffmpeg"
        )
        val altBases = listOf(
            File(applicationContext.noBackupFilesDir, "youtubedl-android"),
            File(applicationContext.filesDir, "youtubedl-android/packages/ffmpeg"),
            File(applicationContext.filesDir, "youtubedl-android"),
            File(applicationContext.cacheDir, "youtubedl-android/packages/ffmpeg"),
        )
        val sb = StringBuilder()
        sb.append("Searched locations:\n")
        sb.append("  - ${base.absolutePath} (exists=${base.exists()})\n")
        for (alt in altBases) {
            sb.append("  - ${alt.absolutePath} (exists=${alt.exists()})\n")
        }
        sb.append("\nFFmpeg init state: isInitialized=${ZenithApp.isInitialized}, initError=${ZenithApp.initError}")
        return FfmpegSearchDebug(
            summary = "FFmpeg was never extracted. Make sure the app has finished initializing on first run.",
            full = sb.toString(),
        )
    }

    private fun handleTestFfmpeg(result: MethodChannel.Result) {
        val (binary, attempts) = findFfmpegBinaryWithLog()
        if (binary == null) {
            val details = buildFfmpegSearchDebugInfo()
            val attemptsLog = renderAttemptsForUi(attempts)
            mainHandler.post {
                result.error(
                    "FFMPEG_NOT_FOUND",
                    "ffmpeg binary not found.\n${details.summary}\n$attemptsLog",
                    details.full + "\n\nATTEMPTS:\n$attemptsLog",
                )
            }
            return
        }
        Log.i(FFMPEG_TAG, "testFfmpeg bin=${binary.absolutePath}")
        val operationId = newOperationId("ffmpeg_test")
        val worker = Thread {
            try {
                val captured = captureFfmpeg(binary, listOf("-version"), operationId)
                mainHandler.post {
                    result.success(
                        mapOf(
                            "rc" to captured.rc,
                            "stdout" to captured.stdout,
                            "stderr" to captured.stderr,
                            "launchMethod" to captured.launchMethod,
                            "findStrategy" to (lastFindStrategy ?: "<none>"),
                            "attempts" to attempts.map { attemptToMap(it) },
                        )
                    )
                }
            } catch (e: Throwable) {
                Log.e(FFMPEG_TAG, "testFfmpeg failed", e)
                mainHandler.post {
                    result.error("FFMPEG_ERROR", e.message ?: e.toString(), null)
                }
            } finally {
                finishOperation(operationId)
            }
        }
        activeOperationThreads[operationId] = worker
        worker.start()
    }

    private fun attemptToMap(a: FfmpegAttempt): Map<String, Any?> = mapOf(
        "strategy" to a.strategy,
        "path" to a.path,
        "exists" to a.exists,
        "canExecute" to a.canExecute,
        "copied" to a.copied,
        "verifyOk" to a.verifyOk,
        "error" to a.error,
    )

    private fun renderAttemptsForUi(attempts: List<FfmpegAttempt>): String {
        if (attempts.isEmpty()) return "  (no attempts recorded)"
        val sb = StringBuilder()
        for ((i, a) in attempts.withIndex()) {
            sb.append("  [").append(i + 1).append("] strategy=").append(a.strategy)
                .append(" path=").append(a.path)
                .append(" exists=").append(a.exists)
                .append(" exec=").append(a.canExecute)
                .append(" copied=").append(a.copied)
                .append(" verifyOk=").append(a.verifyOk)
            if (a.error != null) {
                sb.append(" error=").append(a.error)
            }
            sb.append('\n')
        }
        return sb.toString()
    }

    private fun streamReader(
        tag: String,
        stream: java.io.InputStream,
        onLine: (String) -> Unit,
    ): Thread {
        val t = Thread {
            try {
                BufferedReader(InputStreamReader(stream)).use { reader ->
                    var line: String?
                    while (reader.readLine().also { line = it } != null) {
                        val current = line ?: continue
                        onLine(current)
                    }
                }
            } catch (e: Exception) {
                Log.w(tag, "stream reader ended: ${e.message}")
            }
        }
        t.isDaemon = true
        t.start()
        return t
    }

    private fun handleDebugFFmpeg(result: MethodChannel.Result) {
        Thread {
            try {
                val info = debugFFmpegExtraction()
                mainHandler.post { result.success(info) }
            } catch (e: Throwable) {
                Log.e(TAG, "debugFFmpeg failed", e)
                mainHandler.post {
                    result.error("DEBUG_FAILED", e.message ?: e.toString(), null)
                }
            }
        }.start()
    }

    private fun debugFFmpegExtraction(): Map<String, Any?> {
        val ctx = applicationContext
        val nativeLibDir = runCatching { applicationInfo.nativeLibraryDir }
            .getOrDefault("<unknown>")
        val libffmpegZip = File(nativeLibDir, "libffmpeg.zip.so")
        val libffmpeg = File(nativeLibDir, "libffmpeg.so")
        val libqjs = File(nativeLibDir, "libqjs.so")
        val libpython = File(nativeLibDir, "libpython.so")
        val libpythonZip = File(nativeLibDir, "libpython.zip.so")
        val noBackup = runCatching { ctx.noBackupFilesDir.absolutePath }
            .getOrDefault("<unknown>")
        val extractionDir = File(noBackup, "youtubedl-android/packages/ffmpeg")
        // Use the verbose form to capture the full attempt log
        val (found, attempts) = findFfmpegBinaryWithLog()

        val contents = mutableListOf<Map<String, Any?>>()
        if (extractionDir.exists()) {
            var count = 0
            extractionDir.walkTopDown().forEach { f ->
                if (count++ > 500) return@forEach
                if (!f.absolutePath.startsWith(extractionDir.absolutePath)) return@forEach
                contents.add(
                    mapOf(
                        "path" to f.absolutePath,
                        "name" to f.name,
                        "isFile" to f.isFile,
                        "isDir" to f.isDirectory,
                        "size" to if (f.isFile) f.length() else 0L,
                        "canRead" to f.canRead(),
                        "canExecute" to if (f.isFile) f.canExecute() else false,
                    )
                )
            }
        }

        val arch = Build.SUPPORTED_ABIS.firstOrNull() ?: "<unknown>"
        val allAbis = Build.SUPPORTED_ABIS.joinToString(", ")
        val bundledAvail = ZenithApp.bundledFfmpegAvailable(ctx, arch)
        val bundledAssetPath = "assets/${ZenithApp.bundledFfmpegAssetPath(arch)}"
        val bundledLibDir = "assets/${ZenithApp.bundledLibAssetPath(arch)}"

        val bundledAssetContents = runCatching {
            if (bundledAvail) {
                ctx.assets.list("ffmpeg/$arch/bin")?.map { "$arch/bin/$it" } ?: emptyList()
            } else {
                emptyList()
            }
        }.getOrDefault(emptyList())

        val candidates = buildFfmpegCandidateList().map {
            mapOf(
                "path" to it.absolutePath,
                "exists" to it.exists(),
                "isFile" to it.isFile,
                "canExecute" to (it.isFile && it.canExecute()),
                "size" to if (it.isFile) it.length() else 0L,
            )
        }

        val nativeLibContents = runCatching {
            File(nativeLibDir).listFiles()?.sortedBy { it.name }?.map {
                mapOf(
                    "name" to it.name,
                    "size" to it.length(),
                )
            } ?: emptyList()
        }.getOrDefault(emptyList())

        val codeCacheDir = runCatching { ctx.codeCacheDir.absolutePath }
            .getOrDefault("<unknown>")
        val cacheDir = runCatching { ctx.cacheDir.absolutePath }
            .getOrDefault("<unknown>")
        val externalFilesDir = runCatching {
            ctx.getExternalFilesDir(null)?.absolutePath ?: "<none>"
        }.getOrDefault("<unknown>")

        val codeCacheFfmpeg = File(ctx.codeCacheDir, "ffmpeg")
        val cacheFfmpeg = File(ctx.cacheDir, "ffmpeg")
        val extFfmpeg = ctx.getExternalFilesDir(null)?.let { File(it, "ffmpeg") }

        val altLocations = mapOf(
            "codeCacheDir" to codeCacheDir,
            "cacheDir" to cacheDir,
            "externalFilesDir" to externalFilesDir,
            "codeCacheFfmpegExists" to codeCacheFfmpeg.exists(),
            "codeCacheFfmpegExec" to codeCacheFfmpeg.canExecute(),
            "cacheFfmpegExists" to cacheFfmpeg.exists(),
            "cacheFfmpegExec" to cacheFfmpeg.canExecute(),
            "extFfmpegExists" to (extFfmpeg?.exists() == true),
            "extFfmpegExec" to (extFfmpeg?.canExecute() == true),
        )

        return mapOf(
            "arch" to arch,
            "allAbis" to allAbis,
            "nativeLibraryDir" to nativeLibDir,
            "noBackupFilesDir" to noBackup,
            "codeCacheDir" to codeCacheDir,
            "cacheDir" to cacheDir,
            "externalFilesDir" to externalFilesDir,
            "extractionDir" to extractionDir.absolutePath,
            "extractionDirExists" to extractionDir.exists(),
            "extractionDirContents" to contents,
            "candidates" to candidates,
            "nativeLibContents" to nativeLibContents,
            "libffmpegZipSoExists" to libffmpegZip.exists(),
            "libffmpegZipSoSize" to libffmpegZip.length(),
            "libffmpegSoExists" to libffmpeg.exists(),
            "libffmpegSoSize" to libffmpeg.length(),
            "libqjsSoExists" to libqjs.exists(),
            "libqjsSoSize" to libqjs.length(),
            "libpythonSoExists" to libpython.exists(),
            "libpythonSoSize" to libpython.length(),
            "libpythonZipSoExists" to libpythonZip.exists(),
            "libpythonZipSoSize" to libpythonZip.length(),
            "ffmpegInPath" to found?.absolutePath,
            "ffmpegSize" to (found?.length() ?: 0L),
            "ffmpegExecutable" to (found?.canExecute() == true),
            "findStrategy" to (lastFindStrategy ?: "<none>"),
            "attempts" to attempts.map { attemptToMap(it) },
            "altLocations" to altLocations,
            "isFFmpegInitialized" to ZenithApp.isInitialized,
            "initError" to ZenithApp.initError,
            "packageName" to ctx.packageName,
            "sdkInt" to Build.VERSION.SDK_INT,
            "model" to Build.MODEL,
            "manufacturer" to Build.MANUFACTURER,
            "bundledFfmpegAvailable" to bundledAvail,
            "bundledFfmpegAssetPath" to bundledAssetPath,
            "bundledFfmpegLibAssetDir" to bundledLibDir,
            "bundledAssetContents" to bundledAssetContents,
        )
    }

    private fun handleForceExtractFFmpeg(result: MethodChannel.Result) {
        Thread {
            try {
                val outcome = forceExtractFFmpeg()
                mainHandler.post { result.success(outcome) }
            } catch (e: Throwable) {
                Log.e(TAG, "forceExtractFFmpeg failed", e)
                mainHandler.post {
                    result.error("FORCE_EXTRACT_FAILED", e.message ?: e.toString(), null)
                }
            }
        }.start()
    }

    private fun forceExtractFFmpeg(): Map<String, Any?> {
        val log = StringBuilder()
        log.append("forceExtractFFmpeg: starting\n")

        val noBackup = applicationContext.noBackupFilesDir
        val pkgRoot = File(noBackup, "youtubedl-android/packages")
        val ffmpegDir = File(pkgRoot, "ffmpeg")
        val arch = Build.SUPPORTED_ABIS.firstOrNull() ?: ""

        log.append("  pkgRoot=$pkgRoot exists=${pkgRoot.exists()}\n")
        log.append("  ffmpegDir=$ffmpegDir exists=${ffmpegDir.exists()}\n")
        log.append("  arch=$arch\n")
        log.append("  bundled ffmpeg asset available: ${ZenithApp.bundledFfmpegAvailable(applicationContext, arch)}\n")
        log.append("  bundled ffmpeg asset path: assets/${ZenithApp.bundledFfmpegAssetPath(arch)}\n")

        // 1. Delete the existing extraction dir
        try {
            if (ffmpegDir.exists()) {
                ffmpegDir.deleteRecursively()
                log.append("  deleted existing ffmpegDir: ${ffmpegDir.exists()}\n")
            }
        } catch (t: Throwable) {
            log.append("  ERROR deleting ffmpegDir: ${t.message}\n")
        }

        // 2. Use the custom bundled extraction (replaces the broken library FFmpeg.init)
        var initThrew: Throwable? = null
        try {
            val (bin, exLog) = ZenithApp.extractBundledFfmpeg(applicationContext, ffmpegDir)
            log.append(exLog)
            if (bin == null) {
                initThrew = IllegalStateException("bundled ffmpeg extraction produced no binary")
            }
        } catch (t: Throwable) {
            initThrew = t
            log.append("  custom extraction THREW: ${t.javaClass.simpleName}: ${t.message}\n")
            var cause: Throwable? = t.cause
            while (cause != null) {
                log.append("    caused by: ${cause.javaClass.simpleName}: ${cause.message}\n")
                cause = cause.cause
            }
        }

        // 3. List what we got back
        if (ffmpegDir.exists()) {
            ffmpegDir.walkTopDown().forEach { f ->
                log.append("  after-extract entry: ${f.absolutePath} (file=${f.isFile}, size=${if (f.isFile) f.length() else 0})\n")
            }
        } else {
            log.append("  after-extract: ffmpegDir STILL does not exist\n")
        }

        // 4. Re-run the find
        val found = findFfmpegBinary()
        log.append("  re-find result: ${found?.absolutePath ?: "<null>"}\n")

        return mapOf(
            "log" to log.toString(),
            "ffmpegDir" to ffmpegDir.absolutePath,
            "ffmpegDirExists" to ffmpegDir.exists(),
            "ffmpegFound" to (found != null),
            "ffmpegPath" to found?.absolutePath,
            "ffmpegSize" to (found?.length() ?: 0L),
            "ffmpegExecutable" to (found?.canExecute() == true),
            "initThrew" to (initThrew != null),
            "initError" to initThrew?.let { "${it.javaClass.simpleName}: ${it.message}" },
            "arch" to arch,
        )
    }
}
