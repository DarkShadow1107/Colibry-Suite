package com.colibry.center

import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.view.Gravity
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import com.colibry.wear.WatchPage
import kotlin.math.roundToInt

internal enum class CenterStyle(
    val id: String, val title: String, val background: Int, val surface: Int,
    val primary: Int, val accent: Int, val highlight: Int,
) {
    MIDNIGHT("midnight", "Midnight Aurora", 0xff0f071d.toInt(), 0xff27183e.toInt(),
        0xff8a2be2.toInt(), 0xff00ffe0.toInt(), 0xffff2e93.toInt()),
    EMERALD("emerald", "Emerald Abyss", 0xff041812.toInt(), 0xff10372b.toInt(),
        0xff00a86b.toInt(), 0xff00ff88.toInt(), 0xff80ff00.toInt()),
    SOLAR("solar", "Solar Flare", 0xff1b0700.toInt(), 0xff411b0c.toInt(),
        0xffd43f00.toInt(), 0xffffa500.toInt(), 0xffffcc00.toInt()),
    CYBERPUNK("cyberpunk", "Cyberpunk Neon", 0xff120216.toInt(), 0xff370e3e.toInt(),
        0xffff007f.toInt(), 0xff00ffe0.toInt(), 0xffffff00.toInt()),
    NOTHING("nothing", "Nothing Phone", Color.BLACK, 0xff202020.toInt(),
        Color.RED, Color.WHITE, 0xffff3333.toInt());
}

private fun WatchPage.dp(value: Int) = (value * resources.displayMetrics.density).roundToInt()

internal fun WatchPage.card(
    style: CenterStyle, title: String, detail: String, appId: String? = null,
    swatch: CenterStyle? = null, emphasized: Boolean = false, click: () -> Unit,
) {
    val row = LinearLayout(context).apply {
        gravity = Gravity.CENTER_VERTICAL
        minimumHeight = dp(52)
        setPadding(dp(13), dp(8), dp(10), dp(8))
        val surface = GradientDrawable().apply {
            cornerRadius = dp(23).toFloat()
            setColor(style.surface)
            if (emphasized) setStroke(dp(1), style.accent)
        }
        background = RippleDrawable(ColorStateList.valueOf(0x33ffffff), surface, null)
        isFocusable = true
        setOnClickListener { click() }
    }
    val icon = appId?.let { runCatching { context.packageManager.getApplicationIcon(it) }.getOrNull() }
    if (icon != null || swatch != null) {
        val image = ImageView(context)
        if (swatch != null) {
            image.background = GradientDrawable(GradientDrawable.Orientation.TL_BR,
                intArrayOf(swatch.primary, swatch.accent, swatch.highlight)).apply { shape = GradientDrawable.OVAL }
        } else image.setImageDrawable(icon)
        row.addView(image, LinearLayout.LayoutParams(dp(26), dp(26)).apply { marginEnd = dp(8) })
    }
    val copy = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
    copy.addView(TextView(context).apply {
        text = title
        typeface = Typeface.DEFAULT_BOLD
        textSize = 14f
        setTextColor(Color.WHITE)
    })
    copy.addView(TextView(context).apply {
        text = detail
        textSize = 12f
        setTextColor(if (emphasized) style.accent else 0xffd5d3df.toInt())
    })
    row.addView(copy, LinearLayout.LayoutParams(0, -2, 1f))
    row.addView(TextView(context).apply {
        text = if (swatch == style) "✓" else "›"
        textSize = 18f
        setTextColor(style.accent)
        importantForAccessibility = android.view.View.IMPORTANT_FOR_ACCESSIBILITY_NO
    })
    add(row)
}

internal fun WatchPage.progress(style: CenterStyle) =
    ProgressBar(context, null, android.R.attr.progressBarStyleHorizontal).apply {
        max = 100
        progressTintList = ColorStateList.valueOf(style.accent)
        progressBackgroundTintList = ColorStateList.valueOf(style.surface)
        indeterminateTintList = ColorStateList.valueOf(style.accent)
        isIndeterminate = true
        setPadding(dp(10), dp(3), dp(10), dp(3))
    }.also { add(it) }
