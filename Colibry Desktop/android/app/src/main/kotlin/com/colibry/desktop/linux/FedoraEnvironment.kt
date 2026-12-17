package com.colibry.desktop.linux

import android.content.Context
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.os.StatFs
import android.system.Os
import android.system.OsConstants
import java.io.File
import java.io.EOFException
import java.io.IOException
import java.nio.file.FileVisitResult
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.SimpleFileVisitor
import java.nio.file.StandardCopyOption
import java.nio.file.attribute.BasicFileAttributes
import java.nio.file.attribute.PosixFilePermission
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** App-private, single-owner Fedora operations. This does not use a separate Android app. */
internal class FedoraEnvironment(
    private val context: Context,
    val distro: LinuxDistro,
    private val busyDistro: MutableStateFlow<LinuxDistro?>,
) {
    data class Status(
        val installed: Boolean,
        val graphicsInstalled: Boolean,
        val hasData: Boolean,
        val operation: String? = null,
        val output: String = "",
        val error: String? = null,
        val progressLabel: String? = null,
        val progressPercent: Double? = null,
    )

    private val home = File(context.filesDir, distro.id)
    private val privateTemp = File(context.cacheDir, distro.id)
    private val storagePreferences = context.getSharedPreferences("linux-storage", Context.MODE_PRIVATE)
    val storageBudgetGiB get() = storagePreferences.getInt(distro.id, 0)
    fun setStorageBudgetGiB(value: Int) {
        require(value in 0..1024)
        storagePreferences.edit().putInt(distro.id, value).apply()
    }

    suspend fun measureStorageBytes(): Long? = withContext(Dispatchers.IO) { allocatedBytes() }

    private fun allocatedBytes(): Long? {
        if (!home.exists()) return 0L
        val counter = ProcessBuilder("/system/bin/du", "-sk", home.absolutePath)
            .redirectErrorStream(true).start()
        return counter.inputStream.bufferedReader().use { reader ->
            val size = reader.lineSequence().lastOrNull()?.substringBefore('\t')?.trim()?.toLongOrNull()
            if (counter.waitFor() == 0) size?.times(1024L) else null
        }
    }

    private fun checkStorageBudget() {
        val cap = storageBudgetGiB
        if (cap == 0) return
        val used = allocatedBytes() ?: return
        check(used < cap * 1_073_741_824L) {
            "${distro.title} has reached its $cap GiB storage budget. Raise it in recovery or free space using the recovery shell."
        }
    }
    private val alias = distro.alias
    private val desktopMarker = when (distro) {
        LinuxDistro.LUBUNTU -> "lxqt-desktop-v1"
        LinuxDistro.ALPINE_TINY -> "tiny-desktop-v1"
        else -> "xfce-desktop-v2"
    }
    private val desktopPrograms = listOf(distro.server, "dbus-run-session", "dbus-uuidgen", "xdpyinfo", "xauth", "xprop") +
        when (distro) {
            LinuxDistro.LUBUNTU -> listOf("startlxqt", "lxqt-session", "lxqt-panel", "openbox", "pcmanfm-qt")
            LinuxDistro.ALPINE_TINY -> listOf("openbox", "xterm")
            else -> listOf("startxfce4", "xfce4-session", "xfwm4", "xfdesktop", "xfce4-panel", "thunar")
        }
    private val runtimeDir = File(context.applicationInfo.nativeLibraryDir)
    private val cli = File(runtimeDir, "libpr-cli.so")
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val processLock = Any()
    private data class ActiveProcess(val process: Process, val pidFile: File)
    private var process: ActiveProcess? = null
    private var graphicsOwner: Any? = null
    @Volatile private var stopRequested = false
    private val output = StringBuilder()
    val supported get() = android.os.Process.is64Bit() && Build.SUPPORTED_64_BIT_ABIS.contains("arm64-v8a") &&
        listOf(cli, File(runtimeDir, "libproot.so"), File(runtimeDir, "libproot-loader.so"))
            .all { it.isFile && it.canExecute() }
    private val mutableStatus = MutableStateFlow(readStatus())
    val status = mutableStatus.asStateFlow()

    private fun readStatus(): Status {
        val installed = File(home, "verified").isFile && rootfs(home).isDirectory
        val graphics = installed && File(home, desktopMarker).isFile &&
            desktopPrograms.all { File(rootfs(home), "usr/bin/$it").isFile }
        return Status(installed, graphics, home.exists())
    }

    fun runCommand(command: String) {
        val text = command.trim()
        if (text.isEmpty() || text.length > 8192 || !readStatus().installed) return
        operate("Running command") { runGuest(home, text) }
    }

    fun updatePackages() = operate("Updating ${distro.title} packages") {
        check(readStatus().installed) { "Install ${distro.title} first" }
        checkStorageBudget()
        val command = when (distro) {
            LinuxDistro.FEDORA -> "exec dnf --assumeyes upgrade --refresh"
            LinuxDistro.LUBUNTU, LinuxDistro.DEBIAN, LinuxDistro.KALI ->
                "apt-get update && DEBIAN_FRONTEND=noninteractive apt-get -y upgrade"
            LinuxDistro.ALPINE, LinuxDistro.ALPINE_TINY -> "exec apk upgrade --update-cache"
            LinuxDistro.MANJARO, LinuxDistro.ARCH_ARM -> "exec pacman -Syu --noconfirm"
            LinuxDistro.OPENSUSE -> "exec zypper --non-interactive update"
        }
        runGuest(home, command)
    }

    fun prepareDesktop(repair: Boolean = false, complete: (String?) -> Unit = {}): Boolean =
        operate(SETUP_OPERATION, complete) {
            val state = readStatus()
            if (!state.graphicsInstalled || repair) {
                checkStorageBudget()
                requireSpace(distro.storageGb * 1_000_000_000L)
                if (!state.installed) {
                    // Promote only the verified base first. If DNF or the
                    // desktop self-test later fails, keep that base and its
                    // downloaded packages so retry can continue in place.
                    stageEnvironment { stage ->
                        setSetupProgress("Downloading and extracting ${distro.title} base", null)
                        val layer = File(stage, "usr/var/lib/pr/dlcache/sha256_" +
                            "${distro.layerDigest}.partial")
                        val completed = File(layer.parentFile, layer.name.removeSuffix(".partial"))
                        runCli(stage, listOf("install", distro.image, "--override-alias", alias),
                            progressLayer = layer to completed)
                        setSetupProgress("Verifying ${distro.title} base", null)
                        verify(stage)
                    }
                }
                setSetupProgress("Preparing desktop packages", null)
                installGraphicalPackages(home)
            }
        }

    private fun installGraphicalPackages(base: File) {
        val marker = File(base, desktopMarker)
        Files.deleteIfExists(marker.toPath())
        withPrivateStage { directory ->
            copyDesktopScript(directory)
            try {
                runCli(base, login("exec /bin/sh /run/colibry/start.sh --prepare ${distro.id}", "${directory.absolutePath}:/run/colibry"))
            } catch (error: IOException) {
                throw desktopError(directory, error)
            } catch (error: IllegalStateException) {
                throw desktopError(directory, error)
            }
        }
        runGuest(base, desktopPrograms.joinToString(" && ") { "command -v $it" })
        checkActive()
        marker.createNewFile()
    }

    private fun copyDesktopScript(directory: File) {
        context.assets.open("fedora-desktop.sh").bufferedReader().use { script ->
            File(directory, "start.sh").writeText(script.readText().replace("\r\n", "\n"))
        }
    }

    private fun desktopError(directory: File, error: Exception): IOException {
        val failure = File(directory, "failure")
        val iconCrash = synchronized(output) {
            output.contains("default_icon_at_size") && output.contains("assertion failed: (base)")
        }
        val reason = when {
            iconCrash -> "Xfce stopped while loading its fallback icon. Repair the desktop in the Linux panel."
            failure.isFile -> failure.bufferedReader().use { it.readLine() }
            else -> null
        }
        val detail = reason ?: error.message
            ?: "The display stream ended unexpectedly. Open ${distro.title} recovery to see the guest output."
        return IOException("${distro.title}: $detail", error)
    }

    fun export(destination: Uri) = operate("Exporting Fedora") {
        check(readStatus().installed) { "Install ${distro.title} first" }
        withPrivateStage { stage ->
            val archive = File(stage, "backup.tar.xz")
            runCli(home, listOf("backup", alias, "--output", archive.absolutePath))
            require(archive.isFile && archive.length() in 1..MAX_BACKUP_BYTES) { "Invalid or oversized backup" }
            val stream = context.contentResolver.openOutputStream(destination, "wt")
                ?: throw IOException("Could not open the chosen backup destination")
            stream.use { target -> archive.inputStream().use { copy(it, target) } }
        }
    }

    fun import(source: Uri) = operate("Importing Fedora") {
            check(!readStatus().installed) { "Import requires an empty ${distro.title} environment" }
        requireSpace(1_000_000_000L)
        withPrivateStage { temporary ->
            val archive = File(temporary, "backup.tar.xz")
            val stream = context.contentResolver.openInputStream(source)
                ?: throw IOException("Could not read the chosen backup")
            stream.use { input -> archive.outputStream().use { copy(input, it) } }
            stageEnvironment { stage ->
                runCli(stage, listOf("restore", archive.absolutePath))
                val restored = File(stage, "usr/var/lib/pr/containers")
                check(restored.listFiles()?.filter { it.isDirectory }?.map { it.name } == listOf(alias) &&
                    rootfs(stage).isDirectory) { "Choose a single ${distro.title} backup exported by Colibry" }
                verify(stage)
                // Backups carry guest data, not the host's desktop-readiness marker.
                // First open verifies and completes the restored guest in place.
            }
        }
    }

    fun remove() = operate("Removing ${distro.title}") {
        checkActive()
        val discarded = File(context.filesDir, ".${distro.id}-removed")
        deleteDirectory(discarded)
        if (home.exists()) {
            Files.move(home.toPath(), discarded.toPath(), StandardCopyOption.ATOMIC_MOVE)
            deleteDirectory(discarded)
        }
    }

    fun startGraphics(owner: Any, width: Int, height: Int, client: (File, Process) -> Unit,
        preferDisplayAudio: Boolean = false, complete: (String?) -> Unit): Boolean {
        require(LinuxViewportSize(width, height).isSupported)
        if (graphicsOwner != null) return false
        graphicsOwner = owner
        val started = operate(GRAPHICAL_OPERATION, { error ->
            if (graphicsOwner === owner) graphicsOwner = null
            complete(error)
        }) {
            check(readStatus().graphicsInstalled) { "Install ${distro.title} graphical apps first" }
            checkStorageBudget()
            val directory = Files.createTempDirectory(context.cacheDir.toPath(), "fd-").toFile()
            try {
                val temp = File(directory, "tmp")
                check(temp.mkdir())
                val bind = "${directory.absolutePath}:/run/colibry"
                copyDesktopScript(directory)
                val display = 80 + java.security.SecureRandom().nextInt(100)
                val guest = startProcess(home, login(
                    "exec /bin/sh /run/colibry/start.sh :$display ${width}x$height ${distro.id} --audio", bind), temp)
                val log = Thread({ runCatching { readOutput(guest.process.inputStream) } }, "fedora-graphics-log")
                    .apply { isDaemon = true; start() }
                try {
                    guest.process.outputStream.close()
                    GuestAudioOutput(context, File(directory, "audio.pcm"), preferDisplayAudio) { issue ->
                        if (!stopRequested) appendOutput("\nAndroid audio: $issue\n")
                    }.use {
                        client(File(directory, "rfb"), guest.process)
                    }
                } catch (error: Exception) {
                    if (error is CancellationException) throw error
                    if (error is EOFException || error is IOException) {
                        // Xvnc may close before the startup script publishes its failure or logout.
                        guest.process.waitFor(750, TimeUnit.MILLISECONDS)
                    }
                    if (!File(directory, "logged-out").isFile) throw desktopError(directory, error)
                } finally {
                    try {
                        terminate(guest)
                        log.join(750)
                    } finally {
                        clearProcess(guest)
                    }
                }
            } finally {
                deleteDirectory(directory)
            }
        }
        if (!started && graphicsOwner === owner) graphicsOwner = null
        return started
    }

    fun ownsGraphics(owner: Any): Boolean = graphicsOwner === owner && status.value.operation == GRAPHICAL_OPERATION

    fun stopGraphics(owner: Any) {
        if (ownsGraphics(owner)) stop()
    }

    fun stop() {
        if (mutableStatus.value.operation == null) return
        stopRequested = true
        // Capture only this operation's child. A delayed stop must never
        // terminate the next operation after the current one has completed.
        val child = synchronized(processLock) { process } ?: return
        scope.launch(Dispatchers.IO) { terminate(child) }
    }

    private fun operate(title: String, complete: (String?) -> Unit = {}, operation: () -> Unit): Boolean {
        if (!supported || !busyDistro.compareAndSet(null, distro)) return false
        stopRequested = false
        synchronized(output) { output.clear() }
        mutableStatus.value = readStatus().copy(operation = title)
        scope.launch {
            val failure = withContext(Dispatchers.IO) {
                try {
                    operation()
                    null
                } catch (_: CancellationException) {
                    null
                } catch (error: Exception) {
                    if (stopRequested) null else error.message ?: "${distro.title} operation failed"
                }
            }
            mutableStatus.value = readStatus().copy(output = synchronized(output) { output.toString() }, error = failure)
            busyDistro.compareAndSet(distro, null)
            complete(failure)
        }
        return true
    }

    private fun stageEnvironment(operation: (File) -> Unit) {
        check(!home.exists()) { "Remove the incomplete ${distro.title} environment before trying again" }
        val staged = Files.createTempDirectory(context.filesDir.toPath(), ".${distro.id}-setup-").toFile()
        withCleanup(staged) {
            operation(staged)
            checkActive()
            File(staged, "verified").writeText("1\n")
            Files.move(staged.toPath(), home.toPath(), StandardCopyOption.ATOMIC_MOVE)
        }
    }

    private fun verify(stage: File) {
        check(rootfs(stage).isDirectory) { "${distro.title} root filesystem was not installed" }
        runGuest(stage, """test "${'$'}(uname -m)" = aarch64 && grep -Eq '^ID="?(${distro.osReleaseIds})"?${'$'}' /etc/os-release""")
    }

    private fun withPrivateStage(operation: (File) -> Unit) {
        check(privateTemp.mkdirs() || privateTemp.isDirectory)
        val stage = Files.createTempDirectory(privateTemp.toPath(), "transfer-").toFile()
        withCleanup(stage) { operation(stage) }
    }

    /** Do not replace the real setup error with a later staging-cleanup error. */
    private inline fun withCleanup(directory: File, operation: () -> Unit) {
        var failure: Throwable? = null
        try {
            operation()
        } catch (error: Throwable) {
            failure = error
            throw error
        } finally {
            try {
                deleteDirectory(directory)
            } catch (cleanup: Exception) {
                if (failure != null) {
                    failure.addSuppressed(cleanup)
                    synchronized(output) {
                        output.append("\nSetup cleanup also failed: ")
                            .append(cleanup.message ?: cleanup.javaClass.simpleName)
                            .append('\n')
                    }
                } else {
                    throw IOException("Could not clean the temporary Linux staging directory: ${cleanup.message}", cleanup)
                }
            }
        }
    }

    private fun copy(source: java.io.InputStream, target: java.io.OutputStream) {
        val buffer = ByteArray(64 * 1024)
        var total = 0L
        while (true) {
            checkActive()
            val size = source.read(buffer)
            if (size < 0) break
            total += size
            require(total <= MAX_BACKUP_BYTES) { "${distro.title} backups are limited to 16 GiB" }
            target.write(buffer, 0, size)
        }
        require(total > 0) { "Backup is empty" }
    }

    private fun requireSpace(bytes: Long) {
        check(StatFs(context.filesDir.absolutePath).availableBytes >= bytes) {
            "Free at least ${bytes / 1_000_000_000L} GB of internal storage first"
        }
    }

    private fun rootfs(base: File) = File(base, "usr/var/lib/pr/containers/$alias/rootfs")
    private fun login(command: String, bind: String? = null) = buildList {
        addAll(listOf("login", alias, "--isolated"))
        if (bind != null) addAll(listOf("--custom-bind", bind))
        addAll(listOf("--", command))
    }
    private fun runGuest(base: File, command: String) = runCli(base, login(command))

    private fun setSetupProgress(label: String, percentage: Double?) {
        while (true) {
            val current = mutableStatus.value
            if (current.operation != SETUP_OPERATION) return
            val next = current.copy(progressLabel = label, progressPercent = percentage)
            if (mutableStatus.compareAndSet(current, next)) return
        }
    }

    private fun runCli(base: File, arguments: List<String>, progressLayer: Pair<File, File>? = null) {
        val child = startProcess(base, arguments)
        val running = child.process
        val monitor = progressLayer?.let { (partial, completed) ->
            Thread({
                var downloading = false
                while (running.isAlive && !stopRequested) {
                    if (partial.isFile) {
                        downloading = true
                        setSetupProgress("${distro.title} base download", (partial.length().toDouble() * 100.0 / distro.layerBytes).coerceIn(0.0, 100.0))
                    } else if (downloading && completed.isFile) {
                        setSetupProgress("Extracting ${distro.title} base", null)
                        break
                    }
                    try { Thread.sleep(250) } catch (_: InterruptedException) { break }
                }
            }, "fedora-download-progress").apply { isDaemon = true; start() }
        }
        try {
            running.outputStream.close()
            readOutput(running.inputStream)
            val code = running.waitFor()
            checkActive()
            check(code == 0) { "${distro.title} exited with status $code. See the output below." }
        } finally {
            if (running.isAlive) terminate(child)
            monitor?.interrupt()
            monitor?.join(500)
            clearProcess(child)
        }
    }

    private fun startProcess(base: File, args: List<String>, tmp: File = File(base, "tmp")): ActiveProcess {
        val prefix = File(base, "usr")
        val userHome = File(base, "home")
        listOf(prefix, userHome, tmp).forEach { check(it.mkdirs() || it.isDirectory) }
        val connectivity = context.getSystemService(ConnectivityManager::class.java)
        val dns = connectivity?.getLinkProperties(connectivity.activeNetwork)?.dnsServers.orEmpty()
        return synchronized(processLock) {
            checkActive()
            check(process == null) { "Another Linux operation is still running." }
            val pidFile = File.createTempFile("child-", ".pid", tmp)
            val argv = listOf(
                "/system/bin/sh", "-c", """printf '%s\n' "${'$'}${'$'}" > "${'$'}1" || exit; shift; exec "${'$'}@" """,
                "colibry-fedora", pidFile.absolutePath, cli.absolutePath,
            ) + args
            val builder = ProcessBuilder(argv).directory(base).redirectErrorStream(true)
            builder.environment().apply {
                put("APP_PREFIX", prefix.absolutePath)
                put("APP_HOME", userHome.absolutePath)
                put("APP_PACKAGE", context.packageName)
                put("APP_DNS_SERVERS", dns.mapNotNull { it.hostAddress }.joinToString(","))
                put("HOME", userHome.absolutePath)
                put("PATH", "/system/bin:/system/xbin")
                put("TMPDIR", tmp.absolutePath)
                put("PROOT_TMP_DIR", tmp.absolutePath)
                put("PROOT_NO_SECCOMP", "1")
                put("TERM", "dumb")
            }
            try {
                ActiveProcess(builder.start(), pidFile).also { process = it }
            } catch (error: Exception) {
                pidFile.delete()
                throw error
            }
        }
    }

    private fun clearProcess(running: ActiveProcess) = synchronized(processLock) {
        if (process === running) {
            running.pidFile.delete()
            process = null
        }
    }

    private fun checkActive() {
        if (stopRequested) throw CancellationException()
    }

    private fun readOutput(stream: java.io.InputStream) {
        val progress = FedoraProgress(::setSetupProgress)
        stream.reader().use { reader ->
            val buffer = CharArray(2048)
            while (true) {
                val size = reader.read(buffer)
                if (size < 0) break
                progress.accept(buffer, size)
                appendOutput(String(buffer, 0, size))
            }
        }
    }

    private fun appendOutput(text: String) = synchronized(output) {
        text.forEach { if (it >= ' ' || it == '\n' || it == '\t') output.append(it) }
        if (output.length > 32_768) output.delete(0, output.length - 32_768)
        val log = output.toString()
        while (true) {
            val snapshot = mutableStatus.value
            if (snapshot.operation == null || mutableStatus.compareAndSet(snapshot, snapshot.copy(output = log))) break
        }
    }

    private fun terminate(child: ActiveProcess) = synchronized(child) {
        val running = child.process
        if (!running.isAlive) return@synchronized
        runCatching { running.outputStream.close() }
        if (running.waitFor(500, TimeUnit.MILLISECONDS)) return@synchronized
        val pid = runCatching { child.pidFile.readText().trim().toIntOrNull() }.getOrNull()
        // Signal the guest shell first so PRoot can reap its tracees.
        val children = runCatching { File("/proc/$pid/task/$pid/children").readText().trim().split(' ') }
            .getOrDefault(emptyList()).mapNotNull(String::toIntOrNull)
        children.forEach { child -> runCatching { Os.kill(child, OsConstants.SIGTERM) } }
        if (running.waitFor(1, TimeUnit.SECONDS)) return@synchronized
        if (pid != null && children.isNotEmpty() && running.isAlive) runCatching { Os.kill(pid, OsConstants.SIGQUIT) }
        else running.destroy()
        if (running.waitFor(1, TimeUnit.SECONDS)) return@synchronized
        running.destroyForcibly()
        running.waitFor(1, TimeUnit.SECONDS)
    }

    private fun deleteDirectory(root: File) {
        if (!Files.exists(root.toPath(), java.nio.file.LinkOption.NOFOLLOW_LINKS)) return
        Files.walkFileTree(root.toPath(), object : SimpleFileVisitor<Path>() {
            private fun makeWritable(dir: Path) {
                // Fedora packages may create read-only directories. The app
                // owns the files but needs write/search permission on their
                // parent to delete them. walkFileTree does not follow symlinks.
                val permissions = Files.getPosixFilePermissions(dir, java.nio.file.LinkOption.NOFOLLOW_LINKS).toMutableSet()
                if (permissions.addAll(setOf(PosixFilePermission.OWNER_READ, PosixFilePermission.OWNER_WRITE,
                        PosixFilePermission.OWNER_EXECUTE))) {
                    Files.setPosixFilePermissions(dir, permissions)
                }
            }
            override fun preVisitDirectory(dir: Path, attrs: BasicFileAttributes): FileVisitResult {
                makeWritable(dir)
                return FileVisitResult.CONTINUE
            }
            override fun visitFileFailed(file: Path, error: IOException): FileVisitResult {
                // The walker opens a directory before preVisitDirectory. A
                // mode-000 directory therefore needs a retry after chmod.
                if (!Files.isDirectory(file, java.nio.file.LinkOption.NOFOLLOW_LINKS)) throw error
                makeWritable(file)
                Files.walkFileTree(file, this)
                return FileVisitResult.CONTINUE
            }
            override fun visitFile(file: Path, attrs: BasicFileAttributes): FileVisitResult {
                Files.delete(file)
                return FileVisitResult.CONTINUE
            }
            override fun postVisitDirectory(dir: Path, error: IOException?): FileVisitResult {
                if (error != null) throw error
                Files.delete(dir)
                return FileVisitResult.CONTINUE
            }
        })
    }

    companion object {
        private const val MAX_BACKUP_BYTES = 16L * 1024 * 1024 * 1024
        const val GRAPHICAL_OPERATION = "Running Linux desktop"
        const val SETUP_OPERATION = "Preparing Linux desktop"
    }
}
