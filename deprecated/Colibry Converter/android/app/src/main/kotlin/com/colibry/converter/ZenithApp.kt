package com.colibry.converter

import android.app.Application
import android.content.Context
import android.os.Build
import android.util.Log
import com.yausername.youtubedl_android.YoutubeDL
import io.flutter.app.FlutterApplication
import java.io.File
import java.io.FileOutputStream
import kotlin.concurrent.thread

class ZenithApp : FlutterApplication() {

    companion object {
        private const val TAG = "ZenithApp"
        private const val FFMPEG_ASSET_ROOT = "ffmpeg"

        @Volatile
        var isInitialized: Boolean = false
            private set

        @Volatile
        var initError: String? = null
            private set

        fun findFfmpegBinary(application: Context): File? {
            val noBackup = application.noBackupFilesDir
            val candidates = listOf(
                File(noBackup, "youtubedl-android/packages/ffmpeg/ffmpeg"),
                File(noBackup, "youtubedl-android/packages/ffmpeg/ffmpeg/ffmpeg"),
                File(noBackup, "youtubedl-android/packages/ffmpeg/ffmpeg/bin/ffmpeg"),
                File(noBackup, "youtubedl-android/packages/ffmpeg/bin/ffmpeg"),
                File(noBackup, "youtubedl-android/ffmpeg"),
                File(noBackup, "youtubedl-android/ffmpeg/ffmpeg"),
            )
            for (c in candidates) {
                if (c.isFile && c.canExecute()) return c
            }
            val treeRoots = listOf(
                File(noBackup, "youtubedl-android/packages/ffmpeg"),
                File(noBackup, "youtubedl-android"),
            )
            for (root in treeRoots) {
                if (!root.exists()) continue
                val walked = root.walkTopDown()
                    .firstOrNull { it.isFile && it.name == "ffmpeg" && it.canExecute() }
                if (walked != null) return walked
            }
            return null
        }

        fun primaryAbi(): String {
            return Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
        }

        fun bundledFfmpegAssetPath(abi: String = primaryAbi()): String =
            "$FFMPEG_ASSET_ROOT/$abi/bin/ffmpeg"

        fun bundledFfprobeAssetPath(abi: String = primaryAbi()): String =
            "$FFMPEG_ASSET_ROOT/$abi/bin/ffprobe"

        fun bundledLibAssetPath(abi: String = primaryAbi()): String =
            "$FFMPEG_ASSET_ROOT/$abi/lib"

        fun bundledFfmpegAvailable(application: Context, abi: String = primaryAbi()): Boolean {
            return try {
                application.assets.open(bundledFfmpegAssetPath(abi)).use { it.read(); true }
            } catch (_: Throwable) {
                false
            }
        }

        /**
         * Extracts the bundled ffmpeg + libs to a fresh extraction directory and
         * returns the path to the ffmpeg binary, or null if anything fails.
         *
         * Layout produced (relative to ffmpegDir):
         *   ffmpeg           - executable binary
         *   ffprobe          - executable binary
         *   lib/libavutil.so.60.26.101   - actual library file
         *   lib/libavutil.so.60          - symlink (or copy) to above
         *   lib/libavutil.so             - symlink (or copy) to above
         *   ... (and similar for avcodec, avformat, avfilter, avdevice, swresample, swscale)
         */
        fun extractBundledFfmpeg(
            application: Context,
            targetDir: File? = null,
        ): Pair<File?, String> {
            val log = StringBuilder()
            val abi = primaryAbi()
            val ffmpegAsset = bundledFfmpegAssetPath(abi)
            val ffprobeAsset = bundledFfprobeAssetPath(abi)
            val libAssetDir = bundledLibAssetPath(abi)

            val root = targetDir ?: File(application.noBackupFilesDir, "youtubedl-android/packages/ffmpeg")
            log.append("extractBundledFfmpeg: abi=$abi root=$root exists=${root.exists()}\n")

            try {
                if (root.exists()) {
                    root.deleteRecursively()
                }
                root.mkdirs()
                if (!root.isDirectory) {
                    log.append("  ERROR: cannot create $root\n")
                    return null to log.toString()
                }
            } catch (t: Throwable) {
                log.append("  ERROR creating $root: ${t.message}\n")
                return null to log.toString()
            }

            val binDir = File(root, "bin").also { it.mkdirs() }
            val libDir = File(root, "lib").also { it.mkdirs() }

            val ffmpegBin = File(root, "ffmpeg")
            val ffprobeBin = File(root, "ffprobe")

            // Copy the ffmpeg binary
            try {
                application.assets.open(ffmpegAsset).use { input ->
                    FileOutputStream(ffmpegBin).use { output ->
                        input.copyTo(output)
                    }
                }
                log.append("  copied ffmpeg: $ffmpegBin size=${ffmpegBin.length()}\n")
            } catch (t: Throwable) {
                log.append("  ERROR copying ffmpeg from assets/$ffmpegAsset: ${t.javaClass.simpleName}: ${t.message}\n")
                return null to log.toString()
            }

            // Copy the ffprobe binary
            try {
                application.assets.open(ffprobeAsset).use { input ->
                    FileOutputStream(ffprobeBin).use { output ->
                        input.copyTo(output)
                    }
                }
                log.append("  copied ffprobe: $ffprobeBin size=${ffprobeBin.length()}\n")
            } catch (t: Throwable) {
                log.append("  WARN: could not copy ffprobe (continuing): ${t.message}\n")
            }

            // Copy the libraries
            var copiedLibs = 0
            try {
                val libNames = application.assets.list(libAssetDir) ?: emptyArray()
                for (libName in libNames) {
                    val assetPath = "$libAssetDir/$libName"
                    val libFile = File(libDir, libName)
                    application.assets.open(assetPath).use { input ->
                        FileOutputStream(libFile).use { output ->
                            input.copyTo(output)
                        }
                    }
                    copiedLibs++
                    log.append("  copied lib: $libFile size=${libFile.length()}\n")

                    // Create short symlinks so the dynamic linker can find e.g. libavutil.so.60
                    // from a DT_NEEDED of "libavutil.so.60"
                    createLibSymlinks(libFile)
                }
            } catch (t: Throwable) {
                log.append("  ERROR copying libs: ${t.javaClass.simpleName}: ${t.message}\n")
                return null to log.toString()
            }
            log.append("  copied $copiedLibs library files\n")

            // chmod +x the binaries
            try {
                ffmpegBin.setReadable(true, false)
                ffmpegBin.setExecutable(true, false)
                ffprobeBin.setReadable(true, false)
                ffprobeBin.setExecutable(true, false)
                Runtime.getRuntime().exec(arrayOf("chmod", "755", ffmpegBin.absolutePath)).waitFor()
                Runtime.getRuntime().exec(arrayOf("chmod", "755", ffprobeBin.absolutePath)).waitFor()
            } catch (t: Throwable) {
                log.append("  WARN: chmod failed: ${t.message}\n")
            }
            log.append("  final: ffmpeg exists=${ffmpegBin.exists()} canExecute=${ffmpegBin.canExecute()} size=${ffmpegBin.length()}\n")
            return ffmpegBin to log.toString()
        }

        /**
         * Creates shorter-name aliases for a versioned .so file. For example, given
         * libavutil.so.60.26.101 it creates libavutil.so.60 and libavutil.so so that
         * the dynamic linker can find the library when looking up "libavutil.so.60".
         */
        private fun createLibSymlinks(libFile: File) {
            val name = libFile.name
            // e.g. "libavutil.so.60.26.101" → create "libavutil.so.60" and "libavutil.so"
            val match = Regex("^(.+\\.so)\\.(\\d+)(?:\\.\\d+){0,3}$").find(name) ?: return
            val base = match.groupValues[1]
            val firstVer = match.groupValues[2]
            listOf(base, "$base.$firstVer").forEach { linkName ->
                if (linkName == name) return@forEach
                val target = File(libFile.parentFile, linkName)
                if (target.exists()) {
                    if (target.length() == libFile.length()) return@forEach
                    target.delete()
                }
                // Try symlink first; fall back to a copy
                try {
                    java.nio.file.Files.createSymbolicLink(target.toPath(), libFile.toPath())
                } catch (_: Throwable) {
                    try {
                        libFile.copyTo(target, overwrite = true)
                    } catch (_: Throwable) {
                    }
                }
            }
        }

        /**
         * Try the bundled ffmpeg first; on any failure fall back to the library's
         * FFmpeg.init() extraction. This wrapper exists so callers don't have to
         * care which path produced the binary.
         */
        fun ensureFfmpegExtracted(application: Context): String {
            val log = StringBuilder()
            val bundledAvail = bundledFfmpegAvailable(application)
            log.append("ensureFfmpegExtracted: bundledAvailable=$bundledAvail abi=${primaryAbi()}\n")
            if (bundledAvail) {
                val (bin, exLog) = extractBundledFfmpeg(application)
                log.append(exLog)
                if (bin != null && bin.canExecute()) {
                    return "BUNDLED\n$log"
                }
                log.append("  bundled extraction did not produce a working binary\n")
            } else {
                log.append("  no bundled ffmpeg in assets/${bundledFfmpegAssetPath()}\n")
            }
            log.append("  ensureFfmpegExtracted: failed, see log\n")
            return log.toString()
        }

        /**
         * Deletes the FFmpeg extraction dir and re-extracts the bundled ffmpeg.
         * Returns a human-readable log of what happened.
         */
        fun forceReinitFFmpeg(application: Context): String {
            val log = StringBuilder()
            val noBackup = application.noBackupFilesDir
            val ffmpegDir = File(noBackup, "youtubedl-android/packages/ffmpeg")
            log.append("forceReinitFFmpeg: ffmpegDir=$ffmpegDir exists=${ffmpegDir.exists()}\n")
            try {
                if (ffmpegDir.exists()) {
                    ffmpegDir.deleteRecursively()
                    log.append("  deleted ffmpegDir, now exists=${ffmpegDir.exists()}\n")
                }
            } catch (t: Throwable) {
                log.append("  ERROR deleting ffmpegDir: ${t.message}\n")
            }
            try {
                val (bin, exLog) = extractBundledFfmpeg(application, ffmpegDir)
                log.append(exLog)
                if (bin == null) {
                    log.append("  extraction FAILED — no ffmpeg binary produced\n")
                }
            } catch (t: Throwable) {
                log.append("  extraction THREW: ${t.javaClass.simpleName}: ${t.message}\n")
            }
            if (ffmpegDir.exists()) {
                var count = 0
                ffmpegDir.walkTopDown().forEach { f ->
                    if (count++ < 60) {
                        log.append("  re-extracted entry: ${f.absolutePath} (file=${f.isFile}, size=${if (f.isFile) f.length() else 0})\n")
                    }
                }
            } else {
                log.append("  re-extract: ffmpegDir STILL does not exist\n")
            }
            val found = findFfmpegBinary(application)
            log.append("  re-find: ${found?.absolutePath ?: "<null>"}\n")
            return log.toString()
        }
    }

    override fun onCreate() {
        super.onCreate()

        try {
            val nativeLibDir = applicationInfo.nativeLibraryDir
            Log.i(TAG, "nativeLibraryDir: $nativeLibDir")
            val libpython = File(nativeLibDir, "libpython.so")
            val libffmpegZip = File(nativeLibDir, "libffmpeg.zip.so")
            val libpythonZip = File(nativeLibDir, "libpython.zip.so")
            val libffmpeg = File(nativeLibDir, "libffmpeg.so")
            val libqjs = File(nativeLibDir, "libqjs.so")
            Log.i(TAG, "libpython.so exists: ${libpython.exists()} (size=${libpython.length()})")
            Log.i(TAG, "libpython.zip.so exists: ${libpythonZip.exists()} (size=${libpythonZip.length()})")
            Log.i(TAG, "libffmpeg.so exists: ${libffmpeg.exists()} (size=${libffmpeg.length()})")
            Log.i(TAG, "libffmpeg.zip.so exists: ${libffmpegZip.exists()} (size=${libffmpegZip.length()})")
            Log.i(TAG, "libqjs.so exists: ${libqjs.exists()} (size=${libqjs.length()})")

            val listed = File(nativeLibDir).listFiles()?.joinToString(", ") { it.name } ?: ""
            Log.i(TAG, "nativeLibraryDir contents: $listed")

            // Verify the R.raw.ytdlp resource is accessible
            try {
                val resId = resources.getIdentifier("ytdlp", "raw", packageName)
                Log.i(TAG, "R.raw.ytdlp resId (via getIdentifier): $resId")
            } catch (t: Throwable) {
                Log.e(TAG, "Failed to look up R.raw.ytdlp", t)
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Failed to enumerate nativeLibraryDir", t)
        }

        thread(start = true, isDaemon = true, name = "yt-dlp-init") {
            var ytdlpOk = false
            var ffmpegOk = false
            var ffmpegError: String? = null

            try {
                Log.i(TAG, "Initializing YoutubeDL...")
                YoutubeDL.getInstance().init(this@ZenithApp)
                Log.i(TAG, "YoutubeDL initialized")
                ytdlpOk = true
            } catch (t: Throwable) {
                Log.e(TAG, "YoutubeDL init failed", t)
                var cause: Throwable? = t.cause
                while (cause != null) {
                    Log.e(TAG, "Caused by: ${cause.javaClass.simpleName}: ${cause.message}", cause)
                    cause = cause.cause
                }
                val causeInfo = t.cause?.let {
                    " (cause: ${it.javaClass.simpleName}: ${it.message})"
                } ?: ""
                initError = "yt-dlp: ${t.javaClass.simpleName}: ${t.message}$causeInfo"
            }

            // The bundled FFmpeg (if present) doesn't need init — we extract it ourselves.
            // We still log the library's FFmpeg init for diagnostic purposes but its
            // success/failure is no longer required for the app to be considered ready.
            try {
                Log.i(TAG, "Probing bundled FFmpeg asset...")
                val bundledAvail = bundledFfmpegAvailable(this@ZenithApp)
                Log.i(TAG, "Bundled ffmpeg asset available for abi=${primaryAbi()}: $bundledAvail")
                if (bundledAvail) {
                    val (bin, exLog) = extractBundledFfmpeg(this@ZenithApp)
                    Log.i(TAG, "Bundled ffmpeg extract log:\n$exLog")
                    if (bin != null && bin.canExecute()) {
                        ffmpegOk = true
                    } else {
                        ffmpegError = "bundled extraction produced no executable binary"
                    }
                } else {
                    ffmpegError = "no bundled ffmpeg asset for abi=" + primaryAbi()
                }
            } catch (t: Throwable) {
                Log.e(TAG, "FFmpeg extraction failed", t)
                var cause: Throwable? = t.cause
                while (cause != null) {
                    Log.e(TAG, "Caused by: ${cause.javaClass.simpleName}: ${cause.message}", cause)
                    cause = cause.cause
                }
                if (ffmpegError == null) {
                    val causeInfo = t.cause?.let {
                        " (cause: ${it.javaClass.simpleName}: ${it.message})"
                    } ?: ""
                    ffmpegError =
                        t.javaClass.simpleName + ": " + t.message + causeInfo
                }
            }

            // FFmpeg is optional for the active AAC/MediaCodec conversion path.
            // A failed FFmpeg extraction must not block yt-dlp metadata or
            // downloads from becoming usable.
            isInitialized = ytdlpOk
            if (ytdlpOk && ffmpegError != null) {
                initError = "optional ffmpeg unavailable: " + ffmpegError
            }
            Log.i(
                TAG,
                "Initialization finished (isInitialized=" + isInitialized +
                    ", ffmpegOk=" + ffmpegOk + ", initError=" + initError + ")",
            )

            if (ffmpegOk) {
                val ffmpegDir = File(
                    applicationContext.noBackupFilesDir,
                    "youtubedl-android/packages/ffmpeg"
                )
                Log.i(TAG, "Post-init FFmpeg dir: $ffmpegDir exists=${ffmpegDir.exists()}")
                if (ffmpegDir.exists()) {
                    var count = 0
                    ffmpegDir.walkTopDown().forEach { f ->
                        if (count++ < 60) {
                            val canExec = if (f.isFile) f.canExecute() else false
                            Log.i(
                                TAG,
                                "  ff-dir: ${f.relativeTo(ffmpegDir)} file=${f.isFile} " +
                                    "size=${if (f.isFile) f.length() else 0} exec=$canExec",
                            )
                        }
                    }
                    val binary = ffmpegDir.walkTopDown()
                        .firstOrNull { it.isFile && it.name == "ffmpeg" }
                    if (binary != null) {
                        binary.setExecutable(true, false)
                        binary.setReadable(true, false)
                        Log.i(
                            TAG,
                            "ffmpeg binary at: ${binary.absolutePath} size=${binary.length()} " +
                                "canExecute=${binary.canExecute()}",
                        )
                    } else {
                        Log.e(TAG, "ffmpeg binary NOT found under $ffmpegDir")
                    }
                }
            }

            // Startup-time safety net: if the binary is still not findable, try once more.
            if (ffmpegOk) {
                try {
                    val binary = findFfmpegBinary(this@ZenithApp)
                    if (binary == null) {
                        Log.w(
                            TAG,
                            "CRITICAL: bundled extraction reported success but binary not found at " +
                                "expected paths — attempting force re-extraction",
                        )
                        val reinitLog = forceReinitFFmpeg(this@ZenithApp)
                        Log.w(TAG, "Startup force re-extract:\n$reinitLog")
                    } else {
                        Log.i(TAG, "Startup FFmpeg check OK: ${binary.absolutePath}")
                    }
                } catch (t: Throwable) {
                    Log.w(TAG, "Startup re-extraction attempt failed: ${t.message}", t)
                }
            }
        }
    }
}
