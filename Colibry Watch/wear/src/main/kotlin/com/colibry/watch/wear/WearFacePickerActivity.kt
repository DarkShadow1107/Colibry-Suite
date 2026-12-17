package com.colibry.watch.wear

import android.app.Activity
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.LinearLayout
import android.widget.TextView
import androidx.wear.watchfacepush.WatchFacePushManager
import androidx.wear.watchfacepush.WatchFacePushManagerFactory
import com.colibry.watch.shared.WatchFaceId
import com.colibry.watch.wear.sync.WearSync
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * On-watch status and activation screen for pushed Watch Face Format faces.
 *
 * Installing happens in [com.colibry.watch.wear.sync.WearSyncService]; this
 * activity exists because setting a pushed face as active needs a runtime
 * permission that only a foreground activity can request.
 */
class WearFacePickerActivity : Activity() {
    private val faces: List<WatchFaceId> = WatchFaceId.all
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var preferences: WatchPreferences
    private lateinit var preview: FacePreviewView
    private lateinit var title: TextView
    private lateinit var meta: TextView
    private var index = 0

    private val pushManager: WatchFacePushManager? by lazy {
        runCatching { WatchFacePushManagerFactory.createWatchFacePushManager(this) }.getOrNull()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        preferences = WatchPreferences(this)
        index = faces
            .indexOf(WatchFaceId.byKey(preferences.pushedFace.ifEmpty { preferences.config.face.key }))
            .coerceAtLeast(0)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.BLACK)
            setPadding(dp(14), dp(26), dp(14), dp(18))
        }
        val header = TextView(this).apply {
            text = getString(R.string.app_name).uppercase()
            setTextColor(Color.WHITE)
            textSize = 12f
            letterSpacing = 0.22f
            gravity = Gravity.CENTER
            typeface = boldTypeface()
        }
        root.addView(header, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        preview = FacePreviewView(this)
        root.addView(preview, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f).apply {
            topMargin = dp(6)
            bottomMargin = dp(4)
        })
        title = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 16f
            gravity = Gravity.CENTER
            typeface = mediumTypeface()
        }
        root.addView(title, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        meta = TextView(this).apply {
            setTextColor(Color.argb(150, 255, 255, 255))
            textSize = 11f
            gravity = Gravity.CENTER
            typeface = regularTypeface()
        }
        root.addView(meta, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(2) })
        val actions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        actions.addView(action("‹", getString(R.string.previous_face)) { step(-1) }, actionParams())
        actions.addView(
            action(getString(R.string.set_face), getString(R.string.set_face)) { activatePushedFace() },
            actionParams(weight = 1.5f).apply { marginStart = dp(6); marginEnd = dp(6) },
        )
        actions.addView(action("›", getString(R.string.next_face)) { step(1) }, actionParams())
        root.addView(actions, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(10) })
        setContentView(root)
        renderSelection()
        WearSync.advertise(this)
        WearSync.publishStatus(this, preferences.config, ack = true)
        if (intent.getBooleanExtra(EXTRA_ACTIVATE, false)) activatePushedFace()
    }

    override fun onResume() {
        super.onResume()
        renderSelection()
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST) return
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            activatePushedFace()
        } else {
            meta.text = getString(R.string.push_permission_denied)
        }
    }

    private fun step(direction: Int) {
        index = (index + direction + faces.size) % faces.size
        renderSelection()
    }

    private fun renderSelection() {
        val config = preferences.config
        preview.show(faces[index], config.theme)
        title.text = faces[index].title
        val pushed = preferences.pushedFace
        val source = when {
            pushed.isNotEmpty() -> getString(R.string.face_pushed, WatchFaceId.byKey(pushed).title)
            config.revision > 0 -> getString(R.string.face_from_phone)
            else -> getString(R.string.face_local)
        }
        val status = preferences.lastPushStatus
        meta.text = if (status.isEmpty()) {
            getString(R.string.face_meta, config.theme.name, source)
        } else {
            "$status · $source"
        }
    }

    private fun activatePushedFace() {
        val face = preferences.pushedFace
        if (face.isEmpty()) {
            meta.text = getString(R.string.push_nothing_yet)
            return
        }
        if (Build.VERSION.SDK_INT < 36) {
            meta.text = getString(R.string.push_needs_wear6)
            return
        }
        if (checkSelfPermission(PERMISSION_SET_ACTIVE) != PackageManager.PERMISSION_GRANTED) {
            meta.text = getString(R.string.push_permission_hint)
            requestPermissions(arrayOf(PERMISSION_SET_ACTIVE), PERMISSION_REQUEST)
            return
        }
        val manager = pushManager
        if (manager == null) {
            meta.text = getString(R.string.push_failed, "Watch Face Push is unavailable")
            return
        }
        scope.launch {
            try {
                val slot = manager.listWatchFaces().installedWatchFaceDetails
                    .firstOrNull { it.packageName == "$packageName.watchfacepush.$face" }
                if (slot == null) {
                    meta.text = getString(R.string.push_not_installed)
                    return@launch
                }
                manager.setWatchFaceAsActive(slot.slotId)
                meta.text = getString(R.string.push_activated, WatchFaceId.byKey(face).title)
            } catch (error: Exception) {
                meta.text = getString(R.string.push_failed, error.message ?: "")
            }
        }
    }

    private fun action(label: String, description: String, onClick: () -> Unit): TextView =
        TextView(this).apply {
            text = label
            contentDescription = description
            setTextColor(Color.WHITE)
            textSize = 13f
            gravity = Gravity.CENTER
            typeface = mediumTypeface()
            minHeight = dp(48)
            isClickable = true
            isFocusable = true
            background = GradientDrawable().apply {
                cornerRadius = dp(24).toFloat()
                setColor(Color.argb(38, 255, 255, 255))
                setStroke(dp(1), Color.argb(70, 255, 255, 255))
            }
            setOnClickListener { onClick() }
        }

    private fun actionParams(weight: Float = 1f) =
        LinearLayout.LayoutParams(0, WRAP_CONTENT, weight)

    private fun regularTypeface(): Typeface = resources.getFont(R.font.outfit_regular)
    private fun mediumTypeface(): Typeface = resources.getFont(R.font.outfit_medium)
    private fun boldTypeface(): Typeface = resources.getFont(R.font.outfit_bold)
    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    companion object {
        const val EXTRA_ACTIVATE = "activate"
        private const val PERMISSION_REQUEST = 41
        private const val PERMISSION_SET_ACTIVE =
            "com.google.wear.permission.SET_PUSHED_WATCH_FACE_AS_ACTIVE"
    }
}
