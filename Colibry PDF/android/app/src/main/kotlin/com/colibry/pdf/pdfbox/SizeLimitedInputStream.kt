package com.colibry.pdf.pdfbox

import java.io.FilterInputStream
import java.io.InputStream

internal class SizeLimitedInputStream(
    input: InputStream,
    private val maxBytes: Long,
) : FilterInputStream(input) {
    private var consumed = 0L

    override fun read(): Int {
        if (consumed >= maxBytes + 1L) {
            throw java.io.IOException("Input exceeds the configured size limit")
        }
        val value = super.read()
        if (value >= 0) consumed++
        if (consumed > maxBytes) {
            throw java.io.IOException("Input exceeds the configured size limit")
        }
        return value
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (consumed >= maxBytes + 1L) {
            throw java.io.IOException("Input exceeds the configured size limit")
        }
        val allowed = minOf(length.toLong(), maxBytes + 1L - consumed).toInt()
        val count = super.read(buffer, offset, allowed)
        if (count > 0) consumed += count
        if (consumed > maxBytes) {
            throw java.io.IOException("Input exceeds the configured size limit")
        }
        return count
    }
}
