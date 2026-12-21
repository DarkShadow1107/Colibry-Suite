package com.colibry.phone

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Shader
import android.net.Uri
import android.provider.ContactsContract.PhoneLookup
import java.io.ByteArrayOutputStream

/** Resolve only the requested number, off the Telecom/main thread. */
data class CallerInfo(val name: String?, val icon: Bitmap? = null, val photo: ByteArray? = null) {
    companion object {
        fun lookup(context: Context, number: String): CallerInfo? {
            if (number.none(Char::isDigit) ||
                context.checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED
            ) return null
            val resolver = context.contentResolver
            val uri = Uri.withAppendedPath(PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number))
            val columns = arrayOf(PhoneLookup.DISPLAY_NAME, PhoneLookup.PHOTO_URI, PhoneLookup.PHOTO_THUMBNAIL_URI)
            val (name, image) = runCatching {
                resolver.query(uri, columns, null, null, null)?.use { cursor ->
                    if (!cursor.moveToFirst()) return null
                    cursor.getString(0) to (cursor.getString(1) ?: cursor.getString(2))
                }
            }.getOrNull() ?: return null
            if (image == null) return CallerInfo(name)
            return runCatching {
                val source = Uri.parse(image)
                val options = BitmapFactory.Options().apply { inJustDecodeBounds = true; inSampleSize = 1 }
                resolver.openInputStream(source)?.use { BitmapFactory.decodeStream(it, null, options) }
                while (maxOf(options.outWidth, options.outHeight) / options.inSampleSize > 640) {
                    options.inSampleSize *= 2
                }
                options.inJustDecodeBounds = false
                val bitmap = resolver.openInputStream(source)?.use { BitmapFactory.decodeStream(it, null, options) }
                    ?: return CallerInfo(name)
                val size = minOf(bitmap.width, bitmap.height)
                val square = Bitmap.createBitmap(bitmap, (bitmap.width-size)/2, (bitmap.height-size)/2, size, size)
                val scaled = Bitmap.createScaledBitmap(square, 128, 128, true)
                val icon = Bitmap.createBitmap(128, 128, Bitmap.Config.ARGB_8888)
                Canvas(icon).apply {
                    val paint = Paint(Paint.ANTI_ALIAS_FLAG)
                    paint.shader = BitmapShader(scaled, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
                    drawCircle(64f, 64f, 64f, paint)
                }
                val bytes = ByteArrayOutputStream().use {
                    square.compress(Bitmap.CompressFormat.JPEG, 90, it)
                    it.toByteArray()
                }
                CallerInfo(name, icon, bytes)
            }.getOrElse { CallerInfo(name) }
        }
    }
}
