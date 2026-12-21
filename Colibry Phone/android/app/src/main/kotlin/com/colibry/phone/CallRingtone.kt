package com.colibry.phone

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.Ringtone
import android.media.RingtoneManager
import android.media.audiofx.LoudnessEnhancer
import android.net.Uri
import android.os.Build
import android.util.Log

/** Owned by one ringing call. All gain changes are private to its player. */
internal class CallRingtone private constructor(
    private val player: MediaPlayer?,
    private val fallback: Ringtone?,
    private val boost: LoudnessEnhancer?,
) {
    val isPlaying get() = player?.isPlaying ?: (fallback?.isPlaying == true)

    fun play() {
        if (player != null) player.start() else fallback?.play()
    }

    fun setCovered(covered: Boolean) {
        runCatching { boost?.setEnabled(covered) }
    }

    fun quiet() {
        setCovered(false)
        if (player != null) player.setVolume(0.35f, 0.35f)
        else if (Build.VERSION.SDK_INT >= 28) fallback?.volume = 0.35f
    }

    fun stop() {
        runCatching { boost?.release() }
        runCatching { player?.release() }
        runCatching { fallback?.stop() }
    }

    companion object {
        fun prepare(context: Context, uri: Uri, attributes: AudioAttributes, pocket: Boolean): CallRingtone? {
            // MediaPlayer supports looping and per-player volume even before API 28.
            val player = runCatching { MediaPlayer() }.getOrNull()
            if (player != null) {
                try {
                    player.setAudioAttributes(attributes)
                    player.setDataSource(context, uri)
                    player.isLooping = true
                    player.prepare()
                    player.setVolume(1f, 1f)
                    val boost = if (pocket && player.audioSessionId > 0) {
                        runCatching { LoudnessEnhancer(player.audioSessionId) }.getOrNull()?.let { effect ->
                            runCatching { effect.setTargetGain(600); effect }
                                .onFailure { effect.release() }.getOrNull()
                        }
                    } else null
                    return CallRingtone(player, null, boost)
                } catch (e: Exception) {
                    player.release()
                    Log.w("ColibryPhone", "Trying Android's ringtone provider", e)
                }
            }
            // Protected system tones can require Android's remote ringtone player.
            val tone = RingtoneManager.getRingtone(context, uri) ?: return null
            if (tone.audioAttributes.usage != attributes.usage) tone.audioAttributes = attributes
            if (Build.VERSION.SDK_INT >= 28) {
                tone.isLooping = true
                tone.volume = 1f
            }
            return CallRingtone(null, tone, null)
        }
    }
}
