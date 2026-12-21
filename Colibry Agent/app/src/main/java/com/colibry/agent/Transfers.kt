package com.colibry.agent

import android.app.*
import android.app.job.*
import android.content.*
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.*
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import okhttp3.Call
import okhttp3.Dns
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

private const val JOB = 2201
private const val CHANNEL = "models"
data class Transfer(val pack: Pack? = null, val message: String = "", val done: Long = 0, val total: Long = 1L)
fun Context.onWifi(): Boolean {
    val cm = getSystemService(ConnectivityManager::class.java)
    return !cm.isActiveNetworkMetered && cm.getNetworkCapabilities(cm.activeNetwork)
        ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
}

object Transfers {
    val state = MutableStateFlow(Transfer())
    // Completion below reports failures without logging signed CDN URLs.
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO + CoroutineExceptionHandler { _, _ -> })
    private val client = OkHttpClient.Builder().followSslRedirects(false)
        .connectTimeout(25, TimeUnit.SECONDS).readTimeout(45, TimeUnit.SECONDS).build()
    @Volatile private var network: Call? = null
    @Volatile private var worker: Job? = null
    private var allowMetered = false

    @Synchronized fun start(c: Context, pack: Pack, mobile: Boolean) {
        if (state.value.pack != null) return
        val total = pack.size
        state.value = Transfer(pack, "Waiting for network", total - pack.remaining(c), total)
        allowMetered = mobile
        try {
            check(c.compatibility().isEmpty()) { "Device requirements not met." }
            if (Build.VERSION.SDK_INT >= 34) {
                val extras = PersistableBundle().apply { putString("id", pack.id); putBoolean("mobile", mobile) }
                val info = JobInfo.Builder(JOB, ComponentName(c, PackJob::class.java))
                    .setRequiredNetworkType(if (mobile) JobInfo.NETWORK_TYPE_ANY else JobInfo.NETWORK_TYPE_UNMETERED)
                    .setEstimatedNetworkBytes(pack.remaining(c).coerceAtLeast(1), 0)
                    .setExtras(extras).setUserInitiated(true).build()
                check(c.getSystemService(JobScheduler::class.java).schedule(info) == JobScheduler.RESULT_SUCCESS)
            } else c.startForegroundService(Intent(c, PackService::class.java).putExtra("id", pack.id))
        } catch (_: Exception) { state.value = Transfer(message = "Could not start transfer. Open Models and retry.") }
    }

    @Synchronized fun pause(c: Context, fromSystem: Boolean = false) {
        if (state.value.pack == null) return
        worker?.cancel()
        network?.cancel()
        Engine.stop(test = true)
        if (worker == null) state.value = Transfer(message = "Download paused.")
        if (!fromSystem && Build.VERSION.SDK_INT >= 34) c.getSystemService(JobScheduler::class.java).cancel(JOB)
    }

    fun notification(c: Context, t: Transfer): Notification {
        val manager = c.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(CHANNEL, "Model downloads", NotificationManager.IMPORTANCE_LOW))
        val open = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        val pause = PendingIntent.getBroadcast(c, JOB, Intent(c, PauseTransfer::class.java), PendingIntent.FLAG_IMMUTABLE)
        return Notification.Builder(c, CHANNEL).setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(t.pack?.title ?: "Agent").setContentText(t.message).setContentIntent(open)
            .setProgress(100, (100 * t.done / t.total).toInt(), false)
            .setOnlyAlertOnce(true).setOngoing(true)
            .addAction(Notification.Action.Builder(null, "Pause", pause).build()).build()
    }

    @Synchronized fun begin(context: Context, pack: Pack, mobile: Boolean = allowMetered, finish: () -> Unit) {
        if (worker != null) return finish()
        val c = context.applicationContext
        val total = pack.size
        state.value = Transfer(pack, "Preparing", total - pack.remaining(c), total)
        worker = scope.launch(start = CoroutineStart.LAZY) {
            var last = 0L
            fun update(label: String, done: Long) {
                val t = Transfer(pack, label, done, total)
                state.value = t
                val now = SystemClock.elapsedRealtime()
                if (now - last >= 1000) {
                    last = now
                    c.getSystemService(NotificationManager::class.java).notify(JOB, notification(c, t))
                }
            }
            installModel(c, pack, mobile, ::update)
        }.also { job ->
            job.invokeOnCompletion { error ->
                synchronized(this) {
                    worker = null
                    network = null
                    state.value = Transfer(message = when (error) {
                        null -> "${pack.title} is ready."
                        is CancellationException -> "Download paused. Resume when ready."
                        is IllegalStateException -> error.message ?: "Check the pack and retry."
                        else -> "Transfer interrupted. Check storage and network, then resume."
                    })
                }
                Handler(Looper.getMainLooper()).post { finish() }
            }
            Handler(Looper.getMainLooper()).post { job.start() }
        }
    }

    private suspend fun installModel(c: Context, pack: Pack, mobile: Boolean, update: (String, Long) -> Unit) =
        coroutineScope {
            val stage = pack.partial(c)
            stage.mkdirs()
            var done = 0L
            for (file in pack.files) {
                ensureActive()
                val part = File(stage, file.name)
                if (part.length() != file.size) {
                    fetch(c, pack, file, part, mobile) { bytes ->
                        update(if (file == pack.files.first()) "Downloading model" else "Downloading projector", done + bytes)
                    }
                }
                update("Verifying ${file.name}", done + file.size)
                verify(file, part)
                done += file.size
            }
            update("Testing local inference", done)
            Engine.ask(c, pack, listOf("Answer briefly.", "Say OK."), testFolder = stage)
            ensureActive()
            val root = pack.root(c)
            val ready = File(root, "${pack.revision}-${System.currentTimeMillis()}")
            val previous = c.prefs.getString("pack.${pack.id}", null)
            check(stage.renameTo(ready)) { "Could not activate the download." }
            val change = c.prefs.edit().putString("pack.${pack.id}", ready.name).putBoolean("setup", true)
            if (catalog.none { it.current(c) != null }) change.putString("selected", pack.id)
            if (!change.commit()) {
                c.prefs.edit().putString("pack.${pack.id}", previous).commit()
                ready.renameTo(stage)
                error("Could not record model installation. Free some space and resume.")
            }
            root.listFiles()?.filter { it != ready }?.forEach { it.deleteRecursively() }
        }

    private suspend fun fetch(c: Context, pack: Pack, file: Weight, part: File, mobile: Boolean,
                              url: String = pack.url(file), report: (Long) -> Unit) {
        val tagFile = File(part.parentFile, "${file.name}.etag")
        val validator = tagFile.takeIf { it.isFile }?.readText()?.takeIf { it.startsWith('"') && it.endsWith('"') }
        var offset = part.length().takeIf { it in 1 until file.size && validator != null } ?: 0L
        repeat(2) {
            currentCoroutineContext().ensureActive()
            check(mobile || c.onWifi()) { "Wi-Fi disconnected. Resume on Wi-Fi or allow mobile data." }
            val remaining = pack.remaining(c)
            check(c.noBackupFilesDir.usableSpace > remaining + 256_000_000L) { "Free more storage before resuming." }
            val request = Request.Builder().url(url).header("Accept-Encoding", "identity").apply {
                if (offset > 0) header("Range", "bytes=$offset-").header("If-Range", validator!!)
            }.build()
            // Bind Wi-Fi-only sockets and DNS to that network. Android may
            // otherwise retry a dropped connection on the cellular default.
            val transport = if (mobile) client else {
                val cm = c.getSystemService(ConnectivityManager::class.java)
                val wifi = checkNotNull(cm.activeNetwork) { "Reconnect to Wi-Fi." }
                val caps = cm.getNetworkCapabilities(wifi)
                check(caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true &&
                    caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)) { "Reconnect to unmetered Wi-Fi." }
                client.newBuilder().socketFactory(wifi.socketFactory).dns(object : Dns {
                    override fun lookup(hostname: String) = wifi.getAllByName(hostname).toList()
                }).build()
            }
            val call = transport.newCall(request)
            network = call
            currentCoroutineContext().ensureActive()
            call.execute().use { r ->
                val tag = r.header("ETag")
                if (r.code == 416 || (r.code == 206 && (offset == 0L || tag != validator ||
                    r.header("Content-Range") != "bytes $offset-${file.size-1}/${file.size}"))) {
                    offset = 0
                    part.delete()
                    tagFile.delete()
                    return@repeat
                }
                check(r.code == 200 || r.code == 206) { "Model host returned HTTP ${r.code}. Retry later." }
                if (r.code == 200) offset = 0L
                val body = checkNotNull(r.body)
                check(body.contentLength() == -1L || body.contentLength() == file.size - offset) { "Unexpected model size." }
                FileOutputStream(part, offset > 0).use { out ->
                    tagFile.writeText(tag.orEmpty())
                    val buffer = ByteArray(128 * 1024)
                    val input = body.byteStream()
                    var last = 0L
                    while (true) {
                        currentCoroutineContext().ensureActive()
                        val n = input.read(buffer)
                        if (n < 0) break
                        check(offset + n <= file.size) { "Unexpected file length." }
                        out.write(buffer, 0, n)
                        offset += n
                        val now = SystemClock.elapsedRealtime()
                        if (now - last > 240) {
                            check(mobile || c.onWifi()) { "Wi-Fi disconnected. Download paused." }
                            report(offset)
                            last = now
                        }
                    }
                    out.fd.sync()
                }
                check(offset == file.size) { "Incomplete transfer. Tap Resume." }
                return
            }
        }
        error("Unable to resume safely. Retry the download.")
    }

    internal suspend fun verify(weight: Weight, file: File) {
        val digest = MessageDigest.getInstance("SHA-256")
        val block = ByteArray(256 * 1024)
        file.inputStream().use { stream ->
            while (true) {
                currentCoroutineContext().ensureActive()
                val n = stream.read(block)
                if (n < 0) break
                digest.update(block, 0, n)
            }
        }
        if (file.length() != weight.size || digest.digest().joinToString("") { "%02x".format(it) } != weight.sha) {
            file.delete()
            error("${weight.name} failed verification. Resume the download in Models.")
        }
    }
}

class PauseTransfer : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Transfers.pause(context)
}

class PackJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        if (Build.VERSION.SDK_INT < 34) return false
        val pack = catalog.find { it.id == params.extras.getString("id") } ?: return false
        setNotification(params, JOB, Transfers.notification(this, Transfer(pack, "Starting download")),
            JOB_END_NOTIFICATION_POLICY_REMOVE)
        Transfers.begin(this, pack, params.extras.getBoolean("mobile")) { jobFinished(params, false) }
        return true
    }
    override fun onStopJob(params: JobParameters): Boolean {
        Transfers.pause(this, fromSystem = true)
        return false
    }
}

class PackService : Service() {
    override fun onBind(intent: Intent?) = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val pack = catalog.find { it.id == intent?.getStringExtra("id") }
        if (pack == null || Transfers.state.value.pack != pack) { stopSelf(startId); return START_NOT_STICKY }
        startForeground(JOB, Transfers.notification(this, Transfers.state.value))
        Transfers.begin(this, pack) { stopSelf(startId) }
        return START_NOT_STICKY
    }
}
