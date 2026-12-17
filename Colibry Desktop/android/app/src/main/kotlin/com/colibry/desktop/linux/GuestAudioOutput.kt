package com.colibry.desktop.linux

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import android.util.Log
import java.io.File
import java.io.FileDescriptor

/** Plays the session's private stereo PCM FIFO as ordinary Android media. */
internal class GuestAudioOutput(context: Context, fifo: File, preferDisplayAudio: Boolean,
    reportIssue: (String) -> Unit) : AutoCloseable {
    private class PcmBuffer(val data: ByteArray = ByteArray(3_840), var used: Int = 0)

    private val worker = Thread({
        try {
            play(context.getSystemService(AudioManager::class.java), fifo, preferDisplayAudio)
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
        } catch (failure: Exception) {
            Log.w("ColibryAudio", "Guest audio output ended", failure)
            if (!Thread.currentThread().isInterrupted) reportIssue(failure.message ?: "Android audio output ended")
        }
    }, "linux-desktop-audio").apply { isDaemon = true; start() }

    private fun play(manager: AudioManager?, fifo: File, preferDisplayAudio: Boolean) {
        while (!fifo.exists()) Thread.sleep(100)
        val fd = Os.open(fifo.absolutePath, OsConstants.O_RDONLY or OsConstants.O_NONBLOCK or
            OsConstants.O_NOFOLLOW or OsConstants.O_CLOEXEC, 0)
        try {
            check(OsConstants.S_ISFIFO(Os.fstat(fd).st_mode))
            val pcm = PcmBuffer()
            repeat(3) {
                if (!stream(fd, manager, preferDisplayAudio, pcm)) return
                Thread.sleep(150)
            }
            error("Android audio output disappeared repeatedly")
        } finally {
            Os.close(fd)
        }
    }

    /** Returns true when Android invalidates the track and it needs to be reopened. */
    private fun stream(fd: FileDescriptor, manager: AudioManager?, preferDisplayAudio: Boolean,
        pcm: PcmBuffer): Boolean {
        val channels = AudioFormat.CHANNEL_OUT_STEREO
        val encoding = AudioFormat.ENCODING_PCM_16BIT
        val sampleRate = 48_000
        val minimum = AudioTrack.getMinBufferSize(sampleRate, channels, encoding)
        check(minimum > 0) { "Android cannot play 48 kHz stereo PCM" }
        val track = AudioTrack.Builder()
            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            .setAudioFormat(AudioFormat.Builder().setSampleRate(sampleRate).setChannelMask(channels)
                .setEncoding(encoding).build())
            .setBufferSizeInBytes(maxOf(minimum, 7_680))
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()
        try {
            val poll = arrayOf(StructPollfd().apply { this.fd = fd; events = OsConstants.POLLIN.toShort() })
            var nextRouteCheck = 0L
            var preferredId: Int? = null
            var playing = false
            while (!Thread.currentThread().isInterrupted) {
                if (preferDisplayAudio && System.nanoTime() >= nextRouteCheck) {
                    val outputs = manager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS).orEmpty()
                    // Respect Android's selected Bluetooth media route instead
                    // of forcing HDMI whenever an external display is present.
                    val bluetoothConnected = outputs.any {
                        it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                            it.type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                            it.type == AudioDeviceInfo.TYPE_BLE_SPEAKER
                    }
                    val output = if (bluetoothConnected) null else outputs.filter {
                        it.type == AudioDeviceInfo.TYPE_HDMI || it.type == AudioDeviceInfo.TYPE_HDMI_ARC ||
                            it.type == AudioDeviceInfo.TYPE_HDMI_EARC
                    }.singleOrNull()
                    if (output?.id != preferredId && track.setPreferredDevice(output)) preferredId = output?.id
                    nextRouteCheck = System.nanoTime() + 1_000_000_000L
                }
                if (Os.poll(poll, 80) <= 0) continue
                val read = try {
                    Os.read(fd, pcm.data, pcm.used, pcm.data.size - pcm.used)
                } catch (error: ErrnoException) {
                    if (error.errno != OsConstants.EAGAIN) throw error
                    0
                }
                if (read <= 0) {
                    Thread.sleep(40)
                    continue
                }
                pcm.used += read
                val aligned = pcm.used - pcm.used % 4
                if (aligned == 0) continue
                if (!playing) { track.play(); playing = true }
                var written = 0
                while (written < aligned && !Thread.currentThread().isInterrupted) {
                    val count = track.write(pcm.data, written, aligned - written, AudioTrack.WRITE_NON_BLOCKING)
                    if (count == AudioTrack.ERROR_DEAD_OBJECT) break
                    check(count >= 0) { "Android audio write failed: $count" }
                    if (count == 0) Thread.sleep(5)
                    written += count
                }
                // Preserve a partial stereo sample even if the AudioTrack is replaced.
                pcm.data.copyInto(pcm.data, 0, aligned, pcm.used)
                pcm.used -= aligned
                if (written < aligned && !Thread.currentThread().isInterrupted) return true
            }
            return false
        } finally {
            track.release()
        }
    }

    override fun close() {
        worker.interrupt()
        worker.join(500)
    }
}
