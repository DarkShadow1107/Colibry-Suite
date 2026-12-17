package com.colibry.converter

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.SystemClock
import android.util.Log
import java.io.File
import java.nio.ByteBuffer

/**
 * Transcodes an audio track to AAC in an MP4 container using Android's
 * MediaExtractor, MediaCodec and MediaMuxer APIs.
 *
 * The function is synchronous and must not be called on the main thread.
 */
object MediaCodecAacEncoder {

    private const val TAG = "MediaCodecAAC"
    private const val ENCODER_MIME = "audio/mp4a-latm"
    private const val DEFAULT_SAMPLE_RATE = 44_100
    private const val DEFAULT_CHANNEL_COUNT = 2
    private const val TIMEOUT_US = 10_000L
    private const val MAX_INPUT_SIZE = 128 * 1024
    private const val PROGRESS_REPORT_INTERVAL_US = 250_000L
    private const val NO_PROGRESS_TIMEOUT_MS = 90_000L
    private const val HARD_TIMEOUT_MS = 10 * 60 * 1000L

    private data class PendingPcm(
        val data: ByteArray,
        var offset: Int,
        var presentationTimeUs: Long,
        val flags: Int,
    )

    fun transcodeToAac(
        inputPath: String,
        outputPath: String,
        bitrate: Int,
        onProgress: ((Double) -> Unit)? = null,
        isCancelled: (() -> Boolean)? = null,
    ) {
        val src = File(inputPath)
        if (!src.isFile) {
            throw IllegalArgumentException("Input file does not exist: " + inputPath)
        }
        val dst = File(outputPath)
        dst.parentFile?.mkdirs()
        if (dst.exists() && !dst.delete()) {
            throw IllegalStateException("Unable to replace output file: " + outputPath)
        }

        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        var muxer: MediaMuxer? = null
        var muxerStarted = false

        try {
            extractor.setDataSource(src.absolutePath)
            val audioTrackIndex = selectAudioTrack(extractor)
                ?: throw IllegalStateException("No audio track found in " + inputPath)
            extractor.selectTrack(audioTrackIndex)

            val inputFormat = extractor.getTrackFormat(audioTrackIndex)
            val inputMime = inputFormat.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalStateException("Input track has no mime type")
            val inputSampleRate = intValue(
                inputFormat,
                MediaFormat.KEY_SAMPLE_RATE,
                DEFAULT_SAMPLE_RATE,
            ).coerceIn(8_000, 192_000)
            val inputChannelCount = intValue(
                inputFormat,
                MediaFormat.KEY_CHANNEL_COUNT,
                DEFAULT_CHANNEL_COUNT,
            ).coerceIn(1, 6)

            Log.i(
                TAG,
                "transcodeToAac input=" + inputPath +
                    " mime=" + inputMime +
                    " sr=" + inputSampleRate +
                    " ch=" + inputChannelCount +
                    " bitrate=" + bitrate,
            )

            // Keep the extractor-provided CSD and codec-specific keys. Creating
            // a reduced format loses decoder initialization data for some AAC
            // and Opus files.
            decoder = MediaCodec.createDecoderByType(inputMime)
            decoder.configure(inputFormat, null, null, 0)
            decoder.start()

            val encoderSampleRate = inputSampleRate
            val encoderChannelCount = inputChannelCount
            encoder = MediaCodec.createEncoderByType(ENCODER_MIME)
            val encoderFormat = MediaFormat.createAudioFormat(
                ENCODER_MIME,
                encoderSampleRate,
                encoderChannelCount,
            )
            encoderFormat.setInteger(
                MediaFormat.KEY_AAC_PROFILE,
                MediaCodecInfo.CodecProfileLevel.AACObjectLC,
            )
            encoderFormat.setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            encoderFormat.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, MAX_INPUT_SIZE)
            encoder.configure(
                encoderFormat,
                null,
                null,
                MediaCodec.CONFIGURE_FLAG_ENCODE,
            )
            encoder.start()

            muxer = MediaMuxer(
                dst.absolutePath,
                MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4,
            )
            var muxerTrackIndex = -1
            var inputDone = false
            var decoderDone = false
            var encoderInputEosQueued = false
            var encoderDone = false
            var pendingPcm: PendingPcm? = null
            var lastPcmPtsUs = 0L

            val decoderInfo = MediaCodec.BufferInfo()
            val encoderInfo = MediaCodec.BufferInfo()
            val durationUs = longValue(inputFormat, MediaFormat.KEY_DURATION, 0L)
                .coerceAtLeast(0L)
            val totalSize = src.length().coerceAtLeast(1L)
            var bytesRead = 0L
            var lastProgressPtsUs = 0L
            var lastReportedProgress = -1.0

            fun reportProgress(progress: Double) {
                val value = progress.coerceIn(0.0, 1.0)
                if (value - lastReportedProgress < 0.01 && value < 1.0) return
                lastReportedProgress = value
                onProgress?.invoke(value)
            }

            val startedAt = SystemClock.elapsedRealtime()
            var lastActivityAt = startedAt

            while (!encoderDone) {
                if (Thread.currentThread().isInterrupted || isCancelled?.invoke() == true) {
                    throw InterruptedException("MediaCodec conversion cancelled")
                }
                var didWork = false

                if (!inputDone) {
                    val inputIndex = decoder.dequeueInputBuffer(TIMEOUT_US)
                    if (inputIndex >= 0) {
                        val inputBuffer = decoder.getInputBuffer(inputIndex)
                            ?: throw IllegalStateException(
                                "decoder input buffer was null",
                            )
                        inputBuffer.clear()
                        val sampleSize = extractor.readSampleData(inputBuffer, 0)
                        if (sampleSize < 0) {
                            decoder.queueInputBuffer(
                                inputIndex,
                                0,
                                0,
                                0,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                            )
                            inputDone = true
                        } else {
                            if (sampleSize > inputBuffer.capacity()) {
                                throw IllegalStateException(
                                    "Audio sample exceeds decoder input buffer",
                                )
                            }
                            val pts = extractor.sampleTime.coerceAtLeast(0L)
                            decoder.queueInputBuffer(inputIndex, 0, sampleSize, pts, 0)
                            bytesRead += sampleSize.toLong()
                            if (durationUs > 0L) {
                                val progress =
                                    (pts.toDouble() / durationUs).coerceIn(0.0, 0.99)
                                if (pts - lastProgressPtsUs >= PROGRESS_REPORT_INTERVAL_US) {
                                    lastProgressPtsUs = pts
                                    reportProgress(progress)
                                }
                            } else {
                                reportProgress(
                                    (bytesRead.toDouble() / totalSize).coerceIn(0.0, 0.99),
                                )
                            }
                            extractor.advance()
                        }
                        didWork = true
                    }
                }

                // Copy decoder output before releasing it. The pending buffer
                // lets the encoder apply backpressure instead of dropping PCM
                // when all encoder input buffers are busy.
                if (pendingPcm == null && !decoderDone) {
                    val outputIndex = decoder.dequeueOutputBuffer(decoderInfo, TIMEOUT_US)
                    when {
                        outputIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> Unit
                        outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            Log.i(TAG, "decoder output format changed: " + decoder.outputFormat)
                            didWork = true
                        }
                        outputIndex >= 0 -> {
                            val flags = decoderInfo.flags
                            val size = decoderInfo.size
                            if (size > 0) {
                                val outputBuffer = decoder.getOutputBuffer(outputIndex)
                                    ?: throw IllegalStateException(
                                        "decoder output buffer was null",
                                    )
                                val data = ByteArray(size)
                                outputBuffer.position(decoderInfo.offset)
                                outputBuffer.limit(decoderInfo.offset + size)
                                outputBuffer.get(data)
                                pendingPcm = PendingPcm(
                                    data = data,
                                    offset = 0,
                                    presentationTimeUs =
                                        decoderInfo.presentationTimeUs.coerceAtLeast(0L),
                                    flags = flags,
                                )
                                lastPcmPtsUs = decoderInfo.presentationTimeUs
                            }
                            decoder.releaseOutputBuffer(outputIndex, false)
                            if ((flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                decoderDone = true
                            }
                            didWork = true
                        }
                    }
                }

                val pcm = pendingPcm
                if (pcm != null) {
                    val encoderInputIndex = encoder.dequeueInputBuffer(TIMEOUT_US)
                    if (encoderInputIndex >= 0) {
                        val encoderInput = encoder.getInputBuffer(encoderInputIndex)
                            ?: throw IllegalStateException(
                                "encoder input buffer was null",
                            )
                        encoderInput.clear()
                        val remaining = pcm.data.size - pcm.offset
                        val available = encoderInput.remaining()
                        if (remaining <= 0 || available <= 0) {
                            throw IllegalStateException("Invalid pending PCM buffer")
                        }
                        val bytesPerFrame = (encoderChannelCount * 2).coerceAtLeast(1)
                        var chunkSize = minOf(remaining, available)
                        if (chunkSize < remaining) {
                            chunkSize -= chunkSize % bytesPerFrame
                        }
                        if (chunkSize <= 0) {
                            throw IllegalStateException(
                                "Encoder input buffer is too small for one PCM frame",
                            )
                        }
                        encoderInput.put(pcm.data, pcm.offset, chunkSize)
                        val complete = pcm.offset + chunkSize >= pcm.data.size
                        val flags = if (
                            complete &&
                            (pcm.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                        ) {
                            MediaCodec.BUFFER_FLAG_END_OF_STREAM
                        } else {
                            0
                        }
                        encoder.queueInputBuffer(
                            encoderInputIndex,
                            0,
                            chunkSize,
                            pcm.presentationTimeUs,
                            flags,
                        )
                        pcm.offset += chunkSize
                        val frames = chunkSize / bytesPerFrame
                        pcm.presentationTimeUs +=
                            frames.toLong() * 1_000_000L / encoderSampleRate
                        if (complete) pendingPcm = null
                        if (flags != 0) encoderInputEosQueued = true
                        didWork = true
                    }
                } else if (decoderDone && !encoderInputEosQueued) {
                    val encoderInputIndex = encoder.dequeueInputBuffer(TIMEOUT_US)
                    if (encoderInputIndex >= 0) {
                        encoder.queueInputBuffer(
                            encoderInputIndex,
                            0,
                            0,
                            lastPcmPtsUs.coerceAtLeast(0L),
                            MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                        )
                        encoderInputEosQueued = true
                        didWork = true
                    }
                }

                val encoderOutputIndex = encoder.dequeueOutputBuffer(encoderInfo, TIMEOUT_US)
                when {
                    encoderOutputIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> Unit
                    encoderOutputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        if (muxerStarted) {
                            throw IllegalStateException(
                                "encoder output format changed twice",
                            )
                        }
                        muxerTrackIndex = muxer.addTrack(encoder.outputFormat)
                        muxer.start()
                        muxerStarted = true
                        didWork = true
                    }
                    encoderOutputIndex >= 0 -> {
                        val flags = encoderInfo.flags
                        val outputBuffer = encoder.getOutputBuffer(encoderOutputIndex)
                        var size = encoderInfo.size
                        if ((flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                            size = 0
                        }
                        if (size > 0 && muxerStarted && outputBuffer != null) {
                            outputBuffer.position(encoderInfo.offset)
                            outputBuffer.limit(encoderInfo.offset + size)
                            muxer.writeSampleData(muxerTrackIndex, outputBuffer, encoderInfo)
                            if (durationUs > 0L) {
                                val progress = (
                                    encoderInfo.presentationTimeUs.toDouble() / durationUs
                                ).coerceIn(0.0, 0.99)
                                reportProgress(progress)
                            }
                        }
                        encoder.releaseOutputBuffer(encoderOutputIndex, false)
                        if ((flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            encoderDone = true
                        }
                        didWork = true
                    }
                }

                val now = SystemClock.elapsedRealtime()
                if (didWork) lastActivityAt = now
                if (now - lastActivityAt > NO_PROGRESS_TIMEOUT_MS) {
                    throw IllegalStateException(
                        "MediaCodec stalled without producing output",
                    )
                }
                if (now - startedAt > HARD_TIMEOUT_MS) {
                    throw IllegalStateException("MediaCodec conversion timed out")
                }
                if (!didWork) Thread.yield()
            }

            if (!muxerStarted || dst.length() <= 0L) {
                throw IllegalStateException("MediaCodec did not create a valid MP4")
            }
            reportProgress(1.0)
            Log.i(
                TAG,
                "transcodeToAac done output=" + dst.absolutePath +
                    " size=" + dst.length() + "B",
            )
        } catch (t: Throwable) {
            runCatching { if (dst.exists()) dst.delete() }
            Log.e(TAG, "transcodeToAac FAILED", t)
            throw t
        } finally {
            runCatching { if (muxerStarted) muxer?.stop() }
            runCatching { encoder?.stop() }
            runCatching { encoder?.release() }
            runCatching { decoder?.stop() }
            runCatching { decoder?.release() }
            runCatching { extractor.release() }
            runCatching { muxer?.release() }
        }
    }

    private fun intValue(format: MediaFormat, key: String, fallback: Int): Int {
        return runCatching {
            if (format.containsKey(key)) format.getInteger(key) else fallback
        }.getOrDefault(fallback)
    }

    private fun longValue(format: MediaFormat, key: String, fallback: Long): Long {
        return runCatching {
            if (format.containsKey(key)) format.getLong(key) else fallback
        }.getOrDefault(fallback)
    }

    private fun selectAudioTrack(extractor: MediaExtractor): Int? {
        for (i in 0 until extractor.trackCount) {
            val format = extractor.getTrackFormat(i)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/")) return i
        }
        return null
    }
}
