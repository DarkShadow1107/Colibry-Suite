package com.colibry.audio

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.audiofx.BassBoost
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.PresetReverb
import android.media.audiofx.Virtualizer
import android.media.audiofx.Visualizer
import android.os.Build
import android.os.Bundle
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.colibry.audio/audio"
    private val PERMISSION_REQUEST_CODE = 1337

    // Settings Cache
    private var eqEnabled = false
    private var bandGains = DoubleArray(10) { 0.0 }
    private var bassStrength = 0.0
    private var virtualizerStrength = 0.0
    private var loudnessStrength = 0.0
    private var loudnessMaxDb = 20.0
    private var clarityStrength = 0.0
    private var dynamicBoostStrength = 0.0
    private var ambianceStrength = 0.0

    // Audio Sessions & Active Effects
    private val activeSessions = HashSet<Int>()
    private val activeEffects = HashMap<Int, AudioEffectsContainer>()
    private var visualizer: Visualizer? = null
    private var currentVisualizerSession = 0
    private var visualizerRequested = false
    private var latestFft = FloatArray(64) { 0f }
    private var latestEqBands = FloatArray(10) { 0f }

    // Media Metadata
    private var currentTitle = ""
    private var currentArtist = ""
    private var currentIsPlaying = false

    private val mediaReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent == null) return
            try {
                val action = intent.action
                if (action != null) {
                    if (action == "android.media.action.OPEN_AUDIO_EFFECT_CONTROL_SESSION") {
                        val sessionId = intent.getIntExtra("android.media.extra.AUDIO_SESSION", 0)
                        if (sessionId != 0) {
                            addSession(sessionId)
                        }
                    } else if (action == "android.media.action.CLOSE_AUDIO_EFFECT_CONTROL_SESSION") {
                        val sessionId = intent.getIntExtra("android.media.extra.AUDIO_SESSION", 0)
                        if (sessionId != 0) {
                            removeSession(sessionId)
                        }
                    } else {
                        val track = intent.getStringExtra("track") ?: intent.getStringExtra("title")
                        val artist = intent.getStringExtra("artist")
                        val playing = intent.getBooleanExtra("playing", false) || 
                                      intent.getBooleanExtra("playstate", false) || 
                                      intent.getIntExtra("playstate", 0) == 1

                        if (!track.isNullOrEmpty() || !artist.isNullOrEmpty()) {
                            currentTitle = track ?: ""
                            currentArtist = artist ?: ""
                            currentIsPlaying = playing
                        }
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        registerMediaReceiver()
    }

    override fun onDestroy() {
        super.onDestroy()
        unregisterReceiver(mediaReceiver)
        releaseAll()
    }

    private fun registerMediaReceiver() {
        val filter = IntentFilter().apply {
            addAction("com.android.music.metadatachanged")
            addAction("com.spotify.music.metadatachanged")
            addAction("com.android.music.playstatechanged")
            addAction("com.spotify.music.playbackstatechanged")
            addAction("com.sec.android.app.music.metadatachanged")
            addAction("com.htc.music.metadatachanged")
            addAction("com.nullsoft.winamp.metadatachanged")
            addAction("fm.last.android.metadatachanged")
            
            // Listen for system/apps opening audio control sessions (YouTube Music, Spotify, etc.)
            addAction("android.media.action.OPEN_AUDIO_EFFECT_CONTROL_SESSION")
            addAction("android.media.action.CLOSE_AUDIO_EFFECT_CONTROL_SESSION")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(mediaReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(mediaReceiver, filter)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            when (call.method) {
                "getSystemVolume" -> {
                    val maxVolume = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC).toDouble()
                    if (maxVolume > 0) {
                        val currentVolume = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC).toDouble()
                        result.success(currentVolume / maxVolume)
                    } else {
                        result.success(0.0)
                    }
                }
                "setSystemVolume" -> {
                    val vol = call.argument<Double>("volume") ?: 0.0
                    val maxVolume = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                    val targetVolume = (vol * maxVolume).toInt().coerceIn(0, maxVolume)
                    audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, targetVolume, 0)
                    result.success(true)
                }
                "initAndroidEffects" -> {
                    // Try to attach to global mix initially (session 0)
                    addSession(0)
                    result.success(true)
                }
                "setEqEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    eqEnabled = enabled
                    updateAllEffects()
                    result.success(true)
                }
                "setEqBandGain" -> {
                    val band = call.argument<Int>("band") ?: 0
                    val gainDb = call.argument<Double>("gain") ?: 0.0
                    if (band in bandGains.indices) {
                        bandGains[band] = gainDb
                        updateAllEffects()
                    }
                    result.success(true)
                }
                "setBassBoostStrength" -> {
                    val strength = call.argument<Double>("strength") ?: 0.0
                    bassStrength = strength
                    updateAllEffects()
                    result.success(true)
                }
                "setVirtualizerStrength" -> {
                    val strength = call.argument<Double>("strength") ?: 0.0
                    virtualizerStrength = strength
                    updateAllEffects()
                    result.success(true)
                }
                "setLoudnessBoostStrength" -> {
                    val strength = call.argument<Double>("strength") ?: 0.0
                    val maxGain = call.argument<Double>("maxGain") ?: 20.0
                    loudnessStrength = strength
                    loudnessMaxDb = maxGain
                    updateAllEffects()
                    result.success(true)
                }
                "setClarityStrength" -> {
                    val strength = call.argument<Double>("strength") ?: 0.0
                    clarityStrength = strength
                    updateAllEffects()
                    result.success(true)
                }
                "setDynamicBoostStrength" -> {
                    val strength = call.argument<Double>("strength") ?: 0.0
                    dynamicBoostStrength = strength
                    updateAllEffects()
                    result.success(true)
                }
                "setAmbianceStrength" -> {
                    val strength = call.argument<Double>("strength") ?: 0.0
                    ambianceStrength = strength
                    updateAllEffects()
                    result.success(true)
                }
                "setVisualizerEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    visualizerRequested = enabled
                    if (!enabled) { visualizer?.enabled = false; visualizer?.release(); visualizer = null }
                    else if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                        setupVisualizer(currentVisualizerSession)
                    } else {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), PERMISSION_REQUEST_CODE)
                    }
                    result.success(true)
                }
                "initVisualizer" -> {
                    visualizerRequested = true
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                        val initOk = setupVisualizer(currentVisualizerSession)
                        result.success(initOk)
                    } else {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), PERMISSION_REQUEST_CODE)
                        result.success(false)
                    }
                }
                "getFftData" -> {
                    val list = latestFft.toList()
                    result.success(list)
                }
                "getEqBandLevels" -> {
                    val list = latestEqBands.toList()
                    result.success(list)
                }
                "getSystemMediaInfo" -> {
                    result.success(mapOf(
                        "title" to currentTitle,
                        "artist" to currentArtist,
                        "isPlaying" to currentIsPlaying
                    ))
                }
                "getAndroidSdkVersion" -> {
                    result.success(Build.VERSION.SDK_INT)
                }
                "setBandCount" -> {
                    val count = call.argument<Int>("count") ?: 10
                    if (count in 5..30) {
                        val gains = call.argument<List<Number>>("gains")
                        val previousCount = bandGains.size
                        bandGains = if (gains != null && gains.size == count) {
                            DoubleArray(count) { index ->
                                val gain = gains[index].toDouble()
                                if (gain.isFinite()) gain.coerceIn(-12.0, 12.0) else 0.0
                            }
                        } else {
                            bandGains.copyOf(count)
                        }
                        if (previousCount != count) latestEqBands = FloatArray(count)
                        updateAllEffects()
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun addSession(sessionId: Int) {
        if (activeSessions.contains(sessionId)) return
        activeSessions.add(sessionId)
        try {
            val container = AudioEffectsContainer(sessionId)
            container.applySettings(eqEnabled, bandGains, bassStrength, virtualizerStrength, loudnessStrength, loudnessMaxDb, clarityStrength, dynamicBoostStrength, ambianceStrength)
            activeEffects[sessionId] = container
        } catch (e: Exception) {
            e.printStackTrace()
        }

        // Attach visualizer to the latest active playback session (non-zero preferred)
        if (sessionId != 0 && ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            setupVisualizer(sessionId)
        }
    }

    private fun removeSession(sessionId: Int) {
        activeSessions.remove(sessionId)
        activeEffects.remove(sessionId)?.release()
        
        // If current visualizer session was closed, fall back to global session 0
        if (currentVisualizerSession == sessionId) {
            setupVisualizer(0)
        }
    }

    private fun updateAllEffects() {
        for (container in activeEffects.values) {
            container.applySettings(eqEnabled, bandGains, bassStrength, virtualizerStrength, loudnessStrength, loudnessMaxDb, clarityStrength, dynamicBoostStrength, ambianceStrength)
        }
    }

    private fun setupVisualizer(sessionId: Int): Boolean {
        if (!visualizerRequested) return false
        if (visualizer != null && currentVisualizerSession == sessionId) return true
        
        try {
            visualizer?.enabled = false
            visualizer?.release()
            visualizer = null
        } catch (e: Exception) {}

        currentVisualizerSession = sessionId
        try {
            visualizer = Visualizer(sessionId).apply {
                captureSize = kotlin.math.max(256, Visualizer.getCaptureSizeRange()[0])
                setDataCaptureListener(object : Visualizer.OnDataCaptureListener {
                    override fun onWaveFormDataCapture(v: Visualizer?, waveform: ByteArray?, samplingRate: Int) {}
                    override fun onFftDataCapture(v: Visualizer?, fft: ByteArray?, samplingRate: Int) {
                        if (fft != null) {
                            val n = fft.size / 2
                            val magArray = FloatArray(n)
                            var maxMag = 0.001f
                            for (i in 0 until n) {
                                val r = fft[i * 2].toFloat()
                                val im = fft[i * 2 + 1].toFloat()
                                val mag = kotlin.math.sqrt((r * r + im * im).toDouble()).toFloat()
                                magArray[i] = mag
                                if (mag > maxMag) maxMag = mag
                            }

                            // Downsample to 64 bins for full spectrum display
                            val binsPerBin = n / 64
                            for (i in 0 until 64) {
                                var sum = 0f
                                for (j in 0 until binsPerBin) {
                                    sum += magArray[i * binsPerBin + j]
                                }
                                val normalized = (sum / binsPerBin / maxMag).coerceIn(0f, 1.2f)
                                latestFft[i] = latestFft[i] * 0.5f + normalized * 0.5f
                            }

                            // Map to 10 EQ bands using log-frequency weighting
                            // Sample rate / captureSize gives bin resolution
                            val binRes = 44100.0f / captureSize.toFloat()
                            val levels = latestEqBands
                            val eqFreqs = FloatArray(levels.size) { (32.0 * Math.pow(500.0, it.toDouble() / (levels.size - 1))).toFloat() }
                            for (b in levels.indices) {
                                val centerBin = (eqFreqs[b] / binRes).toInt().coerceIn(0, n - 1)
                                val halfWidth = kotlin.math.max(1, (eqFreqs[b] * 0.5f / binRes).toInt())
                                var sum = 0f
                                var count = 0
                                for (k in (centerBin - halfWidth).coerceAtLeast(0)..(centerBin + halfWidth).coerceAtMost(n - 1)) {
                                    sum += magArray[k]
                                    count++
                                }
                                val normalized = if (count > 0) (sum / count / maxMag).coerceIn(0f, 1.2f) else 0f
                                levels[b] = levels[b] * 0.5f + normalized * 0.5f
                            }
                        }
                    }
                }, Visualizer.getMaxCaptureRate() / 2, false, true)
                enabled = true
            }
            return true
        } catch (e: Exception) {
            e.printStackTrace()
            return false
        }
    }

    private fun releaseAll() {
        try {
            visualizer?.enabled = false
            visualizer?.release()
            visualizer = null
        } catch (e: Exception) {}

        for (container in activeEffects.values) {
            container.release()
        }
        activeEffects.clear()
        activeSessions.clear()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST_CODE) {
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                setupVisualizer(currentVisualizerSession)
            }
        }
    }

    // Container class representing Audio Effects for a specific Session ID
    class AudioEffectsContainer(val sessionId: Int) {
        private var equalizer: Equalizer? = null
        private var bassBoost: BassBoost? = null
        private var virtualizer: Virtualizer? = null
        private var loudnessEnhancer: LoudnessEnhancer? = null
        private var presetReverb: PresetReverb? = null

        init {
            try {
                equalizer = Equalizer(1000, sessionId)
                bassBoost = BassBoost(1000, sessionId)
                virtualizer = Virtualizer(1000, sessionId)
                loudnessEnhancer = LoudnessEnhancer(sessionId)
                presetReverb = PresetReverb(1000, sessionId)
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }

        fun applySettings(enabled: Boolean, gains: DoubleArray, bass: Double, virt: Double, loud: Double, loudMax: Double, clarity: Double = 0.0, dynamicBoost: Double = 0.0, ambiance: Double = 0.0) {
            try {
                // Set parameters first, then enable to avoid pops
                if (enabled) {
                    equalizer?.let { eq ->
                        val numBands = eq.numberOfBands.toInt()
                        val range = eq.bandLevelRange
                        val minLevel = range[0].toInt()
                        val maxLevel = range[1].toInt()

                        val zenithFreqs = DoubleArray(gains.size) { 32.0 * Math.pow(500.0, it.toDouble() / (gains.size - 1)) }

                        val clarityBoost = clarity * 8.0
                        val bassBoostExtra = bass * 6.0

                        for (i in 0 until numBands) {
                            val centerFreq = eq.getCenterFreq(i.toShort()).toDouble() / 1000.0
                            
                            val baseGain = when {
                                centerFreq <= zenithFreqs[0] -> gains[0]
                                centerFreq >= zenithFreqs.last() -> gains.last()
                                else -> {
                                    var k = 0
                                    while (k < gains.size - 2 && centerFreq > zenithFreqs[k + 1]) {
                                        k++
                                    }
                                    val f0 = zenithFreqs[k]
                                    val f1 = zenithFreqs[k + 1]
                                    val t = (kotlin.math.log10(centerFreq) - kotlin.math.log10(f0)) / (kotlin.math.log10(f1) - kotlin.math.log10(f0))
                                    gains[k] + t * (gains[k + 1] - gains[k])
                                }
                            }

                            var finalGain = baseGain
                            // Clarity: crisp presence boost centered at 6kHz (4-10kHz)
                            if (centerFreq in 3500.0..11000.0) {
                                val clarityFactor = 1.0 - kotlin.math.abs(kotlin.math.log10(centerFreq / 6000.0)) / 0.45
                                finalGain += clarityBoost * clarityFactor.coerceIn(0.0, 1.0)
                            }
                            // Bass: low-end boost centered at 60Hz (20-200Hz)
                            if (centerFreq in 20.0..200.0) {
                                val bassFactor = 1.0 - kotlin.math.abs(kotlin.math.log10(centerFreq / 60.0)) / 0.5
                                finalGain += bassBoostExtra * bassFactor.coerceIn(0.0, 1.0)
                            }

                            val levelMillibels = (finalGain * 100.0).toInt().coerceIn(minLevel, maxLevel).toShort()
                            eq.setBandLevel(i.toShort(), levelMillibels)
                        }
                    }
                    virtualizer?.setStrength((virt * 1000).toInt().toShort())
                    // Dynamic Boost: combines BassBoost (punch) + LoudnessEnhancer (presence)
                    bassBoost?.setStrength(((dynamicBoost * 800).toInt() + (bass * 200).toInt()).coerceIn(0, 1000).toShort())
                    loudnessEnhancer?.setTargetGain(((loud * loudMax + dynamicBoost * 8.0) * 100).toInt())
                    val reverbPreset = when {
                        ambiance <= 0.0 -> PresetReverb.PRESET_NONE
                        ambiance <= 0.25 -> PresetReverb.PRESET_SMALLROOM
                        ambiance <= 0.5 -> PresetReverb.PRESET_MEDIUMROOM
                        ambiance <= 0.75 -> PresetReverb.PRESET_LARGEROOM
                        else -> PresetReverb.PRESET_PLATE
                    }
                    presetReverb?.setPreset(reverbPreset.toShort())
                }

                // Only enable effects when their strength > 0 to keep Flat truly flat
                equalizer?.enabled = enabled
                bassBoost?.enabled = enabled && dynamicBoost > 0.0
                virtualizer?.enabled = enabled && virt > 0.0
                loudnessEnhancer?.enabled = enabled && loud > 0.0
                presetReverb?.enabled = enabled && ambiance > 0.0
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }

        fun release() {
            try {
                equalizer?.release()
                bassBoost?.release()
                virtualizer?.release()
                loudnessEnhancer?.release()
                presetReverb?.release()
            } catch (e: Exception) {}
        }
    }
}
