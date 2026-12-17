package com.colibry.files.wear

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import java.io.File

/**
 * Minimal file provider for the viewer and share sheet. It only serves regular
 * files under shared storage or this app's private folders; URIs are granted
 * one at a time with [android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION].
 */
class FileContentProvider : ContentProvider() {
    override fun onCreate(): Boolean = true

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor? {
        val context = context ?: return null
        val file = File(uri.path ?: return null)
        if (!isAllowed(context, file)) return null
        val flags = when (mode) {
            "r" -> ParcelFileDescriptor.MODE_READ_ONLY
            "w", "wt" -> ParcelFileDescriptor.MODE_WRITE_ONLY or ParcelFileDescriptor.MODE_TRUNCATE
            "wa" -> ParcelFileDescriptor.MODE_WRITE_ONLY or ParcelFileDescriptor.MODE_APPEND
            "rw" -> ParcelFileDescriptor.MODE_READ_WRITE
            "rwt" -> ParcelFileDescriptor.MODE_READ_WRITE or ParcelFileDescriptor.MODE_TRUNCATE
            else -> return null
        }
        return try {
            ParcelFileDescriptor.open(file, flags)
        } catch (_: Exception) {
            null
        }
    }

    override fun getType(uri: Uri): String? {
        val name = uri.path ?: return null
        val extension = name.substringAfterLast('.', "").lowercase()
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension)
            ?: "application/octet-stream"
    }

    private fun isAllowed(context: Context, file: File): Boolean {
        if (!file.isFile) return false
        val path = try {
            file.canonicalPath
        } catch (_: Exception) {
            return false
        }
        val shared = try {
            Environment.getExternalStorageDirectory().canonicalPath
        } catch (_: Exception) {
            "/storage"
        }
        return path.startsWith(shared) ||
            path.startsWith(context.filesDir.canonicalPath) ||
            path.startsWith(context.cacheDir.canonicalPath)
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor? {
        val file = File(uri.path ?: return null)
        val columns = projection ?: arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        return MatrixCursor(columns, 1).apply {
            val row = newRow()
            columns.forEach { column ->
                when (column) {
                    OpenableColumns.DISPLAY_NAME -> row.add(column, file.name)
                    OpenableColumns.SIZE -> row.add(column, file.length())
                    else -> row.add(column, null)
                }
            }
        }
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
}
