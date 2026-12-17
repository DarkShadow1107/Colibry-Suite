package com.colibry.files.wear

import android.content.Context
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.webkit.MimeTypeMap
import java.io.File
import java.util.Locale

/** Small drawing and formatting helpers shared by the browser views. */
object Ui {
    const val ACCENT = 0xFF00FFE0.toInt()
    const val PURPLE = 0xFF8A2BE2.toInt()
    const val PINK = 0xFFFF2E93.toInt()
    const val BLUE = 0xFF1E88E5.toInt()
    const val ORANGE = 0xFFFFA500.toInt()
    const val GOLD = 0xFFFFCC00.toInt()
    const val MUTED = 0x8AFFFFFF.toInt()

    data class Badge(val label: String, val color: Int)

    data class WatchTheme(
        val id: String,
        val name: String,
        val background: Int,
        val primary: Int,
        val secondary: Int,
        val tertiary: Int,
    )

    /** The five suite themes, kept tiny for the watch UI. */
    val WATCH_THEMES = listOf(
        WatchTheme("midnight", "Midnight", 0xFF0F071D.toInt(), 0xFF8A2BE2.toInt(), 0xFF00FFE0.toInt(), 0xFFFF2E93.toInt()),
        WatchTheme("emerald", "Emerald", 0xFF041812.toInt(), 0xFF00A86B.toInt(), 0xFF00FF88.toInt(), 0xFF80FF00.toInt()),
        WatchTheme("solar", "Solar", 0xFF1B0700.toInt(), 0xFFD43F00.toInt(), 0xFFFFA500.toInt(), 0xFFFFCC00.toInt()),
        WatchTheme("cyberpunk", "Cyberpunk", 0xFF120216.toInt(), 0xFFFF007F.toInt(), 0xFF00FFE0.toInt(), 0xFFFFFF00.toInt()),
        WatchTheme("nothing", "Nothing", 0xFF000000.toInt(), 0xFFFF0000.toInt(), 0xFFFFFFFF.toInt(), 0xFFFF3333.toInt()),
    )

    fun dp(context: Context, value: Int): Int =
        (value * context.resources.displayMetrics.density).toInt()

    fun rounded(fill: Int, radius: Float, stroke: Int? = null): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = radius
            setColor(fill)
            if (stroke != null) setStroke(1, stroke)
        }

    fun badgeFor(file: File): Badge {
        if (file.isDirectory) return Badge("DIR", ACCENT)
        return when (file.extension.lowercase(Locale.US)) {
            "apk" -> Badge("APK", PURPLE)
            "jpg", "jpeg", "png", "gif", "webp", "heic" -> Badge("IMG", PINK)
            "mp3", "wav", "ogg", "flac", "m4a" -> Badge("AUD", ORANGE)
            "mp4", "mkv", "webm", "mov" -> Badge("VID", 0xFFFF007F.toInt())
            "pdf", "txt", "md", "json", "xml", "csv" -> Badge("DOC", BLUE)
            "zip", "tar", "gz", "7z", "rar" -> Badge("ARC", GOLD)
            else -> Badge("FILE", MUTED)
        }
    }

    fun formatSize(bytes: Long): String {
        if (bytes < 1024) return "$bytes B"
        val kb = bytes / 1024.0
        if (kb < 1024) return String.format(Locale.US, "%.0f KB", kb)
        val mb = kb / 1024.0
        if (mb < 1024) return String.format(Locale.US, "%.1f MB", mb)
        return String.format(Locale.US, "%.1f GB", mb / 1024.0)
    }

    fun mimeOf(file: File): String {
        val extension = file.extension.lowercase(Locale.US)
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension)
            ?: "application/octet-stream"
    }

    fun alpha(color: Int, alpha: Int): Int = (color and 0x00FFFFFF) or (alpha shl 24)
}
