package com.colibry.phone

import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.telecom.Call
import android.telecom.TelecomManager
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.content.ContextCompat
import kotlin.math.roundToInt

/** One non-focusable window, owned by the ringing call. Touches outside go to the foreground app. */
internal class IncomingCallBanner(private val context: Context) {
    private val windows = context.getSystemService(WindowManager::class.java)
    private var call: Call? = null
    private var card: LinearLayout? = null
    private var title: TextView? = null
    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_SCREEN_OFF) card?.visibility = View.GONE
            else refresh()
        }
    }

    fun owns(value: Call) = call === value && card != null
    private fun dp(value: Int) = (value * context.resources.displayMetrics.density).roundToInt()
    private fun rounded(color: Int, radius: Int) = GradientDrawable().apply {
        setColor(color)
        cornerRadius = dp(radius).toFloat()
    }

    fun refresh() {
        val current = call ?: return
        if (current !== CallManager.getCurrentCall() || current.state != Call.STATE_RINGING) {
            dismiss()
            return
        }
        val visible = !CallManager.callWindowFocused &&
            context.getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == false &&
            context.getSystemService(PowerManager::class.java)?.isInteractive == true
        card?.visibility = if (visible) View.VISIBLE else View.GONE
        val details = current.details
        title?.text = if (details?.handlePresentation == TelecomManager.PRESENTATION_ALLOWED)
            CallManager.caller(current)?.name?.takeIf { it.isNotBlank() }
                ?: details.callerDisplayName ?: details.handle?.schemeSpecificPart ?: "Incoming call"
        else "Private caller"
    }

    @Suppress("DEPRECATION")
    fun show(value: Call): Boolean {
        dismiss()
        val manager = windows ?: return false
        if (!Settings.canDrawOverlays(context)) return false
        return try {
            val row = LinearLayout(context).apply {
                gravity = Gravity.CENTER_VERTICAL
                setPadding(dp(14), dp(10), dp(10), dp(10))
                background = rounded(0xff19232d.toInt(), 22)
                elevation = dp(8).toFloat()
            }
            val identity = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
            identity.addView(TextView(context).apply {
                text = "Incoming call"
                textSize = 12f
                setTextColor(0xffc7d4df.toInt())
            })
            title = TextView(context).apply {
                textSize = 17f
                setTextColor(Color.WHITE)
                maxLines = 2
                ellipsize = TextUtils.TruncateAt.END
                identity.addView(this)
            }
            row.addView(identity, LinearLayout.LayoutParams(0, -2, 1f))
            fun action(label: String, color: Int, perform: () -> Boolean) {
                val button = TextView(context).apply {
                    text = label
                    textSize = 15f
                    gravity = Gravity.CENTER
                    minHeight = dp(56)
                    minWidth = dp(86)
                    setPadding(dp(8), dp(6), dp(8), dp(6))
                    setTextColor(Color.WHITE)
                    background = rounded(color, 18)
                    filterTouchesWhenObscured = true
                    isFocusable = true
                    setOnClickListener {
                        if (owns(value) && CallManager.getCurrentCall() === value &&
                            value.state == Call.STATE_RINGING) perform()
                    }
                }
                row.addView(button, LinearLayout.LayoutParams(-2, -2).apply { marginStart = dp(8) })
            }
            action("Decline", 0xffb52b3a.toInt(), CallManager::rejectCall)
            action("Answer", 0xff087748.toInt(), CallManager::answerCall)
            val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                else WindowManager.LayoutParams.TYPE_PHONE
            val params = WindowManager.LayoutParams(
                minOf(dp(500), context.resources.displayMetrics.widthPixels - dp(16)), -2, type,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_SECURE, PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
                y = dp(8)
                setTitle("Colibry incoming call")
            }
            call = value
            card = row
            refresh()
            check(owns(value) && row.visibility == View.VISIBLE)
            manager.addView(row, params)
            ContextCompat.registerReceiver(context, screen, IntentFilter(Intent.ACTION_SCREEN_OFF).apply {
                addAction(Intent.ACTION_USER_PRESENT)
                addAction(Intent.ACTION_SCREEN_ON)
            }, ContextCompat.RECEIVER_NOT_EXPORTED)
            CallManager.onCallWindowFocus = ::refresh
            true
        } catch (_: RuntimeException) {
            dismiss()
            false
        }
    }

    fun dismiss() {
        val old = card ?: return
        call = null
        card = null
        title = null
        CallManager.onCallWindowFocus = null
        runCatching { context.unregisterReceiver(screen) }
        runCatching { windows?.removeViewImmediate(old) }
    }
}
