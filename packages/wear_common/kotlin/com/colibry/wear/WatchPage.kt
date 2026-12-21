package com.colibry.wear

import android.app.Activity
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.view.Gravity
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.window.OnBackInvokedDispatcher

fun Activity.watchBack(action: () -> Unit) {
    if (Build.VERSION.SDK_INT >= 33) {
        onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) { action() }
    }
}

/** A short scrollable page with enough end padding to center the last control on a round display. */
class WatchPage(
    private val host: Activity,
    title: String,
    private val accent: Int = 0xff70efda.toInt(),
    backgroundColor: Int = 0xff090810.toInt(),
    private val surfaceColor: Int = 0xff262431.toInt(),
) : ScrollView(host) {
    private val column = LinearLayout(host).apply { orientation = LinearLayout.VERTICAL }
    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()

    init {
        setBackgroundColor(backgroundColor)
        val inset = (resources.displayMetrics.widthPixels * 0.095f).toInt()
        column.setPadding(inset, dp(24), inset, dp(46))
        addView(column)
        isFocusableInTouchMode = true
        requestFocus()
        setOnGenericMotionListener { _, event ->
            if (event.action != MotionEvent.ACTION_SCROLL ||
                !event.isFromSource(InputDevice.SOURCE_ROTARY_ENCODER)) false
            else {
                scrollBy(0, (-event.getAxisValue(MotionEvent.AXIS_SCROLL) * dp(36)).toInt())
                true
            }
        }
        label(title, 17f, accent).typeface = Typeface.DEFAULT_BOLD
    }

    fun add(view: View) {
        column.addView(view, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(5) })
    }

    fun label(value: String, size: Float = 12f, color: Int = 0xffc7c4d5.toInt()): TextView =
        TextView(host).apply {
            text = value
            textSize = size
            gravity = Gravity.CENTER
            setTextColor(color)
            setPadding(dp(6), dp(3), dp(6), dp(3))
        }.also { add(it) }

    fun action(value: String, primary: Boolean = false, click: () -> Unit) {
        label(value, 14f, if (primary) Color.BLACK else Color.WHITE).apply {
            minHeight = dp(48)
            setPadding(dp(12), dp(8), dp(12), dp(8))
            background = GradientDrawable().apply {
                cornerRadius = dp(24).toFloat()
                setColor(if (primary) accent else surfaceColor)
            }
            setOnClickListener { click() }
            isFocusable = true
        }
    }
}
