package com.colibry.agent

import android.Manifest
import android.app.KeyguardManager
import android.app.role.RoleManager
import android.content.*
import android.content.pm.PackageManager
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.CalendarContract
import android.provider.Settings
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts.*
import androidx.activity.viewModels
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.*

class MainActivity : ComponentActivity() {
    val vm by viewModels<AgentModel>()
    private var afterNotification: (() -> Unit)? = null
    private val notifications = registerForActivityResult(RequestPermission()) {
        afterNotification?.invoke()
        afterNotification = null
    }
    private val recordPermission = registerForActivityResult(RequestPermission()) {
        if (it && !locked()) vm.recordClip() else vm.notice = "Allow microphone access to record."
    }
    private val livePermission = registerForActivityResult(RequestPermission()) {
        if (it && vm.page == Page.LIVE && !locked()) vm.talk()
        else vm.notice = "Allow microphone access to start Live."
    }
    private val picker = registerForActivityResult(OpenMultipleDocuments()) {
        if (it.isNotEmpty()) vm.attachUris(it)
    }
    private val memoryPicker = registerForActivityResult(OpenDocument()) { uri ->
        if (uri != null && uri.scheme == ContentResolver.SCHEME_CONTENT && !locked()) lifecycleScope.launch {
            try {
                val notes = withContext(Dispatchers.IO) {
                    checkNotNull(contentResolver.openInputStream(uri)).use { readMemory(it) }
                }
                if (!locked() && vm.page == Page.SETTINGS) vm.importedMemory = notes
            } catch (_: Exception) {
                vm.notice = "Choose UTF-8 notes or a JSON memory list up to 256 KB and $MEMORY_LIMIT characters."
            }
        }
    }
    fun importMemory() {
        runCatching { memoryPicker.launch(arrayOf("text/*", "application/json")) }
            .onFailure { vm.notice = "No document provider available." }
    }
    private val camera = registerForActivityResult(TakePicturePreview()) { photo ->
        if (photo != null && vm.enabled("camera")) vm.attach(Source("Camera snapshot", data = photo.jpeg(), image = true, origin = "camera"))
    }
    private val projection = registerForActivityResult(StartActivityForResult()) { result ->
        if (result.resultCode == RESULT_OK && result.data != null && vm.page == Page.LIVE && vm.enabled("screen")) {
            runCatching { startForegroundService(Intent(this, SnapshotService::class.java).putExtra("consent", result.data)) }
                .onFailure { vm.notice = "Screen sharing is unavailable." }
        }
    }
    private val save = registerForActivityResult(CreateDocument("text/plain")) { uri ->
        val text = vm.exportText
        vm.exportText = null
        if (uri != null && text != null) lifecycleScope.launch {
            val ok = withContext(Dispatchers.IO) {
                runCatching { checkNotNull(contentResolver.openOutputStream(uri, "wt")).bufferedWriter().use { it.write(text) } }.isSuccess
            }
            vm.notice = if (ok) "Export saved." else "Could not write the export."
        }
    }
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        if (locked()) { finish(); return }
        setContent { AgentScreen(vm, this) }
        if (savedInstanceState == null) receive(intent)
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receive(intent)
    }
    @Suppress("DEPRECATION")
    private fun receive(intent: Intent) {
        if (locked() || intent.action !in setOf(Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE) || vm.busy) return
        val content = runCatching {
            val uris = if (intent.action == Intent.ACTION_SEND_MULTIPLE) {
                intent.getParcelableArrayListExtra<android.os.Parcelable>(Intent.EXTRA_STREAM).orEmpty().filterIsInstance<Uri>()
            } else listOfNotNull(intent.getParcelableExtra<android.os.Parcelable>(Intent.EXTRA_STREAM) as? Uri)
            intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.take(6000).orEmpty() to
                uris.filter { it.scheme == ContentResolver.SCHEME_CONTENT }
        }.getOrNull() ?: return
        if (content.first.isBlank() && content.second.isEmpty()) return
        if (vm.page == Page.LIVE) vm.endLive()
        vm.incoming = content
        if (vm.selected == null) vm.page = Page.MODELS
    }
    override fun onResume() {
        super.onResume()
        vm.visible = true
    }
    fun requestReplyAlerts() {
        if (!prefs.getBoolean("askedReplyAlerts", false)) {
            prefs.edit().putBoolean("askedReplyAlerts", true).apply()
            notificationAccess {}
        }
    }
    override fun onPause() {
        vm.visible = false
        if (vm.page == Page.LIVE) vm.interrupt()
        else if (vm.recording || vm.speaking) vm.stop()
        else if (vm.contextPanel && vm.busy && !isChangingConfigurations) vm.stop()
        super.onPause()
    }
    override fun onStop() {
        if (!isChangingConfigurations && (locked() || isFinishing)) {
            if (vm.page == Page.LIVE) vm.endLive()
            if (vm.temporary) vm.openSession()
        }
        super.onStop()
    }
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= 10 && !vm.busy) lifecycleScope.launch { Engine.unload() }
    }
    private fun locked() = getSystemService(KeyguardManager::class.java).isDeviceLocked
    private fun notificationAccess(action: () -> Unit) {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            afterNotification = action
            notifications.launch(Manifest.permission.POST_NOTIFICATIONS)
        } else action()
    }
    fun download(pack: Pack, mobile: Boolean) = notificationAccess { Transfers.start(this, pack, mobile) }
    fun recordClip() {
        if (vm.recording || checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED)
            vm.recordClip()
        else recordPermission.launch(Manifest.permission.RECORD_AUDIO)
    }
    fun startLive() {
        vm.openLive()
        if (vm.page == Page.LIVE) talk()
    }
    fun talk() {
        if (vm.page != Page.LIVE || locked()) return
        if (vm.busy || checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) vm.talk()
        else livePermission.launch(Manifest.permission.RECORD_AUDIO)
    }
    fun capture() = notificationAccess {
        if (!vm.enabled("screen") || vm.page != Page.LIVE) return@notificationAccess
        if (!getSystemService(android.app.NotificationManager::class.java).areNotificationsEnabled()) {
            vm.notice = "Enable notifications for screen capture controls."
        } else projection.launch(getSystemService(MediaProjectionManager::class.java).createScreenCaptureIntent())
    }
    fun attach() {
        if (!vm.enabled("read")) return
        val types = mutableListOf("text/*", "application/pdf", "application/json",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
        if (vm.selected?.audio == true) types += "audio/*"
        if (vm.selected?.vision == true) types += "image/*"
        picker.launch(types.toTypedArray())
    }
    fun photo() {
        if (!vm.enabled("camera")) return
        runCatching { camera.launch(null) }.onFailure { vm.notice = "No camera app available." }
    }
    fun export(text: String, csv: Boolean = false, filename: String? = null) {
        if (locked()) return
        vm.exportText = text
        runCatching { save.launch(filename ?: if (csv) "Agent.csv" else "Agent.md") }.onFailure {
            vm.exportText = null
            vm.notice = "No document provider available."
        }
    }
    fun handoff(step: Step) {
        check(!locked() && step.tool in vm.planTools)
        val target = when (step.tool) {
            "calendar" -> Intent(Intent.ACTION_INSERT, CalendarContract.Events.CONTENT_URI).apply {
                val event = eventDraft(step.arg)
                putExtra(CalendarContract.Events.TITLE, event.title)
                event.date?.let { date ->
                    val time = date.atTime(9, 0).atZone(java.time.ZoneId.systemDefault())
                    putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, time.toInstant().toEpochMilli())
                    putExtra(CalendarContract.EXTRA_EVENT_END_TIME, time.plusMinutes(15).toInstant().toEpochMilli())
                }
            }
            "message" -> Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:")).putExtra("sms_body", step.arg)
            "share" -> Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain")
                .putExtra(Intent.EXTRA_TEXT, vm.session.draft.ifBlank { step.arg }), "Share draft")
            else -> error("Unsupported action")
        }
        startActivity(target)
    }
    fun assistant() {
        val role = getSystemService(RoleManager::class.java)
        runCatching {
            startActivity(if (role.isRoleAvailable(RoleManager.ROLE_ASSISTANT) && !role.isRoleHeld(RoleManager.ROLE_ASSISTANT))
                role.createRequestRoleIntent(RoleManager.ROLE_ASSISTANT) else Intent(Settings.ACTION_VOICE_INPUT_SETTINGS))
        }.onFailure { vm.notice = "Assistant selection is unavailable on this device." }
    }
}
