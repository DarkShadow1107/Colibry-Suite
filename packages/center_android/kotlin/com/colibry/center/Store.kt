package com.colibry.center

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.FeatureInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.net.URL
import java.security.KeyFactory
import java.security.MessageDigest
import java.security.Signature
import java.security.spec.X509EncodedKeySpec
import javax.net.ssl.HttpsURLConnection

private fun JSONArray.objects() = List(length()) { getJSONObject(it) }
private fun ByteArray.sha256() = MessageDigest.getInstance("SHA-256").digest(this)
    .joinToString("") { "%02x".format(it) }
private fun PackageInfo.code() = if (Build.VERSION.SDK_INT >= 28) longVersionCode else versionCode.toLong()

internal class Store(private val context: Context) {
    companion object {
        private val checkLock = Any()
    }

    val prefs = context.getSharedPreferences("center", Context.MODE_PRIVATE)
    private val pm = context.packageManager
    private val watch = context.packageName == "com.colibry.center.wear"
    private val target = if (watch) "wear" else "phone"
    private val abi = if (watch) "armeabi-v7a" else "arm64-v8a"
    private fun asset(name: String) = context.assets.open(name).bufferedReader().use { it.readText().trim() }
    private val suite = JSONObject(asset("suite.json"))
    val repository = suite.getString("repository")
    private val apps = suite.getJSONArray("apps").objects().associateBy { it.getString("Package") }
    private val directory = File(context.cacheDir, "updates")
    private val publicKey = KeyFactory.getInstance("RSA").generatePublic(
        X509EncodedKeySpec(Base64.decode(asset("catalog-public.txt"), Base64.DEFAULT))
    )

    fun requireApp(id: String) = requireNotNull(apps[id]) { "Unknown app" }

    private fun catalog(raw: String): JSONObject {
        val envelope = JSONObject(raw)
        val bytes = Base64.decode(envelope.getString("payload"), Base64.DEFAULT)
        val verifier = Signature.getInstance("SHA256withRSA")
        verifier.initVerify(publicKey)
        verifier.update(bytes)
        check(verifier.verify(Base64.decode(envelope.getString("signature"), Base64.DEFAULT))) {
            "Invalid catalog signature"
        }
        val data = JSONObject(String(bytes, Charsets.UTF_8))
        val revision = data.getLong("revision")
        check(data.getInt("schema") == 1 && data.getString("channel") == "Beta" && revision > 0)
        val selected = JSONArray()
        val seen = mutableSetOf<String>()
        for (entry in data.getJSONArray(if (watch) "wearApps" else "apps").objects()) {
            val id = entry.getString("packageName")
            // Older cached catalogs also list watch-only packages.
            if (id !in apps) continue
            check(entry.getString("target") == target)
            check(seen.add(id))
            val tag = entry.getString("tag")
            check(tag.matches(Regex("beta-[1-9][0-9]*")) && tag.substring(5).toLong() <= revision)
            check(entry.getString("asset").matches(Regex("Colibry-[A-Za-z0-9-]+-$abi\\.apk")))
            check(entry.getString("abi") == abi)
            check(entry.getLong("sizeBytes") in 1..2147483647L)
            check(entry.getString("sha256").matches(Regex("[a-f0-9]{64}")))
            check(entry.getLong("versionCode") > 0 && entry.getInt("minSdk") > 0)
            entry.getString("versionName")
            selected.put(entry)
        }
        return data.put("apps", selected)
    }

    private fun entries(): Map<String, JSONObject> {
        val raw = prefs.getString("catalog", null) ?: return emptyMap()
        return catalog(raw).getJSONArray("apps").objects().associateBy { it.getString("packageName") }
    }

    private fun <T> request(address: String, read: (InputStream) -> T): T {
        var url = URL(address)
        repeat(6) {
            val host = url.host.lowercase()
            check(url.protocol == "https" && url.userInfo == null && url.port in listOf(-1, 443) &&
                (host == "api.github.com" || host == "github.com" || host.endsWith(".githubusercontent.com")))
            val connection = url.openConnection() as HttpsURLConnection
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 15000
                connection.readTimeout = 30000
                connection.setRequestProperty("User-Agent", "Colibry-Center")
                when (val status = connection.responseCode) {
                    200 -> return connection.inputStream.use(read)
                    301, 302, 303, 307, 308 -> url = URL(url, connection.getHeaderField("Location"))
                    403, 429 -> throw IOException("GitHub request limit reached. Try again later.")
                    else -> throw IOException("GitHub returned HTTP $status")
                }
            } finally {
                connection.disconnect()
            }
        }
        error("Too many redirects")
    }

    private fun text(url: String, limit: Int) = request(url) { input ->
        val out = ByteArrayOutputStream()
        val buf = ByteArray(16384)
        while (true) {
            val n = input.read(buf)
            if (n < 0) break
            check(out.size() + n <= limit) { "Unexpected response size" }
            out.write(buf, 0, n)
        }
        out.toString("UTF-8")
    }

    fun refresh() = synchronized(checkLock) {
        val started = System.currentTimeMillis()
        val previous = prefs.getLong("revision", 0)
        prefs.edit().putLong("attempt", started).apply()
        try {
            // /latest skips prereleases. Only numbered, published betas are valid.
            val releases = JSONArray(text("https://api.github.com/repos/$repository/releases?per_page=10", 4000000))
            val newest = releases.objects().filter { it.getBoolean("prerelease") && !it.getBoolean("draft") }
                .map { it.getString("tag_name") }.filter { it.matches(Regex("beta-[1-9][0-9]*")) }
                .maxOfOrNull { it.substring(5).toLong() } ?: 0L
            check(newest >= previous) { "Latest beta unavailable. Keeping the last verified catalog." }
            val edit = prefs.edit()
            if (newest > 0) {
                val raw = text("https://github.com/$repository/releases/download/beta-$newest/colibry-catalog.json", 1000000)
                val data = catalog(raw)
                check(data.getLong("revision") == newest) { "Catalog revision mismatch" }
                edit.putString("catalog", raw).putLong("revision", newest)
            }
            edit.putLong("checked", started).remove("error").apply()
        } catch (e: Exception) {
            prefs.edit().putString("error", e.message ?: "Check failed").apply()
            throw e
        }
    }

    @Suppress("DEPRECATION")
    private fun trusted(info: PackageInfo) =
        info.signatures?.singleOrNull()?.toByteArray()?.sha256() == suite.getString("signerSha256")

    @Suppress("DEPRECATION")
    private fun installed(id: String): PackageInfo? = try {
        pm.getPackageInfo(id, PackageManager.GET_SIGNATURES)
    } catch (_: PackageManager.NameNotFoundException) { null }

    private fun incompatibility(item: JSONObject?, local: PackageInfo?): String? = when {
        local != null && !trusted(local) -> "Installed app uses a different signing certificate."
        watch != pm.hasSystemFeature(PackageManager.FEATURE_WATCH) -> "Wrong device type for this Center"
        abi !in Build.SUPPORTED_ABIS -> "Requires $abi"
        item != null && Build.VERSION.SDK_INT < item.getInt("minSdk") -> "Requires Android API ${item.getInt("minSdk")}"
        else -> null
    }

    private fun file(entry: JSONObject) = File(directory, "${entry.getString("sha256")}.apk")

    // The catalog can advance while Android is installing. Remember the exact
    // verified download, even if an update to Center itself kills the process.
    fun removeInstalledDownload(id: String) = removeInstalledDownload(id, installed(id))

    private fun removeInstalledDownload(id: String, local: PackageInfo?) {
        val key = "install.$id"
        val pending = prefs.getString(key, null) ?: return
        val code = pending.substringBefore(':').toLongOrNull() ?: return
        val hash = pending.substringAfter(':')
        if (!hash.matches(Regex("[a-f0-9]{64}"))) return
        if (local == null || local.code() < code || !trusted(local)) return
        val apk = File(directory, "$hash.apk")
        if (!apk.exists() || apk.delete()) prefs.edit().remove(key).apply()
    }

    fun snapshot(): Map<String, Any?> {
        val available = entries()
        val rows = apps.map { (id, app) ->
            val local = installed(id)
            val item = available[id]
            val code = local?.code() ?: 0L
            val blocked = incompatibility(item, local)
            val newer = item != null && item.getLong("versionCode") > code && blocked == null
            removeInstalledDownload(id, local)
            if (item != null && code >= item.getLong("versionCode") && blocked == null) file(item).delete()
            mapOf(
                "id" to id, "number" to app.getInt("Num"), "name" to app.getString("Name").replace("-", " "),
                "description" to app.getString("Description"), "installed" to local?.versionName,
                "code" to code, "version" to item?.getString("versionName"),
                "availableCode" to item?.getLong("versionCode"), "notes" to item?.optString("notes"),
                "tag" to item?.getString("tag"), "size" to item?.getLong("sizeBytes"),
                "min" to item?.getInt("minSdk"), "blocked" to blocked, "newer" to newer,
                "ready" to (newer && item != null && file(item).let {
                    it.isFile && it.length() == item.getLong("sizeBytes")
                })
            )
        }
        return mapOf(
            "apps" to rows, "daily" to prefs.getBoolean("daily", true),
            "wifi" to prefs.getBoolean("wifi", false), "checked" to prefs.getLong("checked", 0),
            "error" to prefs.getString("error", null), "revision" to prefs.getLong("revision", 0)
        )
    }

    private fun candidate(id: String, code: Long): JSONObject {
        requireApp(id)
        val entry = checkNotNull(entries()[id]) { "Check for updates first" }
        val local = installed(id)
        val reason = incompatibility(entry, local)
        check(reason == null) { reason.orEmpty() }
        check(entry.getLong("versionCode") == code && code > (local?.code() ?: 0)) {
            "Version changed. Refresh and try again."
        }
        return entry
    }

    @Suppress("DEPRECATION")
    private fun verify(id: String, entry: JSONObject, apk: File) {
        check(apk.isFile && apk.length() == entry.getLong("sizeBytes")) { "Download incomplete" }
        val hash = MessageDigest.getInstance("SHA-256")
        apk.inputStream().use { input ->
            val buffer = ByteArray(65536)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                hash.update(buffer, 0, n)
            }
        }
        check(hash.digest().joinToString("") { "%02x".format(it) } == entry.getString("sha256")) { "APK checksum mismatch" }
        val info = checkNotNull(pm.getPackageArchiveInfo(apk.path,
            PackageManager.GET_SIGNATURES or PackageManager.GET_CONFIGURATIONS)) { "Invalid APK" }
        // Watch and its phone companion share an ID and certificate.
        val requiresWatch = info.reqFeatures?.any {
            it.name == PackageManager.FEATURE_WATCH && (it.flags and FeatureInfo.FLAG_REQUIRED) != 0
        } == true
        check(requiresWatch == watch) { "APK is for a different device type" }
        check(info.packageName == id && trusted(info) && info.code() == entry.getLong("versionCode") &&
            info.versionName == entry.getString("versionName") && info.applicationInfo?.minSdkVersion == entry.getInt("minSdk")) {
            "APK identity or signing certificate mismatch"
        }
    }

    fun download(id: String, code: Long, progress: (Long) -> Unit) {
        val item = candidate(id, code)
        if (prefs.getBoolean("wifi", false)) {
            val cm = context.getSystemService(ConnectivityManager::class.java)
            check(cm.getNetworkCapabilities(cm.activeNetwork)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true) {
                "Connect to Wi-Fi or change download settings."
            }
        }
        val size = item.getLong("sizeBytes")
        directory.mkdirs()
        check(directory.usableSpace > size + 8_388_608) { "Not enough storage" }
        val temp = File.createTempFile("download-", ".apk", directory)
        try {
            request("https://github.com/$repository/releases/download/${item.getString("tag")}/${item.getString("asset")}") { input ->
                temp.outputStream().use { out ->
                    val buffer = ByteArray(65536)
                    var total = 0L
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        total += n
                        check(total <= size) { "Unexpected download size" }
                        out.write(buffer, 0, n)
                        progress(total)
                    }
                }
            }
            verify(id, item, temp)
            progress(size)
            val current = candidate(id, code)
            check(file(current) == file(item)) { "Update changed. Please retry." }
            check(temp.renameTo(file(item))) { "Cannot save download" }
        } finally { temp.delete() }
    }

    fun verifiedFile(id: String, code: Long): File {
        val item = candidate(id, code)
        val apk = file(item)
        try { verify(id, item, apk) } catch (e: Exception) {
            apk.delete()
            throw e
        }
        candidate(id, code)
        check(prefs.edit().putString("install.$id", "$code:${item.getString("sha256")}").commit()) {
            "Could not record pending install"
        }
        return apk
    }

    fun clear() { directory.listFiles()?.forEach { it.delete() } }
}

class CenterReplacedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        val pending = goAsync()
        Thread {
            try {
                val store = Store(context.applicationContext)
                store.removeInstalledDownload(context.packageName)
                // The first upgrade from an older client has no pending-install record.
                store.snapshot()
            }
            finally { pending.finish() }
        }.start()
    }
}
