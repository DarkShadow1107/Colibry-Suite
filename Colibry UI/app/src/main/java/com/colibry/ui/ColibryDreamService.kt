package com.colibry.ui

import android.service.dreams.DreamService
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import android.widget.TextView
import android.os.Handler
import android.os.Looper
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Optional Android screensaver; it does not replace the manufacturer lock screen or AOD. */
class ColibryDreamService : DreamService() {
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var clock: TextView
    private val update = object : Runnable {
        override fun run() {
            if (!::clock.isInitialized) return
            clock.text = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
            handler.postDelayed(this, 30_000L)
        }
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        isInteractive = false
        isFullscreen = true
        isScreenBright = false
        val colors = getSharedPreferences("launcher", MODE_PRIVATE)
        val selected = runCatching { SuiteTheme.valueOf(colors.getString("theme", SuiteTheme.MIDNIGHT.name)!!) }
            .getOrDefault(SuiteTheme.MIDNIGHT)
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(android.graphics.Color.parseColor("#" + "%06X".format(0xFFFFFF and selected.dark.toInt())))
            setPadding(32, 24, 32, 24)
        }
        clock = TextView(this).apply {
            textSize = 66f
            gravity = Gravity.CENTER
            setTextColor(selected.accent.toInt())
            contentDescription = "Colibry UI screensaver clock"
        }
        val caption = TextView(this).apply {
            text = "COLIBRY UI"
            textSize = 12f
            letterSpacing = .26f
            gravity = Gravity.CENTER
            setTextColor(android.graphics.Color.LTGRAY)
            setPadding(0, 10, 0, 0)
        }
        layout.addView(clock, LinearLayout.LayoutParams(-1, -2))
        layout.addView(caption)
        setContentView(layout)
    }

    override fun onDreamingStarted() {
        super.onDreamingStarted()
        handler.removeCallbacks(update)
        handler.post(update)
    }

    override fun onDreamingStopped() {
        handler.removeCallbacks(update)
        super.onDreamingStopped()
    }

    override fun onDetachedFromWindow() {
        handler.removeCallbacksAndMessages(null)
        super.onDetachedFromWindow()
    }
}
