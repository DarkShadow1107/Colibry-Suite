package com.colibry.pdf.pdfbox

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.rendering.ImageType
import com.tom_roush.pdfbox.rendering.PDFRenderer
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Renders small first-page images for the start screen without creating a
 * platform view or loading a full-size page into Flutter.
 */
object PdfThumbnailRenderer {
    private const val MAX_RENDER_DIMENSION = 640f
    private const val MAX_RENDER_PIXELS = 1_000_000L
    private const val MAX_DOCUMENT_BYTES = 128L * 1024L * 1024L
    private const val MAX_THUMBNAIL_BYTES = 1024 * 1024

    fun render(context: Context, source: String, maxDimension: Int): ByteArray {
        PDFBoxResourceLoader.init(context.applicationContext)
        val document = openDocument(context, source)
        try {
            if (document.numberOfPages == 0) {
                throw IllegalStateException("The PDF has no pages")
            }

            val page = document.getPage(0)
            val box = page.cropBox
            val pageWidth = box.width.toDouble().coerceAtLeast(1.0)
            val pageHeight = box.height.toDouble().coerceAtLeast(1.0)
            val longestSide = maxOf(pageWidth, pageHeight)
            val target = maxDimension.coerceIn(96, 320).toDouble()
            val requestedScale = (target / longestSide).toFloat()
            val maxDimensionScale =
                MAX_RENDER_DIMENSION.toDouble() / longestSide
            val maxPixelScale =
                sqrt(MAX_RENDER_PIXELS.toDouble() / (pageWidth * pageHeight))
            val scale = min(
                requestedScale.toDouble(),
                min(maxDimensionScale, maxPixelScale),
            ).toFloat().coerceAtLeast(0.001f)

            var bitmap: Bitmap? = null
            try {
                bitmap = PDFRenderer(document).renderImage(0, scale, ImageType.RGB)
                val output = ByteArrayOutputStream()
                if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 78, output)) {
                    throw IllegalStateException("Could not encode page preview")
                }
                if (output.size() > MAX_THUMBNAIL_BYTES) {
                    throw IllegalStateException("Page preview is too large")
                }
                return output.toByteArray()
            } finally {
                bitmap?.recycle()
            }
        } finally {
            document.close()
        }
    }

    private fun openDocument(context: Context, source: String): PDDocument {
        val uri = runCatching { Uri.parse(source) }.getOrNull()
        if (uri?.scheme == "content") {
            val length = runCatching {
                context.contentResolver.openAssetFileDescriptor(uri, "r")?.use { it.length }
            }.getOrNull()
            if (length != null && length > MAX_DOCUMENT_BYTES) {
                throw IllegalStateException("PDF exceeds the 128 MB limit")
            }
            val input = context.contentResolver.openInputStream(uri)
                ?: throw IllegalStateException("Could not read document URI")
            return input.use {
                PDDocument.load(SizeLimitedInputStream(it, MAX_DOCUMENT_BYTES))
            }
        }

        val file = if (uri?.scheme == "file") {
            File(uri.path ?: source)
        } else {
            File(source)
        }
        if (!file.exists() || !file.isFile) {
            throw IllegalStateException("File does not exist: $source")
        }
        if (file.length() > MAX_DOCUMENT_BYTES) {
            throw IllegalStateException("PDF exceeds the 128 MB limit")
        }
        return PDDocument.load(file)
    }
}
