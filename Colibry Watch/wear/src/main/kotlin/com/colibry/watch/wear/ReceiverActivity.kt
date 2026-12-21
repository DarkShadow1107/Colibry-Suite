package com.colibry.watch.wear

import android.app.Activity
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.colibry.watch.wear.sync.WearSync
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** Pairing, permission and transfer status only. All browsing happens on the phone. */
class ReceiverActivity : Activity() {
    private val preferences by lazy { WatchPreferences(this) }
    private val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == "installed" || key == "result") render()
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        WearSync.advertise(this)
        preferences.installed?.let { WearSync.publishStatus(this, it, true) }
    }

    override fun onStart() {
        super.onStart()
        preferences.prefs.registerOnSharedPreferenceChangeListener(listener)
        render()
    }

    override fun onStop() {
        preferences.prefs.unregisterOnSharedPreferenceChangeListener(listener)
        super.onStop()
    }

    private fun render() {
        val inset = (resources.displayMetrics.widthPixels * .15f).toInt()
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(inset, inset, inset, inset)
        }
        fun line(value: String, size: Float, color: Int = Color.WHITE) {
            column.addView(TextView(this).apply {
                gravity = Gravity.CENTER
                textSize = size
                text = value
                setTextColor(color)
                setPadding(0, 0, 0, inset / 4)
            })
        }
        val face = preferences.installed
        val result = preferences.prefs.getString("result", null)
        line(getString(R.string.app_name), 18f, face?.theme?.secondary ?: 0xff00ffe0.toInt())
        if (Build.VERSION.SDK_INT < 36) {
            line("Watch Face Push requires Wear OS 6.", 13f)
        } else {
            if (face != null) line(getString(R.string.received, face.face.title, face.theme.name), 14f)
            val ask = !preferences.activationUsed && !preferences.permissionDenied &&
                checkSelfPermission(FaceInstaller.PERMISSION) != PackageManager.PERMISSION_GRANTED
            when {
                face != null && result == "manual" -> line(getString(R.string.push_manual, face.face.title), 13f)
                result == "permission-required" -> line(getString(R.string.push_permission_hint), 13f)
                else -> line(getString(R.string.ready), 13f)
            }
            if (ask || result == "permission-required") column.addView(Button(this).apply {
                setText(R.string.allow_activation)
                isAllCaps = false
                setOnClickListener { requestPermissions(arrayOf(FaceInstaller.PERMISSION), 41) }
            })
        }
        setContentView(ScrollView(this).apply { isFillViewport = true; addView(column) })
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code != 41) return
        preferences.permissionDenied = results.firstOrNull() != PackageManager.PERMISSION_GRANTED
        if (preferences.permissionDenied) {
            preferences.installed?.let { preferences.record(it, "manual") }
        } else {
            val app = applicationContext
            CoroutineScope(Dispatchers.IO).launch { FaceInstaller.activatePending(app) }
        }
        render()
    }
}
