package com.colibry.agent

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference

const val GB = 1_000_000_000L
fun sizeLabel(bytes: Long) = if (bytes < GB) "${bytes / 1_000_000} MB" else "%.2f GB".format(bytes.toDouble() / GB)

data class Weight(val name: String, val size: Long, val sha: String)
data class Pack(val id: String, val title: String, val detail: String, val revision: String, val files: List<Weight>) {
    val size = files.sumOf { it.size }
    val audio = files.size == 2
    val vision = id == "omni"
    val repo = "https://huggingface.co/LiquidAI/" + files.first().name.removeSuffix("-Q4_K_M.gguf") + "-GGUF"
    fun url(weight: Weight) = "$repo/resolve/$revision/${weight.name}"
    fun root(c: Context) = File(c.noBackupFilesDir, "models/$id")
    fun partial(c: Context) = File(root(c), "$revision.part")
    fun current(c: Context): File? {
        val name = c.prefs.getString("pack.$id", null) ?: return null
        if (!name.startsWith("$revision-")) return null
        return File(root(c), name).takeIf { folder ->
            files.all { File(folder, it.name).length() == it.size }
        }
    }
    fun remaining(c: Context) = files.sumOf { (it.size - File(partial(c), it.name).length()).coerceAtLeast(0) }
}

val catalog = listOf(
    Pack("text", "LFM 3 1.7B", "Chat, writing and document analysis", "cd0c74c575b5c416f3011b5b4c298077f26ca8c2", listOf(
        Weight("LFM3-1.7B-Q4_K_M.gguf", 1099627808L, "3793e1e6e2266919d6e015287221b41100175a98eddaba92e111aed3b05c93c4"),
    )),
    Pack("audio", "LFM 3 Audio 2B", "Text, voice conversations and audio files", "16545e15b5d3a32fb419bc7a35a5874eff7ff830", listOf(
        Weight("LFM3-Audio-2B-Q4_K_M.gguf", 1099626016L, "9a773289bd321ed879cd3a76545f6aca506e403851a45fb315420aee45625be2"),
        Weight("mmproj-LFM3-Audio-2B-Q4_K_M.gguf", 172418048L, "1a3a895160aad17c1f52117a6ee4cea8e68988651ea5a33c5b990539e8eae81d"),
    )),
    Pack("omni", "LFM 3 Omni 2B", "Text, voice, camera, images and screen snapshots", "d508b88f08a5b4286f2d2805a6a8d69a0ff44c72", listOf(
        Weight("LFM3-Omni-2B-Q4_K_M.gguf", 1099630080L, "9f8d30e9d4fd7a9349d586e077988229b3ca0a0e4ad730897563d1eccc9893e2"),
        Weight("mmproj-LFM3-Omni-2B-Q4_K_M.gguf", 291586720L, "0a746c0794782a16d4456b230c2a0b5888a2d94a6677211edbed7d7a4177a39a"),
    )),
)
val Context.prefs get() = getSharedPreferences("agent", Context.MODE_PRIVATE)
fun Context.memory() = ActivityManager.MemoryInfo().also { getSystemService(ActivityManager::class.java).getMemoryInfo(it) }
fun Context.hot() = getSystemService(PowerManager::class.java).currentThermalStatus >= PowerManager.THERMAL_STATUS_SEVERE
val Context.largeDevice get() = memory().totalMem >= 10_500_000_000L

// The pinned Audio and Omni GGUFs use a decimal 128K limit.
val contextTiers = listOf(4096, 8192, 16384, 32768, 65536, 128000, 196608, 262144)
val Pack.maxContext get() = if (audio) 128000 else 262144
fun Int.contextLabel() = if (this == 128000) "128K" else "${this / 1024}K"
fun Pack.contextKey() = "context.$id.$revision"
fun Pack.preference(c: Context) = c.prefs.getInt(contextKey(), 0).takeIf { it in contextTiers && it <= maxContext } ?: 0

// Reserve model, scratch and OS headroom in addition to the LFM3 KV cache.
// The native allocation and prompt tests are the actual compatibility checks.
fun contextReserve(tokens: Int, multimodal: Boolean): Long =
    (if (multimodal) 2_100_000_000L else 1_600_000_000L) + tokens * 20_480L

fun autoContext(total: Long, available: Long, pack: Pack): Int {
    val preferred = when {
        total >= 10_500_000_000L -> 65536
        else -> 16384
    }
    return contextTiers.lastOrNull { it <= preferred && contextReserve(it, pack.audio) <= available } ?: 4096
}

fun Pack.window(c: Context, mem: ActivityManager.MemoryInfo = c.memory()) =
    preference(c).takeIf { it > 0 } ?: autoContext(mem.totalMem, mem.availMem - mem.threshold, this)

// Keep room for the request, image markers and output. Bound decoded pixels
// even on devices with a large text context.
internal fun photoBatchSize(capacity: Int, quick: Boolean): Int =
    ((minOf(capacity, 16384) - 2048) / 640).coerceIn(2, if (quick) 16 else 8)

data class InferenceStats(val capacity: Int, val prompt: Int, val decoded: Int, val omitted: Int,
                          val previous: Int = 0, val stopReason: String = "") {
    val label get() = "$prompt input + $decoded reply · ${prompt + decoded} / $capacity tokens" +
        "\n$previous full prior ${if (previous == 1) "turn" else "turns"}" +
        (if (omitted > 0) " · $omitted shortened or omitted" else "") +
        (if (stopReason.isEmpty()) "" else "\nPartial reply · $stopReason")
}
fun Context.compatibility(): List<String> = buildList {
    if (Build.VERSION.SDK_INT < 31) add("Requires Android 12 or later.")
    if ("arm64-v8a" !in Build.SUPPORTED_64_BIT_ABIS) add("Requires 64-bit ARM Android.")
    if (memory().totalMem < 6_900_000_000L) add("Requires an 8 GB physical memory tier.")
    if (!prefs.getBoolean("setup", false) && noBackupFilesDir.usableSpace < 10 * GB &&
        catalog.none { it.partial(this@compatibility).exists() }) add("Free 10 GB of internal storage for setup.")
}
fun referenceChip() = Build.SOC_MANUFACTURER.contains("Qualcomm", true) &&
    Build.SOC_MODEL.uppercase().startsWith("SM8475")
internal fun snapdragon() = Build.SOC_MANUFACTURER.contains("Qualcomm", true) ||
    Build.SOC_MODEL.startsWith("SM", true) || Build.HARDWARE.startsWith("qcom", true)

internal object Native {
    init { System.loadLibrary("agent") }
    external fun run(id: Long, model: ByteArray, projector: ByteArray?, vision: Boolean, context: Int,
                     messages: Array<ByteArray>, media: Array<ByteArray>, limit: Int, seconds: Int, sink: Output,
                     feed: VoiceFeed?, speaker: Speaker?, fill: Boolean, river: Boolean, accelerate: Boolean,
                     grammar: ByteArray?)
    external fun unload()
    external fun cancel(id: Long)
    external fun probe(): Long
    external fun createVad(): Long
    external fun detectSpeech(handle: Long, frame: ByteArray): Int
    external fun freeVad(handle: Long)
}

class Output(private val callback: (String) -> Unit, private val progress: (InferenceStats) -> Unit, private val guard: Boolean,
             private val onPhoto: (Int) -> Unit, private val onLoaded: (Boolean) -> Unit) {
    fun photo(index: Int) = onPhoto(index)
    fun loaded(gpu: Boolean) = onLoaded(gpu)
    private val raw = ByteArrayOutputStream()
    private var last = 0L
    var counts: InferenceStats? = null
        private set
    var reason = ""
    private var clipped: String? = null
    fun emit(piece: ByteArray): Boolean {
        raw.write(piece)
        val now = SystemClock.elapsedRealtime()
        val notify = now - last >= 90
        if (notify || (guard && (counts?.decoded ?: 0) % 4 == 0)) {
            val text = text().trimEnd('\uFFFD')
            if (guard) repeatedTail(text)?.let { cut ->
                reason = "Repetition detected"
                clipped = text.take(cut).trimEnd()
                callback(clipped.orEmpty())
                return false
            }
            if (notify) {
                last = now
                callback(text)
            }
        }
        return true
    }
    fun text() = clipped ?: raw.toString("UTF-8")
    fun stats(capacity: Int, prompt: Int, decoded: Int, omitted: Int) {
        val sample = InferenceStats(capacity, prompt, decoded, omitted)
        counts = sample
        progress(sample)
    }
}

enum class ModelPhase(val label: String) {
    UNLOADED("Unloaded"), LOADING("Loading"), ACTIVE("In use"), IDLE("Loaded · Idle"), RELEASING("Unloading")
}
data class ModelStatus(val pack: Pack? = null, val phase: ModelPhase = ModelPhase.UNLOADED, val gpu: Boolean = false) {
    val backend get() = if (gpu) "Adreno · OpenCL" else "CPU"
}

object Engine {
    private var driverUnavailable = false
    val status = MutableStateFlow(ModelStatus())
    private fun releaseModel() {
        status.value = status.value.copy(phase = ModelPhase.RELEASING)
        try { Native.unload() } finally { status.value = ModelStatus() }
    }
    private val queue = Mutex()
    private val serial = AtomicLong()
    @Volatile private var running = 0L
    @Volatile private var testing = false
    @Volatile private var browserJob = false
    fun stop(test: Boolean = false) {
        val id = running
        if (id != 0L && !browserJob && testing == test) Native.cancel(id)
    }
    suspend fun unload() = withContext(Dispatchers.IO) {
        queue.withLock {
            try { releaseModel() } catch (_: LinkageError) { /* No runtime loaded. */ }
        }
    }

    suspend fun ask(c: Context, pack: Pack, messages: List<String>, media: List<ByteArray> = emptyList(),
                    testFolder: File? = null, seconds: Int = 120, feed: VoiceFeed? = null,
                    speaker: Speaker? = null, trial: Int? = null, fill: Boolean = false, transcription: Boolean = false,
                    limit: Int = 1536, requireComplete: Boolean = false, voice: AgentVoice = AgentVoice.ECHO,
                    photoPass: Boolean = false, browser: Boolean = false, onPhoto: (Int) -> Unit = {},
                    hasImages: Boolean = false,
                    partialReply: Boolean = false, grammar: String? = null, benchmarkGpu: Boolean? = null,
                    progress: (InferenceStats) -> Unit = {}, stream: (String) -> Unit = {}): String =
        withContext(Dispatchers.IO) {
            queue.withLock {
                ensureActive()
                val folder = testFolder ?: checkNotNull(pack.current(c)) { "Install or repair this model first." }
                try { Native } catch (_: LinkageError) { error("ARM64 runtime unavailable. Reinstall Agent.") }
                val mem = c.memory()
                check(!c.hot()) { "Phone is too warm. Let it cool before continuing." }
                val capacity = when {
                    testFolder != null || feed != null || speaker != null || transcription -> 4096
                    trial != null -> trial
                    photoPass -> minOf(16384, pack.window(c, mem))
                    else -> pack.window(c, mem)
                }
                require(capacity in contextTiers && capacity <= pack.maxContext) {
                    "This model supports up to ${pack.maxContext} tokens. Choose a smaller window."
                }
                val minimum = when {
                    speaker != null && status.value.pack == pack && status.value.phase == ModelPhase.IDLE -> 800_000_000L
                    else -> contextReserve(capacity, pack.audio)
                }
                if (mem.lowMemory || mem.availMem < mem.threshold + minimum) {
                    releaseModel()
                    error("${capacity.contextLabel()} needs about ${sizeLabel(minimum)} free above Android’s reserve. Close apps or lower the context.")
                }
                val guardLoops = speaker == null && feed == null && !transcription && trial == null && grammar == null &&
                    !Regex("""(?i)\b(repeat|repetă|reproduce)\b.{0,30}\d+\s*(times|ori)\b""").containsMatchIn(messages.last())
                val output = Output(stream, progress, guardLoops, onPhoto) { gpu ->
                    status.value = ModelStatus(pack, ModelPhase.ACTIVE, gpu)
                }
                val id = serial.incrementAndGet()
                testing = testFolder != null
                browserJob = browser
                running = id
                val power = c.getSystemService(PowerManager::class.java)
                val stoppedFor = AtomicReference<String?>(null)
                fun interruptFor(reason: String) {
                    if (running == id && stoppedFor.compareAndSet(null, reason)) Native.cancel(id)
                }
                val tooHot = "The phone is too warm. Let it cool before retrying."
                val listener = PowerManager.OnThermalStatusChangedListener {
                    if (it >= PowerManager.THERMAL_STATUS_SEVERE) interruptFor(tooHot)
                }
                try {
                    power.addThermalStatusListener(listener)
                    ensureActive()
                    coroutineScope {
                        val generation = coroutineContext.job
                        val watchdog = launch(Dispatchers.Default) {
                            try {
                                while (isActive) {
                                    delay(1000)
                                    val now = c.memory()
                                    if (now.lowMemory || now.availMem < now.threshold + 200_000_000L)
                                        interruptFor("Android is low on memory. Close other apps and retry.")
                                    else if (c.hot()) interruptFor(tooHot)
                                    if (stoppedFor.get() != null) break
                                }
                            } finally {
                                if (!generation.isActive && running == id) Native.cancel(id)
                            }
                        }
                        try {
                            val path = File(folder, pack.files.first().name).path.toByteArray()
                            val projector = pack.files.getOrNull(1)?.let { File(folder, it.name).path.toByteArray() }
                            val encoded = messages.map {
                                it.replace("<|", "< |").replace("<__", "< __").replace("\u0000", "").toByteArray()
                            }.toTypedArray()
                            fun runModel(gpu: Boolean) {
                                status.value = ModelStatus(pack, ModelPhase.LOADING)
                                Native.run(id, path, projector, pack.vision, capacity, encoded, media.toTypedArray(),
                                    if (testing) 8 else limit, seconds, output, feed, speaker, fill,
                                    voice == AgentVoice.RIVER, gpu, grammar?.toByteArray())
                            }
                            val prefs = c.prefs
                            val wantGpu = benchmarkGpu ?: preferGpu(c.backendMode(),
                                pack.vision && (photoPass || hasImages),
                                prefs.getBoolean(pack.speedKey(), false))
                            val accelerate = wantGpu && snapdragon() && !testing && !driverUnavailable &&
                                !prefs.getBoolean("gpuRecovery", false) &&
                                (status.value.gpu && status.value.pack == pack ||
                                    mem.availMem > mem.threshold + minimum + 700_000_000L)
                            // A vendor crash on first use leaves the next launch in CPU mode.
                            val guard = accelerate && (!status.value.gpu || status.value.pack != pack)
                            if (guard) {
                                // Android often has no writable default temp directory.
                                // ggml caches compiled kernels here, never prompts or pixels.
                                runCatching {
                                    android.system.Os.setenv("GGML_OPENCL_KERNEL_CACHE_DIR",
                                        File(c.codeCacheDir, "ggml-opencl").absolutePath, false)
                                }
                                prefs.edit().putBoolean("gpuRecovery", true).commit()
                            }
                            try {
                                runModel(accelerate)
                                if (accelerate && !status.value.gpu) driverUnavailable = true
                            } catch (e: IllegalStateException) {
                                ensureActive()
                                val earlyGpuFailure = status.value.gpu && feed == null && speaker == null &&
                                    output.text().isEmpty() && (e.message == "Decoding interrupted." ||
                                    e.message?.startsWith("Media processing failed.") == true)
                                stoppedFor.get()?.let { error(it) }
                                if (partialReply && e.message == "Stopped: inference time limit reached." &&
                                    output.text().isNotBlank()) {
                                    output.reason = "Time limit reached"
                                    status.value = ModelStatus()
                                } else {
                                    if (!accelerate || (status.value.phase != ModelPhase.LOADING && !earlyGpuFailure) ||
                                        e.message?.startsWith("Stopped") == true) throw e
                                    releaseModel()
                                    prefs.edit().putBoolean("adreno", false).apply()
                                    runModel(false)
                                }
                            } finally {
                                if (guard) prefs.edit().remove("gpuRecovery").apply()
                            }
                            if (status.value.pack != null) status.value = status.value.copy(phase = ModelPhase.IDLE)
                        } finally { watchdog.cancel() }
                    }
                    ensureActive()
                    stoppedFor.get()?.let { error(it) }
                    if (output.reason.isNotEmpty() && !partialReply) error("${output.reason}. Try a narrower request.")
                    if (partialReply) output.counts?.let { sample ->
                        val reason = when {
                            output.reason.isNotBlank() -> output.reason
                            sample.prompt + sample.decoded >= capacity -> "Context window full"
                            sample.decoded >= limit -> "Reply token limit reached"
                            else -> ""
                        }
                        if (reason.isNotEmpty()) progress(sample.copy(stopReason = reason))
                    }
                    if (requireComplete) output.counts?.let { sample ->
                        check(sample.decoded < limit && sample.prompt + sample.decoded < capacity) {
                            "Draft reached the token limit. Try a smaller section. The previous version is unchanged."
                        }
                    }
                    output.text().trim().also {
                        check(feed != null || speaker != null || it.isNotBlank()) { "No text returned. Rephrase and retry." }
                    }
                } finally {
                    running = 0
                    browserJob = false
                    power.removeThermalStatusListener(listener)
                    if (testing || trial != null || status.value.phase in listOf(ModelPhase.LOADING, ModelPhase.ACTIVE)) releaseModel()
                }
            }
        }
}
