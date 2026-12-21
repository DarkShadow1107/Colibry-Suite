package com.colibry.keyboard

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.os.Handler
import android.os.Looper
import android.widget.LinearLayout
import android.widget.ImageView
import android.widget.PopupWindow
import android.widget.TextView
import androidx.core.graphics.ColorUtils
import androidx.core.graphics.toColorInt
import androidx.emoji2.emojipicker.EmojiPickerView
import androidx.emoji2.emojipicker.RecentEmojiProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Native Android preview of the IME. It intentionally uses the same Android
 * view primitives, metrics, colors, and touch feedback as the input service.
 */
class ColibryKeyboardPreviewView(
    context: Context,
    viewId: Int,
    messenger: BinaryMessenger,
    creationParams: Map<*, *>?,
) : LinearLayout(context) {

    companion object {
        private const val RECENT_EMOJI_KEY = "recent_emoji_history"
        private const val RECENT_EMOJI_SEPARATOR = "\u001F"
        private const val RECENT_EMOJI_LIMIT = 32
        private const val KEY_HEIGHT_DP = 47
        private const val ROW_HEIGHT_DP = 51
        private const val ROW_GAP_DP = 4
        private const val SUGGESTION_HEIGHT_DP = 48
        private const val SUGGESTION_GAP_DP = 2
        private const val EMOJI_PANEL_HEIGHT_DP = 224
        private const val EMOJI_BAR_HEIGHT_DP = 48
        private const val KEYBOARD_BASELINE_INSET_DP = 35
        private const val QUICK_SETTINGS_HEIGHT_DP = 48
        private val CURRENT_WORD_PATTERN = Regex("([\\p{L}\\p{M}']+)$")
        private val WORD_TOKEN_PATTERN = Regex("[\\p{L}\\p{M}']+")
    }

    private data class KeyDef(
        val label: String,
        val action: Action = Action.Character,
        val weight: Float = 1f,
    )

    private enum class Action {
        Character, Shift, Symbols, ExtendedSymbols, NumberSymbols, Space, Enter, Backspace, Emoji
    }

    private data class Candidate(
        val word: String,
        val isCorrection: Boolean = false,
        val isTypedWord: Boolean = false,
        val isAutoCorrection: Boolean = false,
    )

    private data class Colors(
        val background: Int,
        val key: Int,
        val pressed: Int,
        val function: Int,
        val border: Int,
        val text: Int,
        val functionText: Int,
        val accent: Int,
        val suggestionBackground: Int,
        val suggestionText: Int,
        val popupBackground: Int,
        val popupText: Int,
        val gradientStart: Int,
        val gradientEnd: Int,
        val gradientHighlight: Int,
        val gradientHighlight2: Int,
        val gradientAngle: Float,
        val gradientEnabled: Boolean,
    )

    private val params = creationParams ?: emptyMap<Any, Any>()
    private val channel = MethodChannel(messenger, "zenith_keyboard_preview_$viewId")
    private val clipboard =
        context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    private val audioManager =
        context.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private val colors = run {
        val background = color("bg", "#202124".toColorInt())
        val keyBackground = color("keyBg", "#3C4043".toColorInt())
        val pressedBackground = color("keyBgPressed", "#5F6368".toColorInt())
        val functionBackground = color("funcBg", "#292A2D".toColorInt())
        val borderColor = color("keyBorder", "#2D2E30".toColorInt())
        val suggestionBackground = color("suggestBg", "#292A2D".toColorInt())
        val popupBackground = color("popupBg", "#5F6368".toColorInt())
        Colors(
            background = background,
            key = keyBackground,
            pressed = pressedBackground,
            function = functionBackground,
            border = borderColor,
            text = readableColor(color("text", "#E8EAED".toColorInt()), keyBackground),
            functionText = readableColor(
                color("funcText", "#DADCE0".toColorInt()),
                functionBackground,
            ),
            accent = color("accent", "#8AB4F8".toColorInt()),
            suggestionBackground = suggestionBackground,
            suggestionText = readableColor(
                color("suggestionText", "#AECBFA".toColorInt()),
                suggestionBackground,
            ),
            popupBackground = popupBackground,
            popupText = readableColor(
                color("popupText", "#E8EAED".toColorInt()),
                popupBackground,
            ),
            gradientStart = color(
                "gradientStart",
                ColorUtils.blendARGB(background, keyBackground, 0.22f),
            ),
            gradientEnd = color(
                "gradientEnd",
                ColorUtils.blendARGB(background, color("accent", "#8AB4F8".toColorInt()), 0.42f),
            ),
            gradientHighlight = color("gradientHighlight", "#8AB4F8".toColorInt()),
            gradientHighlight2 = color("gradientHighlight2", "#8AB4F8".toColorInt()),
            gradientAngle = integer("gradientAngle", 135).coerceIn(0, 360).toFloat(),
            gradientEnabled = boolean("gradientEnabled", true),
        )
    }

    private var vibrate = boolean("vibrate", true)
    private var sound = boolean("sound", false)
    private val popupEnabled = boolean("popup", true)
    private val predictionsEnabled = boolean("predictions", true)
    private val autocorrectMode = string("autoCorrectMode", "apply")
    private var showNumberRow = boolean("numberRow", true)
    private val oneHandedMode = string("oneHandedMode", "none")
    private var verticalOffset = (integer("verticalOffset", 0).coerceIn(0, 160) / 5) * 5
    private var languageTag = string("languageTag", "en-US")
    private val shiftTargets = mutableMapOf<View, KeyDef>()
    private val touchSlop = android.view.ViewConfiguration.get(context).scaledTouchSlop
    private val predictor: PredictionEngine by lazy {
        PredictionEngine(context.getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE))
            .also { it.setLocale(languageTag) }
    }

    private var text = string("initialText", "")
    private var cursor = integer("selection", text.length).coerceIn(0, text.length)
    private var shift = false
    private var capsLock = false
    private var symbols = false
    private var extendedSymbols = false
    private var emojiMode = false
    private var quickSettingsVisible = false
    private var suggestionViews = arrayOfNulls<TextView>(3)
    private var candidates = emptyList<Candidate>()
    private var popup: PopupWindow? = null
    private var keyPopupText: TextView? = null
    private var keyPopupWindow: PopupWindow? = null
    private var alternatePopup: PopupWindow? = null
    private val handler = Handler(Looper.getMainLooper())
    private var disposed = false
    private val suggestionUpdateRunnable = Runnable {
        if (!disposed) updateSuggestions()
    }
    private var longPressRunnable: Runnable? = null
    private var longPressActive = false
    private var selectedAlternateIndex = -1
    private var activePressedView: View? = null

    private val alternateMap = mapOf(
        'a' to listOf("a", "\u00e1", "\u00e0", "\u00e2", "\u00e4", "\u00e3"),
        'e' to listOf("e", "\u00e9", "\u00e8", "\u00ea", "\u00eb"),
        'i' to listOf("i", "\u00ed", "\u00ec", "\u00ee", "\u00ef"),
        'o' to listOf("o", "\u00f3", "\u00f2", "\u00f4", "\u00f6", "\u00f5"),
        'u' to listOf("u", "\u00fa", "\u00f9", "\u00fb", "\u00fc"),
        'n' to listOf("n", "\u00f1"),
        's' to listOf("s", "\u0161"),
        'c' to listOf("c", "\u00e7"),
        'l' to listOf("l", "\u0142"),
        ',' to listOf(",", "!", "?"),
        '.' to listOf(".", "!", "?"),
        '-' to listOf("-", "_", "\u2014"),
        '/' to listOf("/", "\\"),
    )

    init {
        orientation = VERTICAL
        background = KeyboardGradientBackgroundDrawable(
            startColor = colors.gradientStart,
            endColor = colors.gradientEnd,
            highlightOne = colors.gradientHighlight,
            highlightTwo = colors.gradientHighlight2,
            angleDegrees = colors.gradientAngle,
            enabled = colors.gradientEnabled,
        )
        isHapticFeedbackEnabled = true
        applyOneHandedPadding()
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setText" -> {
                    val values = call.arguments as? Map<*, *>
                    text = values?.get("text")?.toString().orEmpty()
                    cursor = (values?.get("selection") as? Number)?.toInt()
                        ?.coerceIn(0, text.length) ?: text.length
                    scheduleSuggestionUpdate()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        buildAll()
    }

    fun dispose() {
        disposed = true
        cancelPendingLongPress()
        dismissAlternatePopup()
        dismissPopup()
        keyPopupWindow?.dismiss()
        keyPopupWindow = null
        keyPopupText = null
        cancelSuggestionUpdate()
        handler.removeCallbacksAndMessages(null)
        channel.setMethodCallHandler(null)
    }

    private fun buildAll() {
        cancelSuggestionUpdate()
        cancelPendingLongPress()
        dismissAlternatePopup()
        dismissPopup()
        activePressedView = null
        shiftTargets.clear()
        removeAllViews()
        suggestionViews = arrayOfNulls(3)
        candidates = emptyList()
        if (emojiMode) {
            addView(buildEmojiPanel())
            addView(buildEmojiModeBar())
        } else {
            addView(buildSuggestions())
            if (quickSettingsVisible) addView(buildQuickSettingsRow())
            if (showNumberRow && !symbols) addView(buildRow(numberRow()))
            val rows = if (symbols) symbolRows() else letterRows()
            rows.forEachIndexed { index, row ->
                addView(buildRow(row, sideInset = index == 1))
            }
        }
        val rowCount = if (emojiMode) {
            4
        } else {
            (if (symbols) symbolRows() else letterRows()).size +
                if (showNumberRow && !symbols) 1 else 0
        }
        channel.invokeMethod(
            "layoutChanged",
            mapOf(
                "rowCount" to rowCount,
                "emojiMode" to emojiMode,
                "quickSettingsVisible" to quickSettingsVisible,
            ),
        )
        scheduleSuggestionUpdate()
    }

    private fun recentEmojiProvider(): RecentEmojiProvider {
        val prefs = context.getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
        fun read(): List<String> = runCatching { prefs.getString(RECENT_EMOJI_KEY, "") }.getOrNull().orEmpty()
            .split(RECENT_EMOJI_SEPARATOR)
            .filter(String::isNotEmpty)
            .take(RECENT_EMOJI_LIMIT)

        return object : RecentEmojiProvider {
            override suspend fun getRecentEmojiList(): List<String> = read()

            override fun recordSelection(emoji: String) {
                val updated = (listOf(emoji) + read())
                    .distinct()
                    .take(RECENT_EMOJI_LIMIT)
                prefs.edit()
                    .putString(RECENT_EMOJI_KEY, updated.joinToString(RECENT_EMOJI_SEPARATOR))
                    .apply()
            }
        }
    }

    private fun buildEmojiPanel(): EmojiPickerView = EmojiPickerView(context).apply {
        layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(EMOJI_PANEL_HEIGHT_DP))
        emojiGridColumns = 8
        emojiGridRows = 4f
        setRecentEmojiProvider(recentEmojiProvider())
        setPadding(dp(4), 0, dp(4), 0)
        setBackgroundColor(this@ColibryKeyboardPreviewView.colors.background)
        setOnEmojiPickedListener { item ->
            feedback(this)
            insertText(item.emoji)
        }
    }

    private fun buildEmojiModeBar(): LinearLayout = LinearLayout(context).apply {
        orientation = HORIZONTAL
        layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(EMOJI_BAR_HEIGHT_DP))
        gravity = Gravity.CENTER_VERTICAL
        setPadding(dp(4), 0, dp(4), 0)
        setBackgroundColor(this@ColibryKeyboardPreviewView.colors.background)
        addView(emojiLabelAction("ABC", "Return to letters", filled = true) {
            setEmojiMode(false)
        })
        addView(View(context).apply {
            layoutParams = lp(0, dp(48), 1f)
        })
        addView(iconAction(R.drawable.ic_backspace, "Backspace") {
            deleteBackward()
        })
    }

    private fun emojiLabelAction(
        label: String,
        description: String,
        filled: Boolean = false,
        onClick: () -> Unit = {},
    ): TextView = TextView(context).apply {
        text = label
        contentDescription = description
        gravity = Gravity.CENTER
        includeFontPadding = false
        textSize = if (label.length > 2) 14f else 22f
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(this@ColibryKeyboardPreviewView.colors.functionText)
        layoutParams = lp(dp(if (filled) 56 else 42), dp(44))
        background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(14).toFloat()
            setColor(
                if (filled) this@ColibryKeyboardPreviewView.colors.function
                else Color.TRANSPARENT,
            )
        }
        setOnClickListener {
            feedback(this)
            onClick()
        }
    }

    private fun setEmojiMode(enabled: Boolean) {
        emojiMode = enabled
        if (enabled) {
            symbols = false
            extendedSymbols = false
        }
        shift = false
        capsLock = false
        dismissPopup()
        buildAll()
    }

    private fun toggleQuickSettings() {
        quickSettingsVisible = !quickSettingsVisible
        dismissPopup()
        buildAll()
    }

    private fun buildQuickSettingsRow(): LinearLayout = LinearLayout(context).apply {
        orientation = HORIZONTAL
        layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(QUICK_SETTINGS_HEIGHT_DP)).apply {
            bottomMargin = dp(ROW_GAP_DP)
        }
        setPadding(dp(4), dp(2), dp(4), dp(2))
        setBackgroundColor(this@ColibryKeyboardPreviewView.colors.suggestionBackground)
        addView(quickSettingAction("123", "Number row", showNumberRow) {
            showNumberRow = !showNumberRow
            buildAll()
        })
        addView(quickSettingAction("Haptic", "Haptic feedback", vibrate) {
            vibrate = !vibrate
            buildAll()
        })
        addView(quickSettingAction("Sound", "Key sounds", sound) {
            sound = !sound
            buildAll()
        })
        addView(quickSettingAction("Lower", "Lower keyboard by 5dp", false) {
            adjustKeyboardPosition(-5)
        })
        addView(quickSettingAction("Raise", "Raise keyboard by 5dp", false) {
            adjustKeyboardPosition(5)
        })
    }

    private fun quickSettingAction(
        label: String,
        description: String,
        selected: Boolean,
        onClick: () -> Unit,
    ): TextView = TextView(context).apply {
        text = label
        contentDescription = description
        gravity = Gravity.CENTER
        includeFontPadding = false
        textSize = 11f
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(this@ColibryKeyboardPreviewView.colors.functionText)
        layoutParams = lp(0, dp(40), 1f).apply {
            leftMargin = dp(2)
            rightMargin = dp(2)
        }
        background = GradientDrawable().apply {
            cornerRadius = dp(12).toFloat()
            setColor(
                if (selected) this@ColibryKeyboardPreviewView.colors.function
                else this@ColibryKeyboardPreviewView.colors.key,
            )
            setStroke(
                dp(1),
                if (selected) this@ColibryKeyboardPreviewView.colors.accent
                else this@ColibryKeyboardPreviewView.colors.border,
            )
        }
        setOnClickListener {
            feedback(this)
            onClick()
        }
    }

    private fun adjustKeyboardPosition(deltaDp: Int) {
        val updated = ((verticalOffset + deltaDp).coerceIn(0, 160) / 5) * 5
        if (updated == verticalOffset) return
        verticalOffset = updated
        applyOneHandedPadding()
        buildAll()
    }

    private fun buildSuggestions(): LinearLayout = LinearLayout(context).apply {
        orientation = HORIZONTAL
        layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(SUGGESTION_HEIGHT_DP)).apply {
            bottomMargin = dp(SUGGESTION_GAP_DP)
        }
        setPadding(dp(4), 0, dp(4), 0)
        gravity = Gravity.CENTER_VERTICAL
        setBackgroundColor(this@ColibryKeyboardPreviewView.colors.suggestionBackground)

        addView(iconAction(R.drawable.ic_apps, "Keyboard tools") {
            showToolsPopup(this)
        })
        if (symbols) {
            addView(iconAction(R.drawable.ic_content_paste, "Clipboard") {
                pasteClipboard()
            })
            addView(View(context).apply { layoutParams = lp(0, 1, 1f) })
        } else {
            val candidatesRow = LinearLayout(context).apply {
                orientation = HORIZONTAL
                layoutParams = lp(0, dp(SUGGESTION_HEIGHT_DP), 1f)
                gravity = Gravity.CENTER_VERTICAL
            }
            repeat(3) { index ->
                if (index > 0) {
                    candidatesRow.addView(View(context).apply {
                        layoutParams = lp(dp(1), dp(24))
                        setBackgroundColor(
                            ColorUtils.setAlphaComponent(
                                this@ColibryKeyboardPreviewView.colors.border,
                                0x70,
                            ),
                        )
                    })
                }
                val suggestion = TextView(context).apply {
                    textSize = 16f
                    isSingleLine = true
                    ellipsize = android.text.TextUtils.TruncateAt.END
                    gravity = Gravity.CENTER
                    includeFontPadding = false
                    setPadding(dp(4), 0, dp(4), 0)
                    layoutParams = lp(0, dp(SUGGESTION_HEIGHT_DP), 1f)
                    setOnClickListener {
                        (tag as? Candidate)?.let { acceptSuggestion(it) }
                    }
                }
                suggestionViews[index] = suggestion
                candidatesRow.addView(suggestion)
            }
            addView(candidatesRow)
        }
        addView(iconAction(R.drawable.ic_settings, "Quick settings", circular = true) { toggleQuickSettings() })
    }

    private fun switchLanguage() {
        languageTag = if (languageTag.startsWith("ro")) "en-US" else "ro-RO"
        predictor.setLocale(languageTag)
        buildAll()
    }

    private fun iconAction(
        iconRes: Int,
        description: String,
        circular: Boolean = false,
        onClick: () -> Unit,
    ): ImageView = ImageView(context).apply {
        contentDescription = description
        setScaleType(ImageView.ScaleType.CENTER)
        layoutParams = lp(dp(48), dp(48))
        setImageResource(iconRes)
        setImageTintList(ColorStateList.valueOf(this@ColibryKeyboardPreviewView.colors.functionText))
        setPadding(dp(10), dp(10), dp(10), dp(10))
        background = GradientDrawable().apply {
            shape = if (circular) GradientDrawable.OVAL else GradientDrawable.RECTANGLE
            setColor(
                if (circular) this@ColibryKeyboardPreviewView.colors.function
                else Color.TRANSPARENT,
            )
        }
        setOnClickListener {
            feedback(this)
            onClick()
        }
    }
    private fun showPopupWindowSafely(
        window: PopupWindow,
        anchor: View,
        xOffset: Int,
        yOffset: Int,
    ): Boolean {
        if (!anchor.isShown || anchor.windowToken == null) return false
        return try {
            window.showAsDropDown(anchor, xOffset, yOffset)
            true
        } catch (_: RuntimeException) {
            runCatching { window.dismiss() }
            false
        }
    }

    private fun showToolsPopup(anchor: View) {
        dismissPopup()
        val tools = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(dp(6), dp(4), dp(6), dp(4))
            background = GradientDrawable().apply {
                cornerRadii = FloatArray(8) { dp(16).toFloat() }
                setColor(this@ColibryKeyboardPreviewView.colors.popupBackground)
                setStroke(dp(1), this@ColibryKeyboardPreviewView.colors.border)
            }
        }
        fun addTool(iconRes: Int, description: String, action: () -> Unit) {
            tools.addView(ImageView(context).apply {
                contentDescription = description
                setScaleType(ImageView.ScaleType.CENTER)
                layoutParams = lp(dp(50), dp(48))
                setImageResource(iconRes)
                setPadding(dp(12), dp(12), dp(12), dp(12))
                setImageTintList(ColorStateList.valueOf(this@ColibryKeyboardPreviewView.colors.popupText))
                setOnClickListener {
                    feedback(this)
                    dismissPopup()
                    action()
                }
            })
        }
        addTool(R.drawable.ic_content_paste, "Clipboard") { pasteClipboard() }
        addTool(R.drawable.ic_settings, "Keyboard settings") { toggleQuickSettings() }
        val window = PopupWindow(tools, dp(12 + tools.childCount * 50), dp(56), true).apply {
            elevation = 16f
            isOutsideTouchable = true
        }
        if (showPopupWindowSafely(window, anchor, 0, dp(4))) popup = window
    }

    private fun scheduleSuggestionUpdate(delayMs: Long = 8L) {
        if (disposed) return
        handler.removeCallbacks(suggestionUpdateRunnable)
        handler.postDelayed(suggestionUpdateRunnable, delayMs.coerceIn(0L, 32L))
    }

    private fun cancelSuggestionUpdate() {
        handler.removeCallbacks(suggestionUpdateRunnable)
    }

    private fun updateSuggestions() {
        if (emojiMode || symbols || !predictionsEnabled) {
            candidates = emptyList()
            suggestionViews.forEach { view ->
                view?.apply {
                    tag = null
                    text = ""
                    isEnabled = false
                }
            }
            return
        }
        val before = textBeforeCursor()
        val current = CURRENT_WORD_PATTERN.find(before)?.value.orEmpty()
        val context = precedingWords(before, current)
        val correction = if (current.length >= 3) {
            predictor.correctionFor(
                current,
                context.getOrNull(0),
                context.getOrNull(1),
            )
        } else {
            null
        }
        candidates = if (current.length >= 3 && correction != null) {
            val predicted = if (predictionsEnabled) {
                predictor.predict(before, 3)
            } else {
                emptyList()
            }
            val contextPredictions = if (predictionsEnabled) {
                predictor.predict(before.dropLast(current.length), 3)
            } else {
                emptyList()
            }
            val alternative = (predicted + contextPredictions).firstOrNull {
                !it.equals(correction, ignoreCase = true) &&
                    !it.equals(current, ignoreCase = true)
            }.orEmpty()
            val autoCorrection = predictor.shouldAutoCorrectFor(
                current,
                correction,
                context.getOrNull(0),
                context.getOrNull(1),
            )
            listOf(
                Candidate(current, isTypedWord = true),
                Candidate(
                    matchCase(correction, current),
                    isCorrection = true,
                    isAutoCorrection = autoCorrection,
                ),
                Candidate(alternative),
            )
        } else {
            val predicted = if (predictionsEnabled) {
                predictor.predict(before, 3)
            } else {
                emptyList()
            }
            if (current.isNotEmpty()) {
                val alternatives = predicted.distinct().filterNot {
                    it.equals(current, ignoreCase = true)
                }.take(2)
                listOf(
                    Candidate(current, isTypedWord = true),
                    Candidate(alternatives.getOrNull(0).orEmpty()),
                    Candidate(alternatives.getOrNull(1).orEmpty()),
                )
            } else {
                val padded = predicted.distinct().take(3).toMutableList()
                while (padded.size < 3) padded += ""
                listOf(Candidate(padded[1]), Candidate(padded[0]), Candidate(padded[2]))
            }
        }

        suggestionViews.forEachIndexed { index, view ->
            val candidate = candidates.getOrNull(index) ?: Candidate("")
            view?.apply {
                tag = candidate.takeIf { it.word.isNotEmpty() }
                text = candidate.word
                isEnabled = candidate.word.isNotEmpty()
                typeface = if (candidate.isCorrection) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                setTextColor(this@ColibryKeyboardPreviewView.colors.suggestionText)
            }
        }
    }

    private fun buildRow(
        keys: List<KeyDef>,
        sideInset: Boolean = false,
    ): LinearLayout = LinearLayout(context).apply {
        orientation = HORIZONTAL
        layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(ROW_HEIGHT_DP + ROW_GAP_DP))
        gravity = Gravity.CENTER
        if (sideInset) addView(makeRowSpacer(start = true))
        keys.forEach { addView(makeKey(it)) }
        if (sideInset) addView(makeRowSpacer(start = false))
    }

    private fun makeRowSpacer(start: Boolean): View = View(context).apply {
        layoutParams = lp(0, dp(KEY_HEIGHT_DP), 0.5f).apply {
            if (start) leftMargin = dp(2) else rightMargin = dp(2)
        }
    }

    private fun keyIconRes(key: KeyDef): Int = when (key.action) {
        Action.Shift -> R.drawable.ic_shift
        Action.Backspace -> R.drawable.ic_backspace
        Action.Emoji -> R.drawable.ic_emoji_emotions
        Action.Enter -> R.drawable.ic_keyboard_return
        else -> 0
    }

    private fun makeKey(key: KeyDef): View {
        val isFunction = key.action != Action.Character
        val isSpace = key.action == Action.Space
        var alternates = emptyList<String>()
        val iconRes = keyIconRes(key)
        val view = if (iconRes != 0) ImageView(context) else TextView(context)
        val keyDrawable = keyBackground(key, false)
        if (key.action == Action.Shift || key.label.singleOrNull()?.isLetter() == true) {
            shiftTargets[view] = key
        }
        return view.apply {
            isHapticFeedbackEnabled = true
            contentDescription = keyDescription(key)
            if (this is TextView) {
                gravity = Gravity.CENTER
                text = displayLabel(key)
                includeFontPadding = false
                isAllCaps = false
                setTextColor(
                    if (isFunction) this@ColibryKeyboardPreviewView.colors.functionText
                    else this@ColibryKeyboardPreviewView.colors.text,
                )
                textSize = when {
                    isSpace -> 12f
                    isFunction -> 19f
                    else -> 23f
                }
            } else if (this is ImageView) {
                setScaleType(ImageView.ScaleType.CENTER)
                setImageResource(iconRes)
                setImageTintList(ColorStateList.valueOf(this@ColibryKeyboardPreviewView.colors.functionText))
                setPadding(dp(12), dp(12), dp(12), dp(12))
            }
            layoutParams = lp(0, ViewGroup.LayoutParams.MATCH_PARENT, key.weight)
            background = keyDrawable
            isSoundEffectsEnabled = false
            if (isSpace) setOnLongClickListener { switchLanguage(); true }
            setOnClickListener { handleKey(key) }
            setOnTouchListener { pressedView, event ->
                if (event.actionMasked != MotionEvent.ACTION_DOWN && activePressedView !== pressedView) {
                    return@setOnTouchListener true
                }
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        activePressedView?.let { previous ->
                            (previous.background as? KeyboardKeyBackgroundDrawable)?.setPressedState(false)
                            if (!longPressActive) previous.performClick()
                        }
                        alternates = alternateOptions(key)
                        cancelPendingLongPress()
                        dismissAlternatePopup()
                        longPressActive = false
                        dismissPopup()
                        activePressedView = pressedView
                        feedback(pressedView)
                        keyDrawable.setPressedState(true)
                        if (popupEnabled && key.action == Action.Character) {
                            showPopup(pressedView, displayLabel(key))
                        }
                        if (isSpace) {
                            longPressRunnable = Runnable {
                                if (activePressedView !== pressedView) return@Runnable
                                keyDrawable.setPressedState(false)
                                activePressedView = null
                                pressedView.performLongClick()
                            }.also { handler.postDelayed(it, android.view.ViewConfiguration.getLongPressTimeout().toLong().coerceAtLeast(450L)) }
                        } else if (alternates.size > 1) {
                            longPressRunnable = Runnable {
                                if (activePressedView === pressedView) {
                                    dismissPopup()
                                    showAlternatePopup(pressedView, alternates)
                                    longPressActive = true
                                }
                            }
                            longPressRunnable?.let { handler.postDelayed(it, 400L) }
                        }
                        true
                    }
                    MotionEvent.ACTION_MOVE -> {
                        if (longPressActive) highlightAlternate(event.rawX, event.rawY)
                        else if (!isTouchInside(pressedView, event)) cancelPendingLongPress()
                        true
                    }
                    MotionEvent.ACTION_UP -> {
                        val releasedInside = isTouchInside(pressedView, event)
                        cancelPendingLongPress()
                        val alternateWasActive = longPressActive
                        val selected = alternates.getOrNull(selectedAlternateIndex)
                        keyDrawable.setPressedState(false)
                        dismissAlternatePopup()
                        dismissPopup()
                        longPressActive = false
                        activePressedView = null
                        if (alternateWasActive) insertText(selected ?: displayLabel(key))
                        else if (releasedInside) pressedView.performClick()
                        true
                    }
                    MotionEvent.ACTION_CANCEL -> {
                        cancelPendingLongPress()
                        keyDrawable.setPressedState(false)
                        dismissAlternatePopup()
                        dismissPopup()
                        longPressActive = false
                        activePressedView = null
                        true
                    }
                    else -> true
                }
            }
        }
    }
    private fun isTouchInside(view: View, event: MotionEvent): Boolean =
        event.x >= -touchSlop && event.x < view.width + touchSlop &&
            event.y >= -touchSlop && event.y < view.height + touchSlop

    private fun keyBackground(key: KeyDef, pressed: Boolean): KeyboardKeyBackgroundDrawable {
        val colors = this@ColibryKeyboardPreviewView.colors
        val isFunction = key.action != Action.Character
        val base = if (isFunction) colors.function else colors.key
        val radius = when {
            key.action == Action.Space -> dp(18).toFloat()
            key.action == Action.Symbols || key.action == Action.Enter -> dp(27).toFloat()
            else -> dp(13).toFloat()
        }
        return KeyboardKeyBackgroundDrawable(
            normalStart = ColorUtils.blendARGB(base, colors.gradientStart, 0.16f),
            normalEnd = ColorUtils.blendARGB(base, colors.gradientEnd, 0.16f),
            pressedColor = if (isFunction) ColorUtils.blendARGB(base, colors.accent, .45f) else colors.pressed,
            borderColor = colors.border,
            accentColor = colors.accent,
            radius = radius,
            gradientEnabled = colors.gradientEnabled,
            active = key.action == Action.Shift && capsLock,
            inset = dp(2).toFloat(),
        ).also { it.setPressedState(pressed) }
    }

    private fun refreshShift() {
        for ((view, key) in shiftTargets) {
            if (view is TextView) view.text = displayLabel(key)
            if (view is ImageView) {
                (view.background as KeyboardKeyBackgroundDrawable).setActiveState(capsLock)
                view.imageTintList = ColorStateList.valueOf(when {
                    capsLock -> readableColor(colors.functionText, colors.accent)
                    shift -> readableColor(colors.accent, colors.function)
                    else -> colors.functionText
                })
            }
            view.contentDescription = keyDescription(key)
        }
    }

    private fun handleKey(key: KeyDef) {
        when (key.action) {
            Action.Character -> insertText(displayLabel(key))
            Action.Shift -> {
                val now = android.os.SystemClock.uptimeMillis()
                if (lastShiftTap != 0L && now - lastShiftTap < 300) {
                    capsLock = !capsLock
                    shift = capsLock
                } else {
                    shift = !shift
                    capsLock = false
                }
                lastShiftTap = if (capsLock) 0L else now
                refreshShift()
            }
            Action.Symbols -> {
                symbols = !symbols
                extendedSymbols = false
                emojiMode = false
                shift = false
                capsLock = false
                buildAll()
            }
            Action.ExtendedSymbols -> {
                extendedSymbols = !extendedSymbols
                symbols = true
                buildAll()
            }
            Action.NumberSymbols -> {
                extendedSymbols = true
                symbols = true
                buildAll()
            }
            Action.Space -> insertSpace()
            Action.Enter -> insertText("\n")
            Action.Backspace -> deleteBackward()
            Action.Emoji -> setEmojiMode(!emojiMode)
        }
    }

    private var lastShiftTap = 0L

    private fun insertSpace() {
        val best = candidates.getOrNull(1)
        val before = textBeforeCursor()
        val current = CURRENT_WORD_PATTERN.find(before)?.value.orEmpty()
        val context = precedingWords(before, current)
        if (autocorrectMode == "apply" && current.isNotEmpty() && best?.isCorrection == true && best?.isAutoCorrection == true) {
            replaceCurrentWord(best.word)
        } else {
            if (current.isNotEmpty()) {
                predictor.observeCommittedWord(
                    current,
                    context.getOrNull(0),
                    context.getOrNull(1),
                )
            }
            insertText(" ")
        }
    }

    private fun acceptSuggestion(candidate: Candidate) {
        replaceCurrentWord(candidate.word, candidate.isTypedWord)
    }

    private fun replaceCurrentWord(replacement: String, rejectedCorrection: Boolean = false) {
        val before = textBeforeCursor()
        val current = CURRENT_WORD_PATTERN.find(before)?.value.orEmpty()
        val context = precedingWords(before, current)
        val match = CURRENT_WORD_PATTERN.find(before)
        val start = match?.range?.first ?: before.length
        text = text.substring(0, start) + replacement + " " + text.substring(cursor)
        cursor = start + replacement.length + 1
        if (rejectedCorrection) {
            predictor.recordCorrectionRejection(
                current.ifEmpty { replacement },
                context.getOrNull(0),
                context.getOrNull(1),
            )
        } else {
            predictor.observeCommittedWord(
                replacement,
                context.getOrNull(0),
                context.getOrNull(1),
            )
        }
        notifyTextChanged()
    }

    private fun precedingWords(text: String, current: String): List<String> {
        val words = WORD_TOKEN_PATTERN.findAll(text).map { it.value }.toList()
        val withoutCurrent = if (words.lastOrNull()?.equals(current, ignoreCase = true) == true) {
            words.dropLast(1)
        } else {
            words
        }
        return withoutCurrent.takeLast(2).reversed()
    }

    private fun insertText(value: String) {
        val valueToInsert = if (shift && value.length == 1 && value[0].isLetter()) {
            value.uppercase(Locale.getDefault())
        } else {
            value
        }
        text = text.substring(0, cursor) + valueToInsert + text.substring(cursor)
        cursor += valueToInsert.length
        lastShiftTap = 0L
        if (shift && !capsLock && valueToInsert.length == 1 && valueToInsert[0].isLetter()) {
            shift = false
            refreshShift()
        }
        notifyTextChanged()
        scheduleSuggestionUpdate()
    }

    private fun deleteBackward() {
        if (cursor <= 0) return
        val start = if (android.os.Build.VERSION.SDK_INT >= 24) {
            android.icu.text.BreakIterator.getCharacterInstance(Locale.ROOT).run {
                setText(this@ColibryKeyboardPreviewView.text)
                preceding(cursor).coerceAtLeast(0)
            }
        } else text.offsetByCodePoints(cursor, -1)
        text = text.removeRange(start, cursor)
        cursor = start
        notifyTextChanged()
        scheduleSuggestionUpdate()
    }

    private fun pasteClipboard() {
        val clip = clipboard.primaryClip ?: return
        if (clip.itemCount == 0) return
        val value = clip.getItemAt(0).coerceToText(context).toString()
        if (value.isNotEmpty()) insertText(value)
    }


    private fun alternateOptions(key: KeyDef): List<String> {
        val base = key.label.singleOrNull()?.lowercaseChar() ?: return emptyList()
        val options = (if (languageTag.startsWith("ro")) romanianAccents[base] else null)
            ?: alternateMap[base] ?: return emptyList()
        if (options.size < 2) return emptyList()
        return if (displayLabel(key).firstOrNull()?.isUpperCase() == true && base.isLetter()) {
            options.map { it.replaceFirstChar { char -> char.uppercase(Locale.getDefault()) } }
        } else {
            options
        }
    }

    private fun showAlternatePopup(anchor: View, options: List<String>) {
        dismissAlternatePopup()
        val container = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), dp(5), dp(6), dp(5))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadii = FloatArray(8) { dp(14).toFloat() }
                setColor(this@ColibryKeyboardPreviewView.colors.popupBackground)
                setStroke(dp(1), this@ColibryKeyboardPreviewView.colors.border)
            }
        }
        options.forEach { option ->
            container.addView(TextView(context).apply {
                text = option
                gravity = Gravity.CENTER
                includeFontPadding = false
                setTextColor(this@ColibryKeyboardPreviewView.colors.popupText)
                textSize = 22f
                typeface = Typeface.DEFAULT_BOLD
                layoutParams = lp(dp(42), dp(42))
                background = alternateOptionBackground(false)
            })
        }
        selectedAlternateIndex = 0
        if (container.childCount > 0) {
            container.getChildAt(0).background = alternateOptionBackground(true)
        }
        val width = options.size * dp(42) + dp(12)
        val window = PopupWindow(container, width, dp(52), false).apply {
            elevation = 14f
            isOutsideTouchable = false
            isClippingEnabled = false
        }
        if (showPopupWindowSafely(window, anchor, anchor.width / 2 - width / 2, -anchor.height - dp(58))) {
            alternatePopup = window
        }
    }

    private fun highlightAlternate(touchX: Float, touchY: Float) {
        val activePopup = alternatePopup ?: return
        if (!activePopup.isShowing) return
        val container = activePopup.contentView as? LinearLayout ?: return
        if (container.childCount == 0) return
        val location = IntArray(2)
        container.getLocationOnScreen(location)
        val inside = touchX >= location[0] && touchX <= location[0] + container.width &&
            touchY >= location[1] && touchY <= location[1] + container.height
        val index = if (inside) {
            val optionWidth = (container.width.toFloat() / container.childCount).coerceAtLeast(1f)
            ((touchX - location[0]) / optionWidth).toInt().coerceIn(0, container.childCount - 1)
        } else {
            0
        }
        if (index != selectedAlternateIndex) {
            for (i in 0 until container.childCount) {
                container.getChildAt(i).background = alternateOptionBackground(i == index)
            }
            selectedAlternateIndex = index
            if (vibrate && !performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)) {
                performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            }
        }
    }

    private fun alternateOptionBackground(selected: Boolean): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadii = FloatArray(8) { dp(8).toFloat() }
            setColor(
                if (selected) ColorUtils.setAlphaComponent(this@ColibryKeyboardPreviewView.colors.accent, 0x55)
                else Color.TRANSPARENT,
            )
        }

    private fun cancelPendingLongPress() {
        longPressRunnable?.let(handler::removeCallbacks)
        longPressRunnable = null
    }

    private fun dismissAlternatePopup() {
        alternatePopup?.dismiss()
        alternatePopup = null
        selectedAlternateIndex = -1
    }
    private fun showPopup(anchor: View, label: String) {
        if (!popupEnabled || label.isEmpty() || label == " ") return
        dismissPopup()
        val labelView = keyPopupText ?: TextView(context).apply {
            gravity = Gravity.CENTER
            includeFontPadding = false
            setTextColor(this@ColibryKeyboardPreviewView.colors.popupText)
            textSize = 26f
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadii = FloatArray(8) { dp(10).toFloat() }
                setColor(this@ColibryKeyboardPreviewView.colors.popupBackground)
                setStroke(dp(2), this@ColibryKeyboardPreviewView.colors.accent)
            }
        }.also { keyPopupText = it }
        labelView.text = label
        val window = keyPopupWindow ?: PopupWindow(labelView, dp(52), dp(52), false).apply {
            elevation = 12f
            isOutsideTouchable = true
            isClippingEnabled = false
        }.also { keyPopupWindow = it }
        if (showPopupWindowSafely(window, anchor, anchor.width / 2 - dp(26), -anchor.height - dp(58))) {
            popup = window
        }
    }

    private fun matchCase(word: String, prefix: String): String =
        if (prefix.firstOrNull()?.isUpperCase() == true) {
            word.replaceFirstChar { it.uppercase(Locale.getDefault()) }
        } else {
            word
        }

    private fun dismissPopup() {
        popup?.dismiss()
        popup = null
    }
    private fun textBeforeCursor(): String = text.substring(0, cursor)

    private fun currentWord(): String =
        CURRENT_WORD_PATTERN.find(textBeforeCursor())?.value.orEmpty()

    private fun keyDescription(key: KeyDef): String = when (key.action) {
        Action.Shift -> "Shift"
        Action.Symbols -> "Symbols"
        Action.Space -> "Space, hold to change language"
        Action.Enter -> "Enter"
        Action.Backspace -> "Backspace"
        Action.Emoji -> "Emoji"
        Action.ExtendedSymbols -> "More symbols"
        Action.NumberSymbols -> "Number symbols"
        Action.Character -> displayLabel(key)
    }

    private fun displayLabel(key: KeyDef): String {
        return when (key.action) {
            Action.Shift -> if (capsLock) "⇪" else "⇧"
            Action.Symbols -> if (symbols) "ABC" else "?123"
            Action.ExtendedSymbols -> if (extendedSymbols) "?123" else "=\\<"
            Action.NumberSymbols -> "1234"
            Action.Space -> if (languageTag.startsWith("ro")) "Română" else "English"
            Action.Enter -> "\n"
            Action.Backspace -> "⌫"
            Action.Emoji -> "\u263A"
            Action.Character -> if (
                shift && key.label.length == 1 && key.label[0].isLetter()
            ) {
                key.label.uppercase(Locale.getDefault())
            } else {
                key.label
            }
        }
    }

    private fun notifyTextChanged() {
        channel.invokeMethod(
            "textChanged",
            mapOf("text" to text, "selection" to cursor),
        )
    }

    private fun applyOneHandedPadding() {
        val bottomInset = dp(KEYBOARD_BASELINE_INSET_DP + verticalOffset)
        when (oneHandedMode) {
            "left" -> setPadding(0, 0, dp(52), bottomInset)
            "right" -> setPadding(dp(52), 0, 0, bottomInset)
            else -> setPadding(0, 0, 0, bottomInset)
        }
    }

    private fun feedback(view: View) {
        if (vibrate) {
            view.isHapticFeedbackEnabled = true
            if (!view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)) {
                view.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            }
        }
        if (sound) audioManager.playSoundEffect(AudioManager.FX_KEY_CLICK)
    }

    private fun readableColor(foreground: Int, background: Int): Int {
        val safeForeground = ColorUtils.setAlphaComponent(foreground, 255)
        val safeBackground = ColorUtils.setAlphaComponent(background, 255)
        if (ColorUtils.calculateContrast(safeForeground, safeBackground) >= 4.5) {
            return safeForeground
        }
        val blackContrast = ColorUtils.calculateContrast(Color.BLACK, safeBackground)
        val whiteContrast = ColorUtils.calculateContrast(Color.WHITE, safeBackground)
        return if (blackContrast >= whiteContrast) Color.BLACK else Color.WHITE
    }
    private fun color(name: String, fallback: Int): Int {
        val value = params[name]
        return when (value) {
            is Int -> value
            is Long -> value.toInt()
            is Double -> value.toInt()
            else -> fallback
        }
    }

    private fun boolean(name: String, fallback: Boolean): Boolean =
        (params[name] as? Boolean) ?: fallback

    private fun string(name: String, fallback: String): String =
        params[name]?.toString() ?: fallback

    private fun integer(name: String, fallback: Int): Int =
        (params[name] as? Number)?.toInt() ?: fallback

    private fun lp(width: Int, height: Int, weight: Float = 0f): LayoutParams =
        LayoutParams(width, height).apply { this.weight = weight }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    private fun letterRows(): List<List<KeyDef>> = listOf(
        listOf(
            KeyDef("q"), KeyDef("w"), KeyDef("e"), KeyDef("r"), KeyDef("t"),
            KeyDef("y"), KeyDef("u"), KeyDef("i"), KeyDef("o"), KeyDef("p"),
        ),
        listOf(
            KeyDef("a"), KeyDef("s"), KeyDef("d"), KeyDef("f"), KeyDef("g"),
            KeyDef("h"), KeyDef("j"), KeyDef("k"), KeyDef("l"),
        ),
        listOf(
            KeyDef("", Action.Shift, 1.5f), KeyDef("z"), KeyDef("x"), KeyDef("c"),
            KeyDef("v"), KeyDef("b"), KeyDef("n"), KeyDef("m"),
            KeyDef("", Action.Backspace, 1.5f),
        ),
        listOf(
            KeyDef("", Action.Symbols, 1.5f), KeyDef(","),
            KeyDef("", Action.Emoji), KeyDef("", Action.Space, 4f),
            KeyDef("."), KeyDef("", Action.Enter, 1.5f),
        ),
    )

    private fun symbolRows(): List<List<KeyDef>> = if (extendedSymbols) listOf(
        listOf(
            KeyDef("~"), KeyDef("\u0060"), KeyDef("|"), KeyDef("·"), KeyDef("√"),
            KeyDef("π"), KeyDef("÷"), KeyDef("×"), KeyDef("§"), KeyDef("Δ"),
        ),
        listOf(
            KeyDef("£"), KeyDef("Φ"), KeyDef("€"), KeyDef("¥"), KeyDef("^"),
            KeyDef("°"), KeyDef("="), KeyDef("{"), KeyDef("}"), KeyDef("\\"),
        ),
        listOf(
            KeyDef("", Action.ExtendedSymbols), KeyDef("%"), KeyDef("©"),
            KeyDef("®"), KeyDef("™"), KeyDef("✓"), KeyDef("["), KeyDef("]"),
            KeyDef("", Action.Backspace, 1.5f),
        ),
        listOf(
            KeyDef("", Action.Symbols, 1.5f), KeyDef("<"),
            KeyDef("", Action.NumberSymbols), KeyDef("", Action.Space, 4f),
            KeyDef(">"), KeyDef("", Action.Enter, 1.5f),
        ),
    ) else listOf(
        listOf(
            KeyDef("1"), KeyDef("2"), KeyDef("3"), KeyDef("4"), KeyDef("5"),
            KeyDef("6"), KeyDef("7"), KeyDef("8"), KeyDef("9"), KeyDef("0"),
        ),
        listOf(
            KeyDef("@"), KeyDef("#"), KeyDef("$"), KeyDef("_"), KeyDef("&"),
            KeyDef("-"), KeyDef("+"), KeyDef("("), KeyDef(")"), KeyDef("/"),
        ),
        listOf(
            KeyDef("", Action.ExtendedSymbols, 1.5f), KeyDef("*"), KeyDef("\""),
            KeyDef("'"), KeyDef(":"), KeyDef(";"), KeyDef("!"), KeyDef("?"),
            KeyDef("", Action.Backspace, 1.5f),
        ),
        listOf(
            KeyDef("", Action.Symbols, 1.5f), KeyDef(","),
            KeyDef("", Action.NumberSymbols), KeyDef("", Action.Space, 4f),
            KeyDef("="), KeyDef("."), KeyDef("", Action.Enter, 1.5f),
        ),
    )
    private fun numberRow(): List<KeyDef> = listOf(
        KeyDef("1"), KeyDef("2"), KeyDef("3"), KeyDef("4"), KeyDef("5"),
        KeyDef("6"), KeyDef("7"), KeyDef("8"), KeyDef("9"), KeyDef("0"),
    )
}

class ColibryKeyboardPreviewPlatformView(
    context: Context,
    viewId: Int,
    messenger: BinaryMessenger,
    creationParams: Map<*, *>?,
) : io.flutter.plugin.platform.PlatformView {
    private val view = ColibryKeyboardPreviewView(context, viewId, messenger, creationParams)

    override fun getView(): View = view

    override fun dispose() = view.dispose()
}

class ColibryKeyboardPreviewFactory(
    messenger: BinaryMessenger,
) : io.flutter.plugin.platform.PlatformViewFactory(io.flutter.plugin.common.StandardMessageCodec.INSTANCE) {
    private val binaryMessenger = messenger

    override fun create(
        context: Context,
        viewId: Int,
        args: Any?,
    ): io.flutter.plugin.platform.PlatformView =
        ColibryKeyboardPreviewPlatformView(
            context,
            viewId,
            binaryMessenger,
            args as? Map<*, *>,
        )
}
