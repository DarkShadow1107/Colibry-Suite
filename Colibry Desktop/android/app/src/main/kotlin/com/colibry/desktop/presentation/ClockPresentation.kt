package com.colibry.desktop.presentation

import android.app.Presentation
import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Display
import android.view.Gravity
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.Random
import kotlin.math.roundToInt

/**
 * Secondary display clock: black bg, white digital time + date, centered initially
 * then moves to random position every 60s while respecting target resolution.
 */
class ClockPresentation(context: Context, display: Display) : Presentation(context, display) {

    private lateinit var container: FrameLayout
    private lateinit var timeView: TextView
    private lateinit var dateView: TextView
    private val handler = Handler(Looper.getMainLooper())
    private val random = Random()
    private val timeFormat = SimpleDateFormat("HH:mm:ss", Locale.getDefault())
    private val dateFormat = SimpleDateFormat("EEEE, MMMM d, yyyy", Locale.getDefault())

    private val tickRunnable = object : Runnable {
        override fun run() {
            updateTime()
            handler.postDelayed(this, 1000)
        }
    }

    private val moveRunnable = object : Runnable {
        override fun run() {
            moveRandom()
            handler.postDelayed(this, 60_000)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        container = FrameLayout(context).apply {
            setBackgroundColor(0xFF000000.toInt())
            layoutParams = ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        }

        val inner = FrameLayout(context).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            )
        }

        timeView = TextView(context).apply {
            textSize = 56f
            setTextColor(0xFFFFFFFF.toInt())
            letterSpacing = 0.05f
            gravity = Gravity.CENTER
            // Use monospace for stable width
            typeface = android.graphics.Typeface.MONOSPACE
        }

        dateView = TextView(context).apply {
            textSize = 16f
            setTextColor(0xFFFFFFFF.toInt())
            gravity = Gravity.CENTER
            alpha = 0.85f
        }

        val vertical = android.widget.LinearLayout(context).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            addView(timeView)
            addView(dateView)
        }

        inner.addView(vertical)
        container.addView(inner)

        // Keep reference to inner for moving
        innerTag = inner

        setContentView(container)

        // Start ticks
        updateTime()
        handler.post(tickRunnable)
        // First move after 60s (keep centered initially as requested)
        handler.postDelayed(moveRunnable, 60_000)
    }

    private var innerTag: FrameLayout? = null

    private fun updateTime() {
        val now = Date()
        timeView.text = timeFormat.format(now)
        dateView.text = dateFormat.format(now)
    }

    private fun moveRandom() {
        val inner = innerTag ?: return
        val parentW = container.width
        val parentH = container.height
        if (parentW == 0 || parentH == 0) return

        val childW = inner.width.takeIf { it > 0 } ?: (parentW * 0.6).roundToInt()
        val childH = inner.height.takeIf { it > 0 } ?: (parentH * 0.3).roundToInt()

        val maxX = (parentW - childW).coerceAtLeast(0)
        val maxY = (parentH - childH).coerceAtLeast(0)

        // Random within safe area, keep 32dp padding in px ~ 48
        val padding = (32 * context.resources.displayMetrics.density).roundToInt()
        val availW = (maxX - padding*2).coerceAtLeast(0)
        val availH = (maxY - padding*2).coerceAtLeast(0)

        val newX = if (availW > 0) padding + random.nextInt(availW) else padding
        val newY = if (availH > 0) padding + random.nextInt(availH) else padding

        val params = inner.layoutParams as FrameLayout.LayoutParams
        params.gravity = Gravity.TOP or Gravity.START
        params.leftMargin = newX
        params.topMargin = newY
        inner.layoutParams = params
    }

    override fun onDetachedFromWindow() {
        handler.removeCallbacks(tickRunnable)
        handler.removeCallbacks(moveRunnable)
        super.onDetachedFromWindow()
    }
}
