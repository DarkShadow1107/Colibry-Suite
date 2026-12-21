package com.colibry.coder

import android.content.ContentResolver
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import android.util.AtomicFile
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

internal const val MAX_BYTES = 8 * 1024 * 1024
private const val MAX_FILES = 400
private const val MAX_DOCUMENT = 16 * 1024 * 1024

internal fun validPath(path: String) = path.length in 1..220 && path.split('/').all {
    it.isNotBlank() && it != "." && it != ".." && it.none { c -> c.isISOControl() || c in "\\:?#" }
}

internal fun bytes(value: Any): ByteArray = when (value) {
    is String -> value.toByteArray()
    is JSONObject -> Base64.decode(value.getString("base64"), Base64.NO_WRAP)
    else -> error("Invalid project data")
}

internal fun checkFiles(files: JSONObject) {
    require(files.length() in 1..MAX_FILES) { "A project needs 1–400 files." }
    var total = 0
    for (path in files.keys()) {
        require(validPath(path)) { "Invalid file path: $path" }
        total += bytes(files.get(path)).size
        require(total <= MAX_BYTES) { "Project exceeds 8 MiB." }
    }
}

internal fun AtomicFile.replace(text: String) {
    val data = text.toByteArray()
    require(data.size <= MAX_DOCUMENT) { "Project snapshot is too large." }
    val stream = startWrite()
    try {
        stream.write(data)
        finishWrite(stream)
    } catch (e: Exception) {
        failWrite(stream)
        throw e
    }
}

internal class Projects(private val root: File) {
    init { root.mkdirs() }

    private fun record(id: String): AtomicFile {
        require(UUID.fromString(id).toString() == id)
        return AtomicFile(File(root, "$id.json"))
    }

    @Synchronized fun list(): JSONArray {
        val result = JSONArray()
        for (file in root.listFiles().orEmpty().filter { it.extension == "json" }.sortedByDescending { it.lastModified() }) {
            val id = file.nameWithoutExtension
            val meta = JSONObject().put("id", id).put("modified", file.lastModified())
            try {
                val project = read(id)
                meta.put("name", project.getString("name")).put("count", project.getJSONObject("files").length())
                    .put("entry", project.optString("entry"))
            } catch (_: Exception) {
                meta.put("name", "Unreadable project").put("count", 0)
            }
            result.put(meta)
        }
        return result
    }

    @Synchronized fun read(id: String) = JSONObject(String(record(id).readFully(), Charsets.UTF_8))

    @Synchronized fun save(project: JSONObject): String {
        require(project.getString("name").trim().length in 1..64) { "Use a project name of 1–64 characters." }
        checkFiles(project.getJSONObject("files"))
        val id = project.optString("id").ifBlank { UUID.randomUUID().toString() }
        record(id).replace(project.put("id", id).toString())
        return id
    }

    @Synchronized fun delete(id: String) = record(id).delete()

    fun export(id: String, stream: OutputStream) {
        val files = read(id).getJSONObject("files")
        checkFiles(files)
        ZipOutputStream(stream.buffered()).use { zip ->
            for (name in files.keys()) {
                zip.putNextEntry(ZipEntry(name))
                zip.write(bytes(files.get(name)))
                zip.closeEntry()
            }
        }
    }

    // Both import paths create a new project only after all streams have passed the limits.
    private class Import {
        private val files = JSONObject()
        private val buffer = ByteArray(16384)
        private var total = 0

        fun add(name: String, input: InputStream) {
            require(validPath(name) && !files.has(name)) { "Unsafe or duplicate path: $name" }
            require(files.length() < MAX_FILES) { "More than 400 files." }
            val out = ByteArrayOutputStream()
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                total += count
                require(total <= MAX_BYTES) { "Import exceeds 8 MiB." }
                out.write(buffer, 0, count)
            }
            val data = out.toByteArray()
            val text = data.toString(Charsets.UTF_8)
            if ('\u0000' !in text && data.contentEquals(text.toByteArray())) files.put(name, text)
            else files.put(name, JSONObject().put("base64", Base64.encodeToString(data, Base64.NO_WRAP)))
        }

        fun project(title: String) = JSONObject()
            .put("name", title.trim().take(64).ifEmpty { "Imported project" }).put("files", files).put("imported", true)
    }

    fun importFolder(resolver: ContentResolver, tree: Uri): String {
        val snapshot = Import()
        val rootId = DocumentsContract.getTreeDocumentId(tree)
        val rootUri = DocumentsContract.buildDocumentUriUsingTree(tree, rootId)
        val title = resolver.query(rootUri, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "Imported project"
        val seen = mutableSetOf<String>()
        var count = 0
        fun visit(id: String, prefix: String) {
            require(seen.add(id) && prefix.count { it == '/' } <= 32) { "Repeated or deeply nested folder." }
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, id)
            val columns = arrayOf(Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE)
            val cursor = requireNotNull(resolver.query(children, columns, null, null, null)) { "Cannot read folder." }
            cursor.use {
                require(!it.extras.getBoolean(DocumentsContract.EXTRA_LOADING)) { "Folder still loading. Try again." }
                while (it.moveToNext()) {
                    require(++count <= 800) { "Too many folder entries." }
                    val child = it.getString(0)
                    val leaf = it.getString(1)
                    val path = prefix + leaf
                    require('/' !in leaf && validPath(path)) { "Unsafe folder entry." }
                    if (it.getString(2) == Document.MIME_TYPE_DIR) visit(child, "$path/")
                    else {
                        val uri = DocumentsContract.buildDocumentUriUsingTree(tree, child)
                        requireNotNull(resolver.openInputStream(uri)).use { stream -> snapshot.add(path, stream) }
                    }
                }
            }
        }
        visit(rootId, "")
        return save(snapshot.project(title))
    }

    // Archive names are virtual paths only. Never extract to the app filesystem.
    fun importZip(input: InputStream, title: String): String {
        val snapshot = Import()
        var entries = 0
        ZipInputStream(input.buffered()).use { zip ->
            while (true) {
                val item = zip.nextEntry ?: break
                require(++entries <= 800) { "Too many ZIP entries." }
                val name = item.name.removePrefix("./")
                if (item.isDirectory) {
                    require(zip.read() == -1) { "Invalid directory entry." }
                    continue
                }
                snapshot.add(name, zip)
            }
        }
        return save(snapshot.project(title))
    }
}
