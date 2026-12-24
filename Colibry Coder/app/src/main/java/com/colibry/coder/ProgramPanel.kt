package com.colibry.coder

import android.app.AlertDialog
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Typeface
import android.os.SystemClock
import android.text.InputFilter
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.TextPaint
import android.text.method.LinkMovementMethod
import android.text.style.ClickableSpan
import android.text.style.ForegroundColorSpan
import android.graphics.drawable.GradientDrawable
import android.view.Gravity
import android.view.View
import android.widget.*

/** Native controls stay responsive even while a compiler occupies the renderer. */
internal class ProgramPanel(
    context: Context,
    private val palette: RunnerTheme,
    back: () -> Unit,
    stop: () -> Unit,
    rerun: (String) -> Unit,
    private val jump: (String, Int) -> Unit
) : LinearLayout(context) {
    private val accent = palette.accent
    private val green = palette.success
    private val preferences = context.getSharedPreferences("terminal", Context.MODE_PRIVATE)
    private val muted = palette.muted
    private val red = palette.error
    private val regular = palette.font(context)
    private val bold = palette.font(context,true)
    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
    private fun label(size: Float, color: Int) = TextView(context).apply {
        typeface = regular
        textSize = size
        setTextColor(color)
    }
    private fun action(title: String, click: () -> Unit) = palette.button(context,title,click).apply { typeface = regular }

    private val file = label(16f, 0xfff5f2ff.toInt()).apply {
        typeface = bold
        maxLines = 1
        ellipsize = android.text.TextUtils.TruncateAt.MIDDLE
    }
    private val status = label(14f, accent).apply {
        accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        maxLines = 2
    }
    private val clock = Chronometer(context).apply {
        setTextColor(muted)
        typeface = Typeface.MONOSPACE
        textSize = 13f
        setPadding(dp(8),0,0,0)
    }
    private val time = label(13f, muted)
    private val progress = ProgressBar(context, null, android.R.attr.progressBarStyleHorizontal).apply {
        isIndeterminate = true
        indeterminateTintList = android.content.res.ColorStateList.valueOf(accent)
    }
    private val output = label(preferences.getInt("size", 14).toFloat(), 0xffedeef9.toInt()).apply {
        typeface = Typeface.MONOSPACE
        setLineSpacing(dp(2).toFloat(), 1f)
        setTextIsSelectable(true)
        movementMethod = LinkMovementMethod.getInstance()
        setHintTextColor(muted)
        setText("", TextView.BufferType.EDITABLE)
        setHorizontallyScrolling(false)
        breakStrategy = android.text.Layout.BREAK_STRATEGY_SIMPLE
        setPadding(dp(14), dp(12), dp(14), dp(12))
    }
    private val scroll = ScrollView(context).apply {
        background = GradientDrawable().apply {
            setColor(palette.background)
            setStroke(dp(1),0x1fffffff)
            cornerRadius = dp(14).toFloat()
        }
        clipToOutline = true
        isFillViewport = true
        addView(output)
    }
    private val scrollToEnd = Runnable { scroll.scrollTo(0, output.height) }
    private val counter = label(12f, muted)
    private var follow = preferences.getBoolean("follow", true)
    private var events = 0
    private var running = false
    private var stdin = ""
    private var paths = emptySet<String>()
    private val diagnostic = Regex("""(?m)^[ \t]*(?:-->[ \t]*|(?:error|warning):[ \t]*)?(?:\./)?([^:\r\n]{1,512}?)(?::|\()(\d{1,8})(?:(?:[:,]\d+)?[:)]|$)""")
    private fun zoom(delta: Int) {
        val size = (preferences.getInt("size", 14) + delta).coerceIn(10, 24)
        preferences.edit().putInt("size", size).apply()
        output.textSize = size.toFloat()
    }
    private val input = action("Input") {
        val edit = EditText(context).apply {
            typeface = Typeface.MONOSPACE
            minLines = 4
            maxLines = 9
            gravity = Gravity.TOP
            filters = arrayOf(InputFilter.LengthFilter(65536))
            setText(stdin)
            hint = "Input for this run"
            setHintTextColor(muted)
            setTextColor(0xfff4f4fc.toInt())
            textSize = 15f
            setPadding(dp(14),dp(12),dp(14),dp(12))
            background = GradientDrawable().apply {
                setColor(palette.background)
                setStroke(dp(1),accent)
                cornerRadius = dp(12).toFloat()
            }
        }
        val box = FrameLayout(context).apply {
            setPadding(dp(20),dp(12),dp(20),dp(8))
            addView(edit)
        }
        val dialog = AlertDialog.Builder(context).setTitle("Standard input")
            .setMessage("Run this snapshot with new input. The project's saved input stays unchanged.")
            .setView(box).setNegativeButton("Cancel", null)
            .setPositiveButton("Run again") { _, _ -> rerun(edit.text.toString()) }.show()
        dialog.window?.setBackgroundDrawable(GradientDrawable().apply {
            setColor(palette.surface)
            cornerRadius = dp(20).toFloat()
        })
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setTextColor(accent)
        dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setTextColor(muted)
    }
    private val control = action("Stop") { if (running) stop() else rerun(stdin) }

    init {
        orientation = VERTICAL
        setBackgroundColor(palette.surface)
        setPadding(dp(12), dp(8), dp(12), dp(8))
        val bar = LinearLayout(context)
        for (button in listOf(action("‹ Editor", back), input, control))
            bar.addView(button, LayoutParams(0, -2, 1f).apply { setMargins(dp(2),0,dp(2),dp(6)) })
        addView(bar)
        val heading = LinearLayout(context).apply {
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4),dp(6),dp(4),dp(4))
        }
        heading.addView(label(14f,accent).apply { text = ">_ Terminal   "; typeface = bold })
        heading.addView(file,LayoutParams(0,-2,1f))
        addView(heading)
        val info = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
        info.addView(status, LayoutParams(0, -2, 1f))
        info.addView(clock)
        addView(info)
        val details = LinearLayout(context).apply {
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4),dp(3),dp(4),dp(3))
        }
        details.addView(time,LayoutParams(0,-2,1f))
        details.addView(counter)
        addView(details)
        addView(progress, LayoutParams(-1, dp(7)))
        addView(scroll, LayoutParams(-1, 0, 1f))
        val tools = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
        tools.setPadding(0,dp(6),0,0)
        tools.showDividers = SHOW_DIVIDER_MIDDLE
        tools.dividerDrawable = GradientDrawable().apply { setColor(0);setSize(dp(5),1) }
        tools.addView(action("Copy") {
            if (output.length() > 0) {
                context.getSystemService(ClipboardManager::class.java)
                    .setPrimaryClip(ClipData.newPlainText("Terminal", output.text.toString()))
                Toast.makeText(context, "Terminal copied", Toast.LENGTH_SHORT).show()
            }
        })
        tools.addView(action("Clear") { clear() })
        tools.addView(action("End") { scroll.post(scrollToEnd) })
        tools.addView(action("Top") { scroll.scrollTo(0,0) })
        tools.addView(action("A−") { zoom(-1) }.apply { contentDescription = "Smaller terminal text" })
        tools.addView(action("A+") { zoom(1) }.apply { contentDescription = "Larger terminal text" })
        tools.addView(CheckBox(context).apply {
            text = "Follow"
            typeface = regular
            buttonTintList = android.content.res.ColorStateList.valueOf(accent)
            isChecked = follow
            setTextColor(muted)
            setOnCheckedChangeListener { _, checked ->
                follow = checked
                preferences.edit().putBoolean("follow",checked).apply()
                scroll.removeCallbacks(scrollToEnd)
                if (checked) scroll.post(scrollToEnd)
            }
        })
        addView(HorizontalScrollView(context).apply { addView(tools) }, LayoutParams(-1, -2))
    }

    fun begin(path: String, files: Set<String>, initial: String, acceptsInput: Boolean) {
        clear()
        paths = files
        stdin = initial
        file.text = path
        running = true
        input.visibility = if (acceptsInput) VISIBLE else GONE
        input.isEnabled = false
        input.alpha = .5f
        control.text = "Stop"
        control.setTextColor(red)
        output.hint = "Waiting for output…"
        status.text = "Preparing local tools…"
        status.setTextColor(accent)
        time.visibility = GONE
        progress.visibility = VISIBLE
        clock.base = SystemClock.elapsedRealtime()
        clock.start()
    }

    private fun clear() {
        scroll.removeCallbacks(scrollToEnd)
        output.setText("", TextView.BufferType.EDITABLE)
        output.hint = "Terminal cleared"
        events = 0
        counter.text = "0 lines"
    }

    fun event(kind: String, text: String) {
        if (!running) return
        when (kind) {
            "stage" -> status.text = text.take(240)
            "timing" -> { time.text = text.take(100); time.visibility = VISIBLE }
            "output", "error" -> {
                if (++events > 501 || output.length() >= 65000) return
                val chunk = SpannableStringBuilder(text.take(65000 - output.length()))
                if (chunk.lastOrNull() != '\n') chunk.append('\n')
                if (kind == "error") {
                    chunk.setSpan(ForegroundColorSpan(red), 0, chunk.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    for (match in diagnostic.findAll(chunk).take(100)) {
                        val path = match.groupValues[1]
                        val line = match.groupValues[2].toIntOrNull() ?: continue
                        if (path !in paths || line <= 0) continue
                        chunk.setSpan(object : ClickableSpan() {
                            override fun onClick(widget: View) = jump(path, line)
                            override fun updateDrawState(ds: TextPaint) {
                                ds.color = accent
                                ds.isUnderlineText = true
                            }
                        }, match.range.first, match.range.last + 1, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    }
                }
                output.append(chunk)
                val lines = output.text.count { it == '\n' }
                counter.text = "$lines lines · ${output.length()} chars"
                if (follow) {
                    scroll.removeCallbacks(scrollToEnd)
                    scroll.postOnAnimation(scrollToEnd)
                }
            }
        }
    }

    fun complete(summary: String, success: Boolean) {
        running = false
        clock.stop()
        status.text = summary
        status.setTextColor(if (success) green else red)
        progress.visibility = GONE
        control.text = "Run again"
        control.setTextColor(green)
        input.isEnabled = true
        input.alpha = 1f
        if (output.length() == 0) output.hint = "No program output."
    }
}
