package com.colibry.browser

import android.app.KeyguardManager
import android.content.ContentProvider
import android.content.ContentValues
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import com.colibry.browser.granite.PageReader
import java.security.MessageDigest
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

internal const val AGENT = "com.colibry.agent"

// Keep query strings in Browser. Only a public listing number may cross as a query.
internal data class Citation(val url: String, val key: String)
internal fun citation(raw: String): Citation? {
    if (raw.length > 1200 || !raw.startsWith("https://")) return null
    val uri = Uri.parse(raw)
    if (uri.userInfo != null || uri.port !in listOf(-1, 443) || uri.host?.contains('.') != true) return null
    val path = uri.encodedPath.orEmpty().trimEnd('/')
    if (Regex("(?i)(?:;jsessionid=|/(?:token|password-reset|magic-link|auth|oauth|session)/|eyJ[\\w-]+\\.)")
            .containsMatchIn(uri.path.orEmpty())) return null
    val mobile = uri.host in setOf("mobile.de", "m.mobile.de", "www.mobile.de", "suchen.mobile.de")
    val id = when {
        !mobile -> null
        path == "/fahrzeuge/details.html" -> uri.getQueryParameters("id").singleOrNull() ?: return null
        path.startsWith("/auto-inserat/") -> path.substringAfterLast('/').removeSuffix(".html")
        else -> null
    }
    if (id != null && !id.matches(Regex("[0-9]{5,20}"))) return null
    val url = raw.substringBefore('#')
    val identity = if (id == null) url else "mobile.de:$id"
    val key = MessageDigest.getInstance("SHA-256").digest(identity.toByteArray()).joinToString("") { "%02x".format(it) }
    val suffix = if (id != null && path == "/fahrzeuge/details.html") "?id=$id" else ""
    return Citation(url.substringBefore('?') + suffix, key)
}

/** Read-only IPC for existing regular tabs. Never creates a session or navigates. */
class OpenTabProvider : ContentProvider() {
    override fun onCreate() = true
    override fun call(method: String, arg: String?, extras: Bundle?): Bundle? {
        val app = context ?: return null
        if (callingPackage != AGENT || app.packageManager.checkSignatures(app.packageName, AGENT) !=
            PackageManager.SIGNATURE_MATCH || method !in setOf("match", "read") || arg?.length != 64 ||
            Looper.myLooper() == Looper.getMainLooper()) return null
        val lock = app.getSystemService(KeyguardManager::class.java)
        if (lock.isDeviceLocked) return null
        val done = CountDownLatch(1)
        var response: Bundle? = null
        Handler(Looper.getMainLooper()).post {
            val reader = PageReader.match(arg)
            if (reader == null || lock.isDeviceLocked) {
                done.countDown()
            } else if (method == "match") {
                response = Bundle().apply { putString("document", reader.document) }
                done.countDown()
            } else if (reader.document == extras?.getString("document")) {
                reader.readOpenTab(arg) { text ->
                    if (text != null) response = Bundle().apply { putString("text", text) }
                    done.countDown()
                }
            } else done.countDown()
        }
        return if (done.await(6, TimeUnit.SECONDS) && !lock.isDeviceLocked) response else null
    }
    override fun query(uri: Uri, projection: Array<out String>?, selection: String?,
                       selectionArgs: Array<out String>?, sortOrder: String?) = null
    override fun getType(uri: Uri) = null
    override fun insert(uri: Uri, values: ContentValues?) = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?) = 0
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?) = 0
}
