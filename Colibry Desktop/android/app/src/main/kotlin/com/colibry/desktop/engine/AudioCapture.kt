package com.colibry.desktop.engine

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.projection.MediaProjection
import android.os.Build
import androidx.annotation.RequiresApi

/**
 * Captures device audio for mirroring when projection is active.
 * Requires API 29+ and user MediaProjection grant.
 * This class only builds the config; actual AudioRecord + encoder wiring
 * is done in the Cast sender pipeline (MediaCodec AAC) or kept as PCM for
 * wireless display (no encode needed - system routes audio to secondary display).
 */
class AudioCapture {

    @RequiresApi(Build.VERSION_CODES.Q)
    fun buildConfig(mediaProjection: MediaProjection): AudioPlaybackCaptureConfiguration {
        return AudioPlaybackCaptureConfiguration.Builder(mediaProjection)
            .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
            .addMatchingUsage(AudioAttributes.USAGE_GAME)
            .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
            .build()
    }

    fun createAudioFormat(): AudioFormat {
        return AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setSampleRate(48000)
            .setChannelMask(AudioFormat.CHANNEL_IN_STEREO)
            .build()
    }
}
