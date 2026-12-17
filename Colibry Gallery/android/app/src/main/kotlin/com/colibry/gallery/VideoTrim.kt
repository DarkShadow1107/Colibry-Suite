package com.colibry.gallery

import android.content.ContentValues
import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.nio.ByteBuffer

/** Publishes a new MP4 using the original compressed video and audio tracks. */
internal object VideoTrim {
    fun save(context: Context, source: Uri, startMs: Long, endMs: Long, name: String,
        rotation: Int, keepAudio: Boolean): String {
        require(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) { "Saving trimmed videos requires Android 10 or later." }
        require(startMs >= 0 && endMs > startMs && endMs < Long.MAX_VALUE / 1000)
        require(source.scheme == "file" || source.scheme == "content") { "Choose a local video." }
        require(rotation in listOf(0, 90, 180, 270))
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(context, source, null)
            var video = -1
            var audio = -1
            for (index in 0 until extractor.trackCount) {
                val mime = extractor.getTrackFormat(index).getString(MediaFormat.KEY_MIME).orEmpty()
                if (video < 0 && mime.startsWith("video/")) video = index
                if (keepAudio && audio < 0 && mime.startsWith("audio/")) audio = index
            }
            require(video >= 0) { "No video track found." }

            extractor.selectTrack(video)
            extractor.seekTo(startMs * 1000, MediaExtractor.SEEK_TO_NEXT_SYNC)
            val first = extractor.sampleTime
            val end = endMs * 1000
            require(first in (startMs * 1000) until end) { "No video keyframe in this range. Choose an earlier start or later end." }
            if (audio >= 0) extractor.selectTrack(audio)
            extractor.seekTo(first, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            val resolver = context.contentResolver
            val safeName = name.substringBeforeLast('.').replace(Regex("[^\\p{L}\\p{N} _.-]"), "_").take(80)
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, "${safeName.ifBlank { "Video" }}-edited.mp4")
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/Colibry")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
            val output = checkNotNull(resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)) {
                "Could not create the trimmed video."
            }
            var published = false
            try {
                checkNotNull(resolver.openFileDescriptor(output, "w")).use { descriptor ->
                    val muxer = MediaMuxer(descriptor.fileDescriptor, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                    try {
                        val videoFormat = extractor.getTrackFormat(video)
                        val outVideo = muxer.addTrack(videoFormat)
                        val outAudio = if (audio < 0) -1 else muxer.addTrack(extractor.getTrackFormat(audio))
                        val originalRotation = if (videoFormat.containsKey(MediaFormat.KEY_ROTATION)) {
                            videoFormat.getInteger(MediaFormat.KEY_ROTATION)
                        } else 0
                        val angle = Math.floorMod(originalRotation + rotation, 360)
                        if (angle in listOf(0, 90, 180, 270)) muxer.setOrientationHint(angle)
                        muxer.start()
                        val info = MediaCodec.BufferInfo()
                        var buffer = ByteBuffer.allocateDirect(256 * 1024)
                        var hasVideo = false
                        while (extractor.sampleTrackIndex >= 0) {
                            if (Thread.currentThread().isInterrupted) error("Video export was interrupted.")
                            val time = extractor.sampleTime
                            val isVideo = extractor.sampleTrackIndex == video
                            if (time in first until end) {
                                val size = extractor.sampleSize
                                require(size in 0..(16L * 1024 * 1024)) { "This video has an unsupported sample size." }
                                if (size > buffer.capacity()) buffer = ByteBuffer.allocateDirect(size.toInt())
                                buffer.clear()
                                val length = extractor.readSampleData(buffer, 0)
                                if (length < 0) break
                                val keyFrame = extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0
                                require(!isVideo || hasVideo || keyFrame) { "The trim does not begin on a video keyframe." }
                                info.set(0, length, time - first, if (keyFrame) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
                                muxer.writeSampleData(if (isVideo) outVideo else outAudio, buffer, info)
                                if (isVideo) hasVideo = true
                            } else if (isVideo && time >= end) {
                                break
                            }
                            if (!extractor.advance()) break
                        }
                        check(hasVideo) { "No video frames in the selected range." }
                        muxer.stop()
                    } finally {
                        muxer.release()
                    }
                }
                values.clear()
                values.put(MediaStore.Video.Media.IS_PENDING, 0)
                check(resolver.update(output, values, null, null) > 0) { "Could not publish the trimmed copy." }
                published = true
                return output.toString()
            } finally {
                if (!published) runCatching { resolver.delete(output, null, null) }
            }
        } finally {
            extractor.release()
        }
    }
}
