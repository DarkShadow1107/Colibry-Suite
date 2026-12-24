package com.colibry.coder

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

/** Grant one immutable site to a matching Colibry Browser. Never grant the project directory. */
internal class BrowserPreview(private val context: Context) {
    private val browser = "com.colibry.browser"
    private val component = ComponentName(browser, "$browser.CoderPreviewActivity")
    private val directory = File(context.cacheDir, "preview")
    private val archive = File(directory, "${UUID.randomUUID()}.zip")

    fun available(): Boolean = with(context.packageManager) {
        checkSignatures(context.packageName, browser) == PackageManager.SIGNATURE_MATCH &&
            resolveActivity(Intent().setComponent(component), 0) != null
    }

    fun clear() {
        if (archive.exists()) {
            context.revokeUriPermission(uri(), Intent.FLAG_GRANT_READ_URI_PERMISSION)
            archive.delete()
        }
    }

    private fun uri() = FileProvider.getUriForFile(context, "com.colibry.coder.preview", archive)

    private fun publicPath(name: String) = validPath(name) && name.split('/').none { it.startsWith('.') } &&
        !name.startsWith("_run/") && !name.startsWith("_tools/") &&
        name.substringAfterLast('.').lowercase() !in setOf("pem","key","sqlite","db","env","p12","pfx","jks","keystore",
            "c","cc","cpp","cxx","h","hpp","py","sql","cs","java","kt","dart","rs","go","ex","exs")

    // Direct web targets can skip creating a runner WebView entirely. Dependent
    // targets first run in Coder, which then passes the resulting public site.
    fun selectedTask(request: JSONObject): JSONObject {
        val name = request.optString("target")
        return if (name.isEmpty()) request else JSONObject(request.getJSONObject("files").getString(".colibry/project.json"))
            .getJSONObject("targets").getJSONObject(name)
    }

    fun webTask(request: JSONObject): JSONObject? = if (request.optBoolean("checkTypes")) null else
        selectedTask(request).takeIf {
            it.getString("entry").substringAfterLast('.').lowercase() in
                setOf("html", "htm", "css", "js", "mjs", "ts", "jsx", "tsx")
        }

    fun direct(request: JSONObject): Intent? {
        val task = webTask(request) ?: return null
        if (task.has("depends")) return null
        val files = request.getJSONObject("files")
        val path = task.getString("entry")
        val ext = path.substringAfterLast('.').lowercase()
        if (ext in listOf("html", "htm")) {
            val base = task.optString("root").ifEmpty { path.substringBeforeLast('/', "") }
                .trimEnd('/').let { if (it.isEmpty()) "" else "$it/" }
            if (!path.startsWith(base)) return null
            val snapshot = files.keys().asSequence().filter { it.startsWith(base) && publicPath(it.removePrefix(base)) }
                .associate { it.removePrefix(base) to bytes(files.get(it)) }
            return site(path.removePrefix(base), snapshot)
        }
        return component(path, task, files, request.optString("stdin"))
    }

    fun component(path: String, task: JSONObject, files: JSONObject, stdin: String): Intent? {
        val modules = JSONObject()
        for (file in files.keys()) {
            if (publicPath(file) && file.substringAfterLast('.').lowercase() in
                listOf("js","mjs","jsx","ts","tsx","css","json","svg","png","jpg","jpeg","webp","gif","woff","woff2")) {
                modules.put(file, files.get(file))
            }
        }
        if (!modules.has(path)) return null
        val ext = path.substringAfterLast('.').lowercase()
        val input = JSONObject().put("browserSession", true).put("files", modules).put("entry", path)
        if (ext != "css") input.put("stdin", task.optString("stdin", stdin))
            .put("controllers", task.optJSONArray("controllers"))
        val assets = context.assets
        return packageSite("_run/index.html") { zip ->
            zip.add("_run/input.json", input.toString().toByteArray())
            for (file in modules.keys()) {
                if (file.substringAfterLast('.').lowercase() in listOf("css","svg","png","jpg","jpeg","webp","gif","woff","woff2")) {
                    zip.add(file, bytes(modules.get(file)))
                }
            }
            for (file in listOf("index.html", "run.js", "web.js", "runtime.js")) {
                assets.open("runner/$file").use { zip.add("_run/$file", it.readBytes()) }
            }
            val scripts = mutableListOf<String>()
            if (ext != "css") scripts.add("typescript/lib/typescript.js")
            if (ext in listOf("jsx", "tsx")) scripts.addAll(listOf("react/umd/react.production.min.js",
                "react-dom/umd/react-dom.production.min.js"))
            if (path.endsWith(".controller.ts") || task.has("controllers")) scripts.addAll(listOf("reflect-metadata/Reflect.js", "common/constants.js",
                "common/utils/shared.utils.js", "common/enums/request-method.enum.js",
                "common/decorators/core/controller.decorator.js", "common/decorators/http/request-mapping.decorator.js"))
            for (script in scripts) {
                assets.open("tools/$script.asset").use { zip.add("_tools/$script", it.readBytes()) }
            }
        }
    }

    fun site(entry: String, files: Map<String, ByteArray>): Intent {
        require(publicPath(entry) && files.containsKey(entry))
        return packageSite(entry) { zip ->
            for ((path, data) in files) if (publicPath(path)) zip.add(path, data)
        }
    }

    private fun ZipOutputStream.add(path: String, data: ByteArray) {
        putNextEntry(ZipEntry(path))
        write(data)
        closeEntry()
    }

    private fun packageSite(entry: String, write: (ZipOutputStream) -> Unit): Intent {
        directory.mkdirs()
        ZipOutputStream(archive.outputStream().buffered()).use { it.setLevel(0); write(it) }
        return Intent("com.colibry.browser.CODER_PREVIEW").setComponent(component)
            .setDataAndType(uri(), "application/zip").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            .putExtra("entry", entry)
    }
}
