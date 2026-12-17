package com.colibry.gallery

import android.Manifest
import android.app.Activity
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.util.Size
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

private const val MAX_FULL_RESOLUTION_BYTES = 64L * 1024L * 1024L
private const val MAX_TEMP_COPY_BYTES = 256L * 1024L * 1024L
private const val MAX_MEDIA_ITEMS = 100_000

/**
 * Native MediaStore access for Gallery.
 *
 * This bypasses the `photo_manager` Flutter package entirely and queries
 * MediaStore.Images / MediaStore.Video directly via ContentResolver.
 * The OS maintains its own thumbnail cache, so [getThumbnail] returns
 * in ~1-5 ms on a warm cache — no decode, no resize, no Dart-side I/O.
 *
 * Method channel: "zenith/media"
 * Methods:
 *   - "getAllMedia"      → List<Map> of every image + video on the device
 *   - "getThumbnail"     → ByteArray (JPEG) for a given MediaStore _ID
 *   - "getFullImage"     → ByteArray (JPEG) for the full-resolution image
 *   - "hasPermission"    → bool
 *   - "getFileUri"       → String (content:// URI) for sharing / opening
 */
class MainActivity : FlutterActivity() {

    private val CHANNEL = "zenith/media"
    private val mediaExecutor: ExecutorService = Executors.newFixedThreadPool(2)
    private val thumbnailCacheLock = Any()
    private var thumbnailWrites = 0
    private val trashRequestCode = 6384
    private var trashResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "hasPermission" -> result.success(hasPermission())

                        "getAllMedia" -> runMediaTask(result) { getAllMedia() }
                        "getTrash" -> runMediaTask(result) { getTrashedMedia() }
                        "trimVideo" -> {
                            val source = Uri.parse(requireNotNull(call.argument<String>("source")))
                            val start = requireNotNull(call.argument<Number>("startMs")).toLong()
                            val end = requireNotNull(call.argument<Number>("endMs")).toLong()
                            val name = call.argument<String>("name").orEmpty()
                            val rotation = call.argument<Int>("rotation") ?: 0
                            val keepAudio = call.argument<Boolean>("keepAudio") != false
                            runMediaTask(result) {
                                VideoTrim.save(applicationContext, source, start, end, name, rotation, keepAudio)
                            }
                        }
                        "setTrashed" -> {
                            val ids = call.argument<List<String>>("ids").orEmpty()
                            setTrashed(ids, call.argument<Boolean>("trashed") == true, result)
                        }

                        "getThumbnail" -> {
                            val idStr = call.argument<String>("id")
                            val isVideo = call.argument<Boolean>("isVideo") ?: false
                            val width = call.argument<Int>("width") ?: 256
                            val height = call.argument<Int>("height") ?: 256
                            if (idStr == null) {
                                result.error("bad_args", "missing id", null)
                                return@setMethodCallHandler
                            }
                            val mediaId = parseMediaStoreId(idStr, isVideo)
                            if (mediaId == null) {
                                result.error("bad_args", "invalid id", null)
                                return@setMethodCallHandler
                            }
                            runMediaTask(result) {
                                getThumbnail(mediaId.id, mediaId.isVideo, width, height)
                            }
                        }

                        "getFullImage" -> {
                            val idStr = call.argument<String>("id")
                            val isVideo = call.argument<Boolean>("isVideo") ?: false
                            if (idStr == null) {
                                result.error("bad_args", "missing id", null)
                                return@setMethodCallHandler
                            }
                            val mediaId = parseMediaStoreId(idStr, isVideo)
                            if (mediaId == null) {
                                result.error("bad_args", "invalid id", null)
                                return@setMethodCallHandler
                            }
                            runMediaTask(result) {
                                getFullImage(mediaId.id, mediaId.isVideo)
                            }
                        }

                    "getFileUri" -> {
                        val idStr = call.argument<String>("id")
                        val isVideo = call.argument<Boolean>("isVideo") ?: false
                        if (idStr == null) {
                            result.error("bad_args", "missing id", null)
                            return@setMethodCallHandler
                        }
                         val mediaId = parseMediaStoreId(idStr, isVideo)
                         if (mediaId == null) {
                             result.error("bad_args", "invalid id", null)
                             return@setMethodCallHandler
                         }
                          runMediaTask(result) {
                              getFileUri(mediaId.id, mediaId.isVideo)
                          }
                    }

                    "copyToTempFile" -> {
                        val idStr = call.argument<String>("id")
                        val isVideo = call.argument<Boolean>("isVideo") ?: false
                        val tempPath = call.argument<String>("tempPath")
                        if (idStr == null || tempPath == null) {
                            result.error("bad_args", "missing id or tempPath", null)
                            return@setMethodCallHandler
                        }
                         val mediaId = parseMediaStoreId(idStr, isVideo)
                         if (mediaId == null) {
                             result.error("bad_args", "invalid id", null)
                             return@setMethodCallHandler
                         }
                          runMediaTask(result) {
                              copyToTempFile(mediaId.id, mediaId.isVideo, tempPath)
                          }
                    }

                    else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("native_error", e.message, e.stackTraceToString())
                }
            }
    }

    private fun <T> runMediaTask(result: MethodChannel.Result, task: () -> T) {
        try {
            mediaExecutor.execute {
                try {
                    val value = task()
                    runOnUiThread { result.success(value) }
                } catch (e: Exception) {
                    runOnUiThread {
                        result.error("media_error", e.message, e.stackTraceToString())
                    }
                }
            }
        } catch (_: RejectedExecutionException) {
            result.error("disposed", "Media service is unavailable", null)
        }
    }

    override fun onDestroy() {
        trashResult?.error("disposed", "Gallery closed during confirmation", null)
        trashResult = null
        mediaExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun getTrashedMedia(): List<Map<String, String>> {
        check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) { "Trash requires Android 11 or newer" }
        val projection = arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DISPLAY_NAME)
        val options = Bundle().apply {
            putInt(MediaStore.QUERY_ARG_MATCH_TRASHED, MediaStore.MATCH_ONLY)
            putStringArray(ContentResolver.QUERY_ARG_SORT_COLUMNS, arrayOf(MediaStore.MediaColumns.DATE_MODIFIED))
            putInt(ContentResolver.QUERY_ARG_SORT_DIRECTION, ContentResolver.QUERY_SORT_DIRECTION_DESCENDING)
        }
        return listOf(
            "image" to MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            "video" to MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
        ).flatMap { (kind, collection) ->
            contentResolver.query(collection, projection, options, null)?.use { cursor ->
                buildList {
                    while (size < 2000 && cursor.moveToNext()) {
                        add(mapOf("id" to "$kind:${cursor.getLong(0)}", "name" to (cursor.getString(1) ?: "Media")))
                    }
                }
            }.orEmpty()
        }
    }

    private fun setTrashed(ids: List<String>, trashed: Boolean, result: MethodChannel.Result) {
        check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) { "Trash requires Android 11 or newer" }
        check(trashResult == null) { "Another trash request is waiting for confirmation" }
        require(ids.size in 1..2000) { "Select between 1 and 2,000 media items" }
        val uris = ids.distinct().map { raw ->
            require(raw.startsWith("image:") || raw.startsWith("video:")) { "Trash requires indexed media" }
            val id = parseMediaStoreId(raw, false)?.takeIf { it.id > 0 }
                ?: throw IllegalArgumentException("Invalid media ID")
            val collection = if (id.isVideo) MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
            ContentUris.withAppendedId(collection, id.id)
        }
        val request = MediaStore.createTrashRequest(contentResolver, uris, trashed)
        trashResult = result
        try {
            startIntentSenderForResult(request.intentSender, trashRequestCode, null, 0, 0, 0)
        } catch (error: Exception) {
            trashResult = null
            throw error
        }
    }

    @Deprecated("Activity result forwarded to Flutter plugins")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != trashRequestCode) return
        val result = trashResult
        trashResult = null
        result?.success(resultCode == Activity.RESULT_OK)
    }

    // ── Permissions ──────────────────────────────────────────────────

    private fun hasPermission(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val selected = checkSelfPermission(
                Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED
            ) == PackageManager.PERMISSION_GRANTED
            val images = checkSelfPermission(Manifest.permission.READ_MEDIA_IMAGES) ==
                    PackageManager.PERMISSION_GRANTED
            val videos = checkSelfPermission(Manifest.permission.READ_MEDIA_VIDEO) ==
                    PackageManager.PERMISSION_GRANTED
            return selected || images || videos
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(Manifest.permission.READ_MEDIA_IMAGES) ==
                    PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.READ_MEDIA_VIDEO) ==
                    PackageManager.PERMISSION_GRANTED
        } else {
            checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) ==
                    PackageManager.PERMISSION_GRANTED
        }
    }

    // ── Media enumeration ────────────────────────────────────────────

    /**
     * Queries MediaStore.Images and MediaStore.Video separately and merges
     * the results.  We query each table directly instead of using
     * photo_manager's "all" bucket because some OEMs break the unified
     * bucket while the individual tables are always correct.
     */
    private fun getAllMedia(): List<Map<String, Any>> {
        val media = mutableListOf<Map<String, Any>>()

        // Images (includes GIFs — detected by mime type on the Dart side)
        media.addAll(queryMediaTable(
            uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            isVideo = false
        ))

        // Videos
        media.addAll(queryMediaTable(
            uri = MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
            isVideo = true
        ))

        // Sort by dateAdded descending (newest first)
        media.sortByDescending { it["dateAdded"] as Long }

        return media.take(MAX_MEDIA_ITEMS)
    }

    private fun queryMediaTable(uri: Uri, isVideo: Boolean): List<Map<String, Any>> {
        val result = mutableListOf<Map<String, Any>>()

        // Build the projection — some columns only exist on certain API
        // levels, so we add them conditionally.
        val projection = mutableListOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.MIME_TYPE,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_ADDED,
            MediaStore.MediaColumns.DATE_MODIFIED,
            MediaStore.MediaColumns.WIDTH,
            MediaStore.MediaColumns.HEIGHT
        )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            projection.add(MediaStore.MediaColumns.RELATIVE_PATH)
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            // On Android 9 and below the _data column is the only way to
            // get the file path. On Android 10+ it's deprecated but still
            // readable with legacy storage; we try RELATIVE_PATH first.
            projection.add(MediaStore.MediaColumns.DATA)
        }

        if (isVideo) {
            projection.add(MediaStore.MediaColumns.DURATION)
        }

        val cursor = try {
            contentResolver.query(
                uri,
                projection.toTypedArray(),
                null,  // no selection — return everything
                null,  // no selection args
                "${MediaStore.MediaColumns.DATE_ADDED} DESC"
            )
        } catch (e: Exception) {
            android.util.Log.e("ZenithMedia", "queryMediaTable failed: ${e.message}")
            return result
        }

        cursor?.use { c ->
            val idCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
            val nameCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DISPLAY_NAME)
            val mimeCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.MIME_TYPE)
            val sizeCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.SIZE)
            val dateAddedCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_ADDED)
            val dateModCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_MODIFIED)
            val widthCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.WIDTH)
            val heightCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.HEIGHT)

            val relPathIdx = c.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
            val dataIdx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
            val durationIdx = if (isVideo) c.getColumnIndex(MediaStore.MediaColumns.DURATION) else -1

            while (c.moveToNext() && result.size < MAX_MEDIA_ITEMS) {
                val id = c.getLong(idCol)
                val name = c.getString(nameCol) ?: "Unknown"
                val mime = c.getString(mimeCol) ?: ""
                val size = c.getLong(sizeCol)
                val dateAdded = c.getLong(dateAddedCol) * 1000L   // s → ms
                val dateMod = c.getLong(dateModCol) * 1000L
                val width = c.getInt(widthCol)
                val height = c.getInt(heightCol)
                val duration = if (durationIdx >= 0) c.getLong(durationIdx) / 1000L else 0L  // ms → s

                // Build a best-effort file path. On Android 10+ we use
                // RELATIVE_PATH + DISPLAY_NAME; on 9 and below we use _data.
                val relPath = if (relPathIdx >= 0) c.getString(relPathIdx) ?: "" else ""
                val dataPath = if (dataIdx >= 0) c.getString(dataIdx) ?: "" else ""
                val path = when {
                    dataPath.isNotEmpty() -> dataPath
                    relPath.isNotEmpty() -> "/storage/emulated/0/$relPath$name"
                    else -> ""
                }

                val item = mapOf<String, Any>(
                    "id" to "${if (isVideo) "video" else "image"}:$id",
                    "path" to path,
                    "name" to name,
                    "mimeType" to mime,
                    "size" to size,
                    "dateAdded" to dateAdded,
                    "dateModified" to dateMod,
                    "width" to width,
                    "height" to height,
                    "isVideo" to isVideo,
                    "duration" to duration,
                    "relativePath" to relPath
                )
                result.add(item)
            }
        }

        return result
    }

    private data class MediaStoreId(val id: Long, val isVideo: Boolean)

    private fun parseMediaStoreId(raw: String, fallbackIsVideo: Boolean): MediaStoreId? {
        val separator = raw.indexOf(':')
        val namespace = if (separator > 0) raw.substring(0, separator) else ""
        val value = if (separator > 0) raw.substring(separator + 1) else raw
        val isVideo = when (namespace) {
            "image" -> false
            "video" -> true
            else -> fallbackIsVideo
        }
        return value.toLongOrNull()?.let { MediaStoreId(it, isVideo) }
    }

    // ── Thumbnails ───────────────────────────────────────────────────

    /**
     * Returns a JPEG-encoded thumbnail for the given MediaStore _ID.
     *
     * On Android 10+ (API 29) we use [ContentResolver.loadThumbnail],
     * which is the modern API and hits the OS's on-disk thumbnail cache.
     * On older devices we fall back to the deprecated
     * [MediaStore.Images.Thumbnails.getThumbnail] / Video equivalent.
     *
     * Both paths return in 1-5 ms on a warm cache, 20-80 ms cold.
     */
    private fun getThumbnail(id: Long, isVideo: Boolean, width: Int, height: Int): ByteArray? {
        if (width <= 0 || height <= 0) return null
        val safeWidth = width.coerceIn(32, 2048)
        val safeHeight = height.coerceIn(32, 2048)
        return try {
            val uri = if (isVideo) {
                ContentUris.withAppendedId(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id
                )
            } else {
                ContentUris.withAppendedId(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id
                )
            }

            // MediaStore's thumbnail cache avoids decoding the original on a
            // warm launch. Cache our encoded, cropped result too, so reopening
            // the app avoids the extra bitmap crop and JPEG compression.
            val revision = runCatching {
                contentResolver.query(
                    uri,
                    arrayOf(MediaStore.MediaColumns.DATE_MODIFIED, MediaStore.MediaColumns.SIZE),
                    null, null, null
                )?.use { cursor ->
                    if (cursor.moveToFirst()) "${cursor.getLong(0)}_${cursor.getLong(1)}" else null
                }
            }.getOrNull()
            val cacheFile = revision?.let {
                File(File(cacheDir, "grid-thumbnails-v1"),
                    "${if (isVideo) "v" else "i"}_${id}_${it}_${safeWidth}x$safeHeight.jpg")
            }
            if (cacheFile != null && cacheFile.isFile && cacheFile.length() in 1L..1_048_576L) {
                try {
                    val bytes = cacheFile.readBytes()
                    cacheFile.setLastModified(System.currentTimeMillis())
                    return bytes
                } catch (_: Exception) {
                    // Recreate an evicted or unreadable cache entry.
                }
            }
            val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                // Android 10+: the system generates and caches thumbnails
                // automatically.  This is the fastest path.
                contentResolver.loadThumbnail(uri, Size(safeWidth, safeHeight), null)
            } else {
                // Android 9 and below: use the legacy thumbnail tables.
                val kind = if (safeWidth <= 96) {
                    MediaStore.Images.Thumbnails.MICRO_KIND  // 96×96
                } else {
                    MediaStore.Images.Thumbnails.MINI_KIND  // 512×384
                }
                if (isVideo) {
                    MediaStore.Video.Thumbnails.getThumbnail(
                        contentResolver, id, kind, null
                    )
                } else {
                    MediaStore.Images.Thumbnails.getThumbnail(
                        contentResolver, id, kind, null
                    )
                }
            }

            bitmap?.let { bmp ->
                // OS thumbnail APIs can return a different aspect ratio. Crop
                // the center first, then scale; scaling directly to width x
                // height stretches portraits and panoramas.
                val transformed = centerCropAndScale(bmp, safeWidth, safeHeight)
                try {
                    val stream = ByteArrayOutputStream()
                    transformed.compress(Bitmap.CompressFormat.JPEG, 85, stream)
                    val bytes = stream.toByteArray()
                    if (cacheFile != null && bytes.size <= 1_048_576) {
                        synchronized(thumbnailCacheLock) {
                            try {
                                val dir = cacheFile.parentFile!!
                                dir.mkdirs()
                                val temporary = File.createTempFile("thumb-", ".tmp", dir)
                                try {
                                    temporary.writeBytes(bytes)
                                    temporary.renameTo(cacheFile)
                                } finally {
                                    temporary.delete()
                                }
                                if (++thumbnailWrites % 128 == 0) {
                                    val files = dir.listFiles()?.filter { it.extension == "jpg" }.orEmpty()
                                    var total = files.sumOf { it.length() }
                                    if (total > 128L * 1024 * 1024) {
                                        for (old in files.sortedBy { it.lastModified() }) {
                                            if (total <= 96L * 1024 * 1024) break
                                            val length = old.length()
                                            if (old.delete()) total -= length
                                        }
                                    }
                                }
                            } catch (_: Exception) {
                                // The OS cache remains available if disk caching fails.
                            }
                        }
                    }
                    bytes
                } finally {
                    if (transformed !== bmp && !transformed.isRecycled) {
                        transformed.recycle()
                    }
                    if (!bmp.isRecycled) bmp.recycle()
                }
            }
        } catch (e: Exception) {
            android.util.Log.w("ZenithMedia", "getThumbnail failed for id=$id: ${e.message}")
            null
        }
    }

    private fun centerCropAndScale(
        source: Bitmap,
        targetWidth: Int,
        targetHeight: Int
    ): Bitmap {
        val sourceRatio = source.width.toFloat() / source.height.toFloat()
        val targetRatio = targetWidth.toFloat() / targetHeight.toFloat()

        val cropWidth: Int
        val cropHeight: Int
        if (sourceRatio > targetRatio) {
            cropHeight = source.height
            cropWidth = (source.height * targetRatio).toInt().coerceAtLeast(1)
        } else {
            cropWidth = source.width
            cropHeight = (source.width / targetRatio).toInt().coerceAtLeast(1)
        }

        val left = ((source.width - cropWidth) / 2).coerceAtLeast(0)
        val top = ((source.height - cropHeight) / 2).coerceAtLeast(0)
        val cropped = Bitmap.createBitmap(source, left, top, cropWidth, cropHeight)
        if (cropped.width == targetWidth && cropped.height == targetHeight) {
            return cropped
        }

        val scaled = Bitmap.createScaledBitmap(cropped, targetWidth, targetHeight, true)
        if (scaled !== cropped && !cropped.isRecycled) {
            cropped.recycle()
        }
        return scaled
    }

    // ── Full-resolution image ────────────────────────────────────────

    /**
     * Returns the full-resolution JPEG bytes for the given MediaStore _ID.
     * Used by the editor and the info panel (EXIF / histogram / colours).
     */
    private fun getFullImage(id: Long, isVideo: Boolean): ByteArray? {
        return try {
            val uri = if (isVideo) {
                ContentUris.withAppendedId(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id
                )
            } else {
                ContentUris.withAppendedId(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id
                )
            }
            contentResolver.openInputStream(uri)?.use { input ->
                val output = ByteArrayOutputStream()
                val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                var total = 0L
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > MAX_FULL_RESOLUTION_BYTES) return null
                    output.write(buffer, 0, read)
                }
                output.toByteArray()
            }
        } catch (e: Exception) {
            android.util.Log.w("ZenithMedia", "getFullImage failed for id=$id: ${e.message}")
            null
        }
    }

    // ── Content URI for sharing ──────────────────────────────────────

    private fun getFileUri(id: Long, isVideo: Boolean): String? {
        return try {
            val uri = if (isVideo) {
                ContentUris.withAppendedId(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id
                )
            } else {
                ContentUris.withAppendedId(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id
                )
            }
            uri.toString()
        } catch (e: Exception) {
            null
        }
    }

    /**
     * Copies the content behind a MediaStore `content://` URI to a real
     * filesystem path so Dart's [File] and share_plus can operate on it.
     * Returns true on success.
     */
    private fun copyToTempFile(id: Long, isVideo: Boolean, tempPath: String): Boolean {
        val destination = File(tempPath)
        if (!destination.name.startsWith("zenith_share_") &&
            !destination.name.startsWith("zenith_video_")) {
            android.util.Log.w("ZenithMedia", "Refusing unowned temp filename")
            return false
        }
        val destinationParent = destination.parentFile ?: return false
        val canonicalParent = runCatching { destinationParent.canonicalPath }.getOrNull()
            ?: return false
        val allowedRoots = listOfNotNull(
            cacheDir,
            externalCacheDir,
            filesDir,
        ).mapNotNull { runCatching { it.canonicalPath }.getOrNull() }
        if (allowedRoots.none { canonicalParent == it || canonicalParent.startsWith("$it/") }) {
            android.util.Log.w("ZenithMedia", "Refusing temp path outside app cache")
            return false
        }

        val partial = File(
            destinationParent,
            ".${destination.name}.${System.nanoTime()}.part",
        )
        return try {
            val uri = if (isVideo) {
                ContentUris.withAppendedId(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id
                )
            } else {
                ContentUris.withAppendedId(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id
                )
            }
            val input = contentResolver.openInputStream(uri) ?: return false
            input.use {
                partial.outputStream().use { output ->
                    val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                    var total = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        total += read
                        if (total > MAX_TEMP_COPY_BYTES) {
                            android.util.Log.w("ZenithMedia", "Refusing oversized temp copy")
                            return false
                        }
                        output.write(buffer, 0, read)
                    }
                }
            }
            if (destination.exists() && !destination.delete()) return false
            if (!partial.renameTo(destination)) return false
            true
        } catch (e: Exception) {
            android.util.Log.w("ZenithMedia", "copyToTempFile failed: ${e.message}")
            false
        } finally {
            if (partial.exists()) partial.delete()
        }
    }
}
