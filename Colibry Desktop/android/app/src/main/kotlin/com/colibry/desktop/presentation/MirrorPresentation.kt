package com.colibry.desktop.presentation

import android.app.Presentation
import android.content.Context
import android.os.Bundle
import android.view.Display
import android.view.Surface
import android.view.SurfaceView
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextClock
import android.view.View

/**
 * Presentation that hosts a SurfaceView whose Surface is fed by VirtualDisplay.
 * Displays connected through Android's presentation-display APIs only. This
 * does not implement a Chromecast sender or establish a wireless connection.
 */
class MirrorPresentation(
    context: Context,
    display: Display,
    private val onSurfaceReady: (Surface) -> Unit,
    private val onSurfaceLost: () -> Unit = {},
) : Presentation(context, display) {

    private var surfaceView: SurfaceView? = null
    private var clock: TextClock? = null
    private var contentWidth = 0
    private var contentHeight = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val container = FrameLayout(context).apply {
            setBackgroundColor(0xFF000000.toInt())
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        }

        surfaceView = SurfaceView(context).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            holder.addCallback(object : android.view.SurfaceHolder.Callback {
                override fun surfaceCreated(holder: android.view.SurfaceHolder) {
                    onSurfaceReady(holder.surface)
                }
                override fun surfaceChanged(holder: android.view.SurfaceHolder, format: Int, width: Int, height: Int) {}
                override fun surfaceDestroyed(holder: android.view.SurfaceHolder) { onSurfaceLost() }
            })
        }

        container.addView(surfaceView)
        container.addOnLayoutChangeListener { _, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom ->
            if (right - left != oldRight - oldLeft || bottom - top != oldBottom - oldTop) updateSurfaceBounds()
        }
        clock = TextClock(context).apply {
            format12Hour = "h:mm a"; format24Hour = "HH:mm"
            textSize = 80f; setTextColor(android.graphics.Color.WHITE)
            gravity = android.view.Gravity.CENTER
            setBackgroundColor(android.graphics.Color.BLACK)
            visibility = View.GONE
        }
        container.addView(clock, FrameLayout.LayoutParams(-1, -1))
        setContentView(container)
    }

    fun getSurface(): Surface? = surfaceView?.holder?.surface
    fun showPaused(paused: Boolean) { clock?.visibility = if (paused) View.VISIBLE else View.GONE }

    fun setContentSize(width: Int, height: Int) {
        if (width <= 0 || height <= 0) return
        contentWidth = width
        contentHeight = height
        updateSurfaceBounds()
    }

    private fun updateSurfaceBounds() {
        val surface = surfaceView ?: return
        val parent = surface.parent as? ViewGroup ?: return
        if (parent.width <= 0 || parent.height <= 0 || contentWidth <= 0 || contentHeight <= 0) return
        val scale = minOf(parent.width.toDouble() / contentWidth, parent.height.toDouble() / contentHeight)
        val width = (contentWidth * scale).toInt().coerceAtLeast(1)
        val height = (contentHeight * scale).toInt().coerceAtLeast(1)
        val existing = surface.layoutParams as FrameLayout.LayoutParams
        if (existing.width == width && existing.height == height && existing.gravity == android.view.Gravity.CENTER) return
        surface.layoutParams = FrameLayout.LayoutParams(width, height, android.view.Gravity.CENTER)
    }
}
