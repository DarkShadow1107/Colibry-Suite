package com.colibry.agent

import android.annotation.SuppressLint
import android.app.*
import android.content.*
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.*
import android.media.audiofx.AcousticEchoCanceler
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.*
import android.view.WindowManager
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import kotlin.math.abs

enum class AgentVoice(val label: String, val detail: String) {
    // Keep the two original preference keys across upgrades.
    ECHO("Mira", "Bright, curious and conversational"),
    RIVER("Rowan", "Calm, low and deliberate");

    companion object {
        fun stored(value: String?) = entries.firstOrNull { it.name == value } ?: ECHO
    }
}

// The capture time limit bounds the queue even during a cold model load.
class VoiceFeed {
    private val blocks = LinkedBlockingQueue<FloatArray>(40000 / TurnDetector.FRAME_MS + 1)
    @Volatile private var finished = false
    fun push(bytes: ByteArray, length: Int) {
        val samples = ByteBuffer.wrap(bytes, 0, length).order(ByteOrder.LITTLE_ENDIAN)
        check(blocks.offer(FloatArray(length / 2) { samples.short / 32768f })) { "Voice buffer full." }
    }
    fun finish() { finished = true }
    // Called on the inference thread. A short wait lets native cancellation take effect.
    fun read(): FloatArray? {
        if (finished) return blocks.poll()
        return blocks.poll(60, TimeUnit.MILLISECONDS) ?: FloatArray(0)
    }
}

class Speaker {
    @Volatile private var output: AudioTrack? = null
    @Volatile private var stopped = false
    private var written = 0
    val started get() = written > 0

    fun write(rate: Int, samples: FloatArray): Boolean {
        if (stopped || rate !in 8000..48000) return false
        val track = output ?: AudioTrack.Builder()
            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANT)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
            .setAudioFormat(AudioFormat.Builder().setSampleRate(rate).setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
            .setBufferSizeInBytes(maxOf(rate, AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_FLOAT))).setTransferMode(AudioTrack.MODE_STREAM).build().also {
                output = it
                if (!stopped) {
                    // Even a short clip must reach the streaming start threshold.
                    it.setStartThresholdInFrames(minOf(it.bufferSizeInFrames, rate / 20))
                    it.play()
                }
            }
        var index = 0
        while (!stopped && index < samples.size) {
            val n = track.write(samples, index, minOf(samples.size - index, rate / 20), AudioTrack.WRITE_BLOCKING)
            if (n <= 0) return false
            index += n
            written += n
        }
        return !stopped
    }
    suspend fun drain() {
        withTimeoutOrNull(2000) {
            while (!stopped && (output?.playbackHeadPosition ?: written) < written) delay(15)
        }
    }
    fun interrupt() {
        stopped = true
        output?.let { runCatching { it.pause(); it.flush() } }
    }
    fun release() {
        interrupt()
        output?.release()
        output = null
    }
}

// Only 16 kHz mono samples for this turn are kept. Neither microphone nor
// screen data is written to history, cache or external storage.
class LiveAudio(private val c: Context, private val onCall: () -> Unit) {
    private val manager = c.getSystemService(AudioManager::class.java)
    @Volatile private var recording = false
    private var opened = false
    private var speaker: Speaker? = null
    private val modeListener = AudioManager.OnModeChangedListener {
        if (it == AudioManager.MODE_IN_CALL || it == AudioManager.MODE_IN_COMMUNICATION || it == AudioManager.MODE_RINGTONE) onCall()
    }

    fun open() {
        if (opened) return
        manager.addOnModeChangedListener(c.mainExecutor, modeListener)
        opened = true
    }
    private suspend fun playPcm(samples: () -> ShortArray?): Boolean {
        if (manager.mode != AudioManager.MODE_NORMAL) return false
        val playback = Speaker()
        speaker = playback
        try {
            val ok = withContext(Dispatchers.IO) {
                val pcm = samples() ?: return@withContext false
                ensureActive()
                playback.write(16000, FloatArray(pcm.size) { pcm[it] / 32768f })
            }
            if (ok) playback.drain()
            return ok && playback.started
        } catch (_: LinkageError) {
            return false
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            return false
        } finally {
            playback.release()
            if (speaker === playback) speaker = null
        }
    }
    suspend fun playRecording(wav: ByteArray) = playPcm {
        val bytes = ByteBuffer.wrap(wav, 44, wav.size - 44).order(ByteOrder.LITTLE_ENDIAN)
        ShortArray(bytes.remaining() / 2) { bytes.short }
    }
    var speechError: String? = null
        private set
    suspend fun speakNative(pack: Pack, phrase: SpokenPhrase, voice: AgentVoice): Boolean {
        speechError = null
        if (!pack.audio || manager.mode != AudioManager.MODE_NORMAL) return false
        val text = phrase.text
        val playback = Speaker()
        speaker = playback
        return try {
            Engine.ask(c, pack, listOf(text), seconds = 120, speaker = playback, voice = voice)
            playback.drain()
            playback.started
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            speechError = (e as? IllegalStateException)?.message?.take(180)
            playback.started
        } finally {
            playback.release()
            if (speaker === playback) speaker = null
        }
    }
    fun finishTurn() { recording = false }
    fun interrupt() {
        recording = false
        speaker?.interrupt()
    }
    fun close() {
        interrupt()
        if (opened) manager.removeOnModeChangedListener(modeListener)
        opened = false
    }
    suspend fun record(auto: Boolean, feed: VoiceFeed?, pause: ReplyPause = ReplyPause.NATURAL,
                       level: (Float, Int) -> Unit): ByteArray {
        recording = true
        return withContext(Dispatchers.IO) { capture(auto, feed, pause, level) }
    }
    @SuppressLint("MissingPermission")
    private suspend fun capture(auto: Boolean, feed: VoiceFeed?, pause: ReplyPause, level: (Float, Int) -> Unit): ByteArray {
        check(manager.mode !in listOf(AudioManager.MODE_IN_CALL, AudioManager.MODE_IN_COMMUNICATION)) { "Microphone unavailable during a call." }
        val rate = 16000
        val buffer = AudioRecord.getMinBufferSize(rate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        check(buffer > 0) { "16 kHz recording is unavailable." }
        val mic = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, rate, AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT, maxOf(buffer, 8192))
        var aec: AcousticEchoCanceler? = null
        var vad = 0L
        try {
            check(mic.state == AudioRecord.STATE_INITIALIZED) { "Microphone unavailable." }
            if (auto) {
                vad = try { Native.createVad() } catch (_: LinkageError) { 0L }
                check(vad != 0L) { "Speech detection unavailable. Turn off hands-free mode to use manual turns." }
            }
            val headset = manager.getDevices(AudioManager.GET_DEVICES_INPUTS).firstOrNull {
                it.type in setOf(AudioDeviceInfo.TYPE_BLE_HEADSET, AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
                    AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_USB_HEADSET)
            }
            if (headset != null) mic.setPreferredDevice(headset)
            aec = runCatching { AcousticEchoCanceler.create(mic.audioSessionId)?.apply { setEnabled(true) } }.getOrNull()
            val pcm = ByteArrayOutputStream()
            val block = ByteArray(TurnDetector.FRAME_BYTES)
            val turn = TurnDetector(pause)
            val pending = ArrayDeque<ByteArray>()
            var elapsed = 0
            fun submit(frame: ByteArray) {
                pcm.write(frame)
                feed?.push(frame, frame.size)
            }
            currentCoroutineContext().ensureActive()
            mic.startRecording()
            check(mic.recordingState == AudioRecord.RECORDSTATE_RECORDING) { "Could not start the microphone." }
            val limitMs = if (c.largeDevice) 40000 else 22000
            // Waiting for the first word doesn't consume the spoken turn budget.
            while (recording && pcm.size() + pending.size * block.size < limitMs * (rate * 2 / 1000)) {
                currentCoroutineContext().ensureActive()
                if (elapsed % 500 == 0) {
                    check(!c.hot()) { "Phone is too warm. Pause Live to cool down." }
                    check(c.checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) ==
                        android.content.pm.PackageManager.PERMISSION_GRANTED && mic.activeRecordingConfiguration?.isClientSilenced != true) {
                        "Microphone access interrupted."
                    }
                }
                var n = 0
                while (n < block.size) {
                    val read = mic.read(block, n, block.size - n, AudioRecord.READ_BLOCKING)
                    check(read > 0) { "Microphone interrupted." }
                    n += read
                }
                elapsed += TurnDetector.FRAME_MS
                val samples = ByteBuffer.wrap(block).order(ByteOrder.LITTLE_ENDIAN)
                var sum = 0
                while (samples.remaining() >= 2) sum += abs(samples.short.toInt())
                val amplitude = sum / maxOf(1, n / 2)
                if (auto) {
                    val decision = Native.detectSpeech(vad, block)
                    check(decision >= 0) { "Speech detection interrupted. Tap to resume." }
                    turn.accept(decision == 1)
                    if (turn.idle) return ByteArray(0)
                }
                if (elapsed % 40 == 0) level((amplitude / 3500f).coerceIn(0f, 1f), turn.quietMs)
                if (auto && (!turn.started || turn.quietMs > 300)) {
                    // Keep the first syllable. Hold longer pauses locally so the
                    // recognizer needn't process the full silence after a turn.
                    pending.addLast(block.copyOf())
                    if (!turn.started && pending.size > 25) pending.removeFirst()
                } else {
                    while (pending.isNotEmpty()) submit(pending.removeFirst())
                    submit(block)
                }
                if (auto && turn.complete) break
            }
            currentCoroutineContext().ensureActive()
            if (auto && !turn.started) return ByteArray(0)
            require(pcm.size() >= 4800) { "Hold the microphone a little longer." }
            return ByteBuffer.allocate(44 + pcm.size()).order(ByteOrder.LITTLE_ENDIAN).apply {
                put("RIFF".toByteArray()); putInt(36 + pcm.size()); put("WAVEfmt ".toByteArray())
                putInt(16); putShort(1); putShort(1); putInt(rate); putInt(rate * 2); putShort(2); putShort(16)
                put("data".toByteArray()); putInt(pcm.size()); put(pcm.toByteArray())
            }.array()
        } finally {
            if (vad != 0L) Native.freeVad(vad)
            runCatching { mic.stop() }
            aec?.release()
            mic.release()
        }
    }
}

class SnapshotService : Service() {
    companion object {
        val snapshot = MutableStateFlow<Source?>(null)
        val status = MutableStateFlow("")
    }
    private val handler = Handler(Looper.getMainLooper())
    private var display: VirtualDisplay? = null
    private var projection: MediaProjection? = null
    private var images: ImageReader? = null
    private var requested = false
    override fun onBind(intent: Intent?) = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "stop") { stopSelf(); return START_NOT_STICKY }
        if (intent?.action == "capture") {
            if (projection == null || getSystemService(KeyguardManager::class.java).isDeviceLocked) {
                stopSelf()
                return START_NOT_STICKY
            }
            requested = true
            status.value = "Taking one snapshot…"
            handler.postDelayed({ capture() }, 500)
            return START_NOT_STICKY
        }
        try {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(NotificationChannel("screen", "Screen sharing", NotificationManager.IMPORTANCE_HIGH))
            fun action(name: String) = PendingIntent.getService(this, 0,
                Intent(this, SnapshotService::class.java).setAction(name), PendingIntent.FLAG_IMMUTABLE)
            val notice = Notification.Builder(this, "screen").setSmallIcon(android.R.drawable.ic_menu_camera)
                .setContentTitle("Agent · Screen sharing")
                .setContentText("Choose Capture to share one frame, or Stop.").setOngoing(true)
                .addAction(Notification.Action.Builder(null, "Capture", action("capture")).build())
                .addAction(Notification.Action.Builder(null, "Stop", action("stop")).build()).build()
            startForeground(2202, notice, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
            @Suppress("DEPRECATION")
            val consent = checkNotNull(intent?.getParcelableExtra<Intent>("consent"))
            val token = checkNotNull(getSystemService(MediaProjectionManager::class.java)
                .getMediaProjection(Activity.RESULT_OK, consent))
            projection = token
            token.registerCallback(object : MediaProjection.Callback() {
                override fun onStop() { stopSelf() }
            }, handler)
            val bounds = getSystemService(WindowManager::class.java).maximumWindowMetrics.bounds
            val scale = (if (largeDevice) 720f else 512f) / maxOf(bounds.width(), bounds.height())
            val reader = ImageReader.newInstance((bounds.width()*scale).toInt(), (bounds.height()*scale).toInt(),
                PixelFormat.RGBA_8888, 2)
            images = reader
            display = token.createVirtualDisplay("Agent snapshot", reader.width, reader.height,
                resources.displayMetrics.densityDpi, DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                reader.surface, null, handler)
            status.value = "Sharing screen · Tap Capture in the notification within 30 seconds."
            handler.postDelayed({ stopSelf() }, TimeUnit.SECONDS.toMillis(30))
        } catch (_: Exception) { stopSelf() }
        return START_NOT_STICKY
    }
    private fun capture() {
        if (!requested) return
        try {
            val reader = images ?: return
            reader.acquireLatestImage()?.close()
            reader.setOnImageAvailableListener({ source ->
                if (!requested || getSystemService(KeyguardManager::class.java).isDeviceLocked) {
                    stopSelf()
                    return@setOnImageAvailableListener
                }
                runCatching {
                    source.acquireLatestImage()?.use { frame ->
                        val plane = frame.planes[0]
                        val buffer = plane.buffer
                        val stride = frame.width * plane.pixelStride
                        val pixels = ByteBuffer.allocate(stride * frame.height)
                        for (row in 0 until frame.height) {
                            val offset = row * plane.rowStride
                            buffer.limit(offset + stride).position(offset)
                            pixels.put(buffer)
                        }
                        val bitmap = Bitmap.createBitmap(frame.width, frame.height, Bitmap.Config.ARGB_8888)
                        pixels.rewind()
                        bitmap.copyPixelsFromBuffer(pixels)
                        snapshot.value = Source("Screen snapshot", data = bitmap.jpeg(), image = true)
                    }
                }
                requested = false
                stopSelf()
            }, handler)
            // Ask the compositor for a fresh frame even when the shared window is static.
            display?.surface = null
            display?.surface = reader.surface
        } catch (_: Exception) { stopSelf() }
    }
    override fun onDestroy() {
        status.value = ""
        handler.removeCallbacksAndMessages(null)
        display?.release()
        images?.close()
        projection?.stop()
        super.onDestroy()
    }
}
