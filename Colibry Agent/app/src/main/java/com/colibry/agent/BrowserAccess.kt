package com.colibry.agent

import android.app.KeyguardManager
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal const val BROWSER = "com.colibry.browser"

internal fun Context.configuredTools(): Set<String> {
    val saved = prefs.getStringSet("tools", null)?.toSet() ?: return Tools.defaults
    val linked = if (!prefs.contains("linkConfigured") && ("web" in saved || "research" in saved))
        saved + "link" else saved
    return if (!prefs.contains("browserConfigured") && "link" in linked) linked + "browser" else linked
}

internal fun Context.browserAllowed() = !getSystemService(KeyguardManager::class.java).isDeviceLocked &&
    configuredTools().containsAll(listOf("browser", "link")) &&
    packageManager.checkSignatures(packageName, BROWSER) == PackageManager.SIGNATURE_MATCH

/** A match only returns an opaque document ID. A separate, approved call can read it. */
internal suspend fun Context.openTab(key: String, document: String? = null): String? = withContext(Dispatchers.IO) {
    val endpoint = Uri.parse("content://com.colibry.browser.openpage")
    try {
        if (!browserAllowed() || packageManager.resolveContentProvider(endpoint.authority!!, 0)?.packageName != BROWSER)
            return@withContext null
        val extras = document?.let { Bundle().apply { putString("document", it) } }
        val response = contentResolver.call(endpoint, if (document == null) "match" else "read", key, extras)
        if (browserAllowed()) response?.getString(if (document == null) "document" else "text") else null
    } catch (_: RuntimeException) {
        null
    }
}
