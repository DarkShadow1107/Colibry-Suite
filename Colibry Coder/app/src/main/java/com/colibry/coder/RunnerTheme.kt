package com.colibry.coder

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.widget.Button

/** Match the editor's five palettes without exposing any native API to project code. */
internal enum class RunnerTheme(background: String, surface: String, raised: String, accent: String) {
    Midnight("#0e101a", "#181b29", "#232738", "#b9aeff"),
    Emerald("#071613", "#102521", "#19352e", "#72e3bc"),
    Solar("#18110f", "#281c17", "#392921", "#ffba76"),
    Neon("#160e21", "#261831", "#382445", "#ff95d8"),
    Nothing("#000000", "#121212", "#232323", "#ffffff");

    val background = Color.parseColor(background)
    val surface = Color.parseColor(surface)
    val raised = Color.parseColor(raised)
    val accent = Color.parseColor(accent)
    val muted = Color.parseColor("#b6b9cb")
    val error = Color.parseColor("#ff9c95")
    val success = Color.parseColor("#78e1be")

    fun button(context: Context, title: String, click: () -> Unit) = Button(context).apply {
        text = title
        isAllCaps = false
        textSize = 14f
        setTextColor(accent)
        val density = resources.displayMetrics.density
        minWidth = (44 * density).toInt()
        minHeight = (46 * density).toInt()
        val inset = (8 * density).toInt()
        setPadding(inset, 0, inset, 0)
        this.background = RippleDrawable(ColorStateList.valueOf(0x33ffffff),
            GradientDrawable().apply { setColor(raised); cornerRadius = 12 * density }, null)
        setOnClickListener { click() }
    }

    fun font(context: Context, bold: Boolean = false): Typeface = runCatching {
        Typeface.createFromAsset(context.assets, if (bold) "Outfit-Bold.ttf" else "Outfit-Regular.ttf")
    }.getOrDefault(if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT)
}
