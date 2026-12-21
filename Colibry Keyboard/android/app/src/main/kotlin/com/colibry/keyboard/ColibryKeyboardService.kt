package com.colibry.keyboard

import android.annotation.SuppressLint

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.inputmethodservice.InputMethodService
import android.media.AudioManager
import android.os.Handler
import android.os.Build
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.os.Trace
import android.util.Log
import android.widget.Toast
import android.provider.Settings
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.ExtractedTextRequest
import android.view.inputmethod.InputConnection
import android.view.inputmethod.InputMethodManager
import android.view.inputmethod.InputMethodSubtype
import android.view.textservice.SentenceSuggestionsInfo
import android.view.textservice.SpellCheckerSession
import android.view.textservice.SuggestionsInfo
import android.view.textservice.TextInfo
import android.view.textservice.TextServicesManager
import android.text.InputType
import android.widget.LinearLayout
import android.widget.ImageView
import android.widget.PopupWindow
import android.widget.TextView
import androidx.core.content.edit
import androidx.core.graphics.ColorUtils
import androidx.core.graphics.toColorInt
import androidx.emoji2.emojipicker.EmojiPickerView
import androidx.emoji2.emojipicker.RecentEmojiProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.Executors

internal val romanianAccents = mapOf(
    'a' to listOf("a", "ă", "â", "á", "à", "ä"),
    'i' to listOf("i", "î", "í", "ì", "ï"),
    's' to listOf("s", "ș", "š"),
    't' to listOf("t", "ț"),
)

class ColibryKeyboardService : InputMethodService() {

    companion object {
        private const val RECENT_EMOJI_KEY = "recent_emoji_history"
        private const val RECENT_EMOJI_SEPARATOR = "\u001F"
        private const val RECENT_EMOJI_LIMIT = 32
        // Compact Gboard-style geometry. The 35dp inset reserves the system
        // navigation/gesture area; user offset is added above this baseline.
        private const val KEY_HEIGHT_DP = 47
        private const val ROW_HEIGHT_DP = 51
        private const val ROW_GAP_DP = 4
        private const val SUGGESTION_HEIGHT_DP = 48
        private const val SUGGESTION_GAP_DP = 2
        private const val EMOJI_PANEL_HEIGHT_DP = 224
        private const val EMOJI_BAR_HEIGHT_DP = 48
        private const val KEYBOARD_BASELINE_INSET_DP = 35
        private const val QUICK_SETTINGS_HEIGHT_DP = 48
        private const val CLIPBOARD_DATABASE_NAME = "zenith_keyboard.db"
        private const val CLIPBOARD_TABLE = "clipboard"
        private const val CLIPBOARD_MAX_ITEMS = 500
        private const val CLIPBOARD_DEFAULT_EXPIRY_MINUTES = 15
        private val CURRENT_WORD_PATTERN: Regex = Regex("([\\p{L}\\p{M}']+)$")
        private val WORD_TOKEN_PATTERN: Regex = Regex("[\\p{L}\\p{M}']+")
    }

    @SuppressLint("AppCompatCustomView")
    private class KeyboardKeyView(context: Context) : TextView(context) {
        override fun performClick(): Boolean {
            super.performClick()
            return true
        }
    }

    private var ic: InputConnection? = null
    private var shiftOn = false
    private var capsLock = false
    private var symbolsMode = false
    private var extendedSymbolsMode = false
    private var emojiMode = false
    private var imeAction = EditorInfo.IME_ACTION_NONE
    private var keyboardRoot: LinearLayout? = null
    private var suggestionBar: LinearLayout? = null
    private val suggestionViews = arrayOfNulls<TextView>(3)
    private var popup: PopupWindow? = null
    private var keyPreviewText: TextView? = null
    private var keyPreviewWindow: PopupWindow? = null
    private var keyPreviewTheme: ThemeColors? = null
    private var accentPopup: PopupWindow? = null
    private val handler = Handler(Looper.getMainLooper())
    private val clipboardCaptureRunnable = Runnable { captureClipboardHistory() }
    private val clipboardListener = ClipboardManager.OnPrimaryClipChangedListener {
        handler.removeCallbacks(clipboardCaptureRunnable)
        handler.postDelayed(clipboardCaptureRunnable, 50L)
    }

    private var backspaceRepeating = false
    private var backspaceRepeatStarted = false
    private var quickSettingsVisible = false
    @Volatile
    private var destroyed = false
    @Volatile private var inputSessionId = 0
    private var lastShiftTapTime = 0L
    private var currentInputType = 0
    @Volatile
    private var privateInput = false
    private var suggestionsAllowed = true

    private var vibrateOnPress = true
    private var popupOnKeyPress = true
    private var soundOnPress = false
    private var autoCapitalize = true
    private var themeId = "dark_clean"
    private var oneHandedMode = "none"
    private var verticalOffsetDp = 0
    private var showNumberRow = true
    private var predictionEnabled = true
    private var autocorrectMode = "apply"
    // Confine the mutable model, ranking and preference serialization to one thread.
    private val predictionWorker = Executors.newSingleThreadExecutor {
        Thread(it, "KeyboardPredictions").apply { isDaemon = true }
    }
    private val predictor by lazy {
        PredictionEngine(getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE))
    }
    private var languageTag = "en-US"
    private var spellCheckerSession: SpellCheckerSession? = null
    private var spellingWord = ""
    private var spellingSessionId = 0
    private var visibleCandidates: List<SuggestionCandidate> = emptyList()
    private var renderedSuggestionText = ""
    private var lastAutoCorrection: AutoCorrection? = null

    private var languageServices: LanguageServices? = null
    private var spellCheckRunnable: Runnable? = null
    private var suggestionUpdateRunnable: Runnable? = null
    @Volatile private var suggestionRequestId = 0L

    private val spellCheckerListener = object : SpellCheckerSession.SpellCheckerSessionListener {
        override fun onGetSuggestions(results: Array<SuggestionsInfo>) {
            if (destroyed) return
            handler.post {
                if (!destroyed) {
                    applySpellingSuggestions(results.flatMap(::extractSuggestions))
                }
            }
        }

        override fun onGetSentenceSuggestions(results: Array<SentenceSuggestionsInfo>) {
            if (destroyed) return
            handler.post {
                if (!destroyed) {
                    val suggestions = results.flatMap { sentence ->
                        (0 until sentence.suggestionsCount).flatMap { index ->
                            extractSuggestions(sentence.getSuggestionsInfoAt(index))
                        }
                    }
                    applySpellingSuggestions(suggestions)
                }
            }
        }
    }
    private val audioManager: AudioManager by lazy {
        getSystemService(Context.AUDIO_SERVICE) as AudioManager
    }

    private var clipboardManager: ClipboardManager? = null
    private var clipboardHistoryEnabled = false
    private var clipboardExpiryMinutes = CLIPBOARD_DEFAULT_EXPIRY_MINUTES
    private val clipboardDatabaseExecutor = Executors.newSingleThreadExecutor {
        Thread(it, "ColibryKeyboardClipboard").apply { isDaemon = true }
    }

    private var spaceActive = false
    private var backspaceSwipeX = 0f
    private var backspaceWordDeleted = false
    private var spaceMoved = false
    private var spaceLastX = 0f
    private val cursorStep get() = dp(8).toFloat()

    private var longPressRunnable: Runnable? = null
    private var isLongPressActive = false
    private var longPressAccents: List<String> = emptyList()
    private var selectedAccentIndex = -1
    private var keyDownRawX = 0f
    private var keyDownRawY = 0f
    private val touchSlop by lazy { ViewConfiguration.get(this).scaledTouchSlop }
    private val accentLongPressMs by lazy {
        ViewConfiguration.getLongPressTimeout().toLong().coerceAtLeast(450L)
    }
    private var pendingKeyPopupAnchor: View? = null
    private var pendingKeyPopupLabel = ""
    private val keyPopupTask = Runnable {
        val anchor = pendingKeyPopupAnchor
        val label = pendingKeyPopupLabel
        pendingKeyPopupAnchor = null
        pendingKeyPopupLabel = ""
        if (anchor != null && !destroyed && anchor.isShown && anchor.windowToken != null &&
            !isLongPressActive
        ) {
            showPopup(anchor, label)
        }
    }

    private val glideSequence = StringBuilder(32)
    private var glideInProgress = false
    private val glideKeyViews = mutableMapOf<Int, View>()
    private var activeKey: View? = null
    private var shiftKey: ImageView? = null
    private var lastSpaceTime = 0L
    private var lastSpaceContext = ""
    private var useGradients = false
    private val point = IntArray(2)
    private val letterBounds = Array(26) { android.graphics.Rect() }
    private var boundsReady = false
    private val inputClass get() = currentInputType and InputType.TYPE_MASK_CLASS
    private val numberPad get() = inputClass == InputType.TYPE_CLASS_NUMBER ||
        inputClass == InputType.TYPE_CLASS_PHONE || inputClass == InputType.TYPE_CLASS_DATETIME
    private val returnLabel get() = when (imeAction) {
        EditorInfo.IME_ACTION_SEARCH -> "Search"
        EditorInfo.IME_ACTION_GO -> "Go"
        EditorInfo.IME_ACTION_SEND -> "Send"
        EditorInfo.IME_ACTION_NEXT -> "Next"
        EditorInfo.IME_ACTION_PREVIOUS -> "Prev"
        EditorInfo.IME_ACTION_DONE -> "Done"
        else -> "Enter"
    }

    private data class PendingLearning(
        val word: String,
        val previousWord: String?,
        val previousPreviousWord: String?,
        val sessionId: Int,
    )

    private val pendingLearning = ArrayDeque<PendingLearning>()
    private var learningFlushScheduled = false
    private val learningFlushRunnable = Runnable {
        learningFlushScheduled = false
        if (destroyed || !suggestionsAllowed) {
            pendingLearning.clear()
            return@Runnable
        }
        val observations = ArrayList<PredictionEngine.WordObservation>(pendingLearning.size)
        while (pendingLearning.isNotEmpty()) {
            val pending = pendingLearning.removeFirst()
            if (pending.sessionId == inputSessionId) {
                observations += PredictionEngine.WordObservation(
                    pending.word,
                    pending.previousWord,
                    pending.previousPreviousWord,
                )
            }
        }
        if (observations.isNotEmpty()) {
            val locale = languageTag
            predictionWorker.execute {
                predictor.setLocale(locale)
                predictor.observeCommittedWords(observations)
            }
        }
    }

    private val accentMap = mapOf(
        'a' to listOf("a", "\u00e1", "\u00e0", "\u00e2", "\u00e4", "\u00e3"),
        'e' to listOf("e", "\u00e9", "\u00e8", "\u00ea", "\u00eb"),
        'i' to listOf("i", "\u00ed", "\u00ec", "\u00ee", "\u00ef"),
        'o' to listOf("o", "\u00f3", "\u00f2", "\u00f4", "\u00f6", "\u00f5"),
        'u' to listOf("u", "\u00fa", "\u00f9", "\u00fb", "\u00fc"),
        'n' to listOf("n", "\u00f1"),
        's' to listOf("s", "\u0161"),
        'c' to listOf("c", "\u00e7"),
        'l' to listOf("l", "\u0142"),
    )
    private val punctuationAlternates = mapOf(
        ',' to listOf(",", "!", "?"),
        '.' to listOf(".", "!", "?"),
        '-' to listOf("-", "_", "\u2014"),
        '/' to listOf("/", "\\"),
    )
    private val digitAlternates = mapOf(
        '1' to listOf("1", "!", "\u00b9"),
        '2' to listOf("2", "@", "\u00b2"),
        '3' to listOf("3", "#", "\u00b3"),
        '4' to listOf("4", "$"),
        '5' to listOf("5", "%"),
        '6' to listOf("6", "^"),
        '7' to listOf("7", "&"),
        '8' to listOf("8", "*"),
        '9' to listOf("9", "("),
        '0' to listOf("0", ")"),
    )

    private fun alternateOptions(key: KeyDef): List<String> {
        val base = key.label.singleOrNull()?.lowercaseChar() ?: return emptyList()
        val local = if (languageTag.startsWith("ro")) romanianAccents[base] else null
        val options = local ?: accentMap[base] ?: punctuationAlternates[base] ?: digitAlternates[base]
            ?: return emptyList()
        if (options.size < 2) return emptyList()
        return if (shiftOn && base.isLetter()) {
            options.map { it.replaceFirstChar { char -> char.uppercase(Locale.getDefault()) } }
        } else {
            options
        }
    }
    private val dictionary = setOf(
        "the","and","you","for","that","with","this","have","from","your",
        "are","was","not","but","what","all","were","when","can","there",
        "been","has","had","would","will","each","which","their","time",
        "about","just","like","than","them","into","some","could","other",
        "more","very","when","come","made","after","also","did","many",
        "before","must","while","should","between","being","where","those",
        "then","first","going","still","never","under","might","hello","world",
        "please","thank","sorry","help","here","they","know","want","look",
        "think","need","make","take","come","over","back","good","great",
        "much","sure","such","only","even","most","well","really","thing",
        "things","people","going","about","could","should","every","these",
        "there","where","their","which","those","after","first","still",
        "never","under","between","being","because","something","nothing",
        "anything","another","maybe","already","around","again","always",
        "together","however","perhaps","important","different","enough",
        "beautiful","wonderful","everything","everyone","sometimes","someone",
        "anyone","everyone","today","tomorrow","yesterday","morning","evening",
        "night","yes","no","okay","fine","now","here","why","how",
        "one","two","three","four","five","six","seven","eight","nine","ten",
        "love","hate","happy","sad","mad","glad","proud","food","water",
        "house","home","place","work","school","friend","family","child",
        "book","read","write","speak","listen","hear","see","look","watch",
        "play","stop","start","finish","open","close","give","take","find",
        "show","tell","ask","answer","use","go","run","walk","eat","drink",
        "sleep","dream","live","learn","teach","build","break","try","fail",
        "win","lose","keep","let","put","last","name","first","full","email",
        "phone","number","address","monday","tuesday","wednesday","thursday",
        "friday","saturday","sunday","january","february","march","april","may",
        "june","july","august","september","october","november","december",
        "morning","evening","night","afternoon","today","later","soon",
        "already","still","yet","also","too","very","really","quite","rather",
        "just","only","even","almost","enough","next","then","once",
        "hope","wish","dream","plan","goal","feel","believe","choose",
        "decide","start","stop","continue","begin","end","finish",
        "create","build","make","do","get","give","take","send","receive",
        "open","close","turn","push","pull","lift","drop","cut","break",
        "fix","change","run","walk","swim","fly","drive","ride","sleep",
        "wake","cook","clean","wash","fold","copy","paste","delete","save",
        "thanks","keyboard","colibry","message","tomorrow","quick","quickly",
    ).groupBy { it.first() }
    private val romanianDictionary = listOf(
        "salut", "bună", "bine", "mulțumesc", "pentru", "acum", "aici", "astăzi",
        "mâine", "foarte", "sunt", "este", "mesaj", "telefon", "acasă", "fac",
        "faci", "vreau", "poate", "trebuie", "unde", "când", "cum", "ești",
    ).groupBy { it.first() }

    private val backspaceRepeatAction = object : Runnable {
        override fun run() {
            if (!backspaceRepeating) return
            backspaceRepeatStarted = true
            handleBackspace()
            handler.postDelayed(this, 55L)
        }
    }

    private fun stopBackspaceRepeat() {
        backspaceRepeating = false
        handler.removeCallbacks(backspaceRepeatAction)
    }

    private data class SuggestionCandidate(
        val word: String,
        val isCorrection: Boolean = false,
        val isTypedWord: Boolean = false,
        val isAutoCorrection: Boolean = false,
    )

    private data class AutoCorrection(val original: String, val replacement: String)

    data class ThemeColors(
        val bg: Int, val keyBg: Int, val funcBg: Int, val keyBorder: Int,
        val text: Int, val accent: Int, val popupBg: Int, val suggestBg: Int,
        val popupText: Int, val funcText: Int = text, val suggestionText: Int = text,
        val keyPressed: Int = keyBg,
        val gradientStart: Int = bg,
        val gradientEnd: Int = bg,
        val gradientHighlight: Int = accent,
        val gradientHighlight2: Int = accent,
        val gradientAngle: Float = 135f,
        val gradientEnabled: Boolean = true,
    )

    private val themes = mapOf(
        "light_clean" to ThemeColors(
            bg = "#D0D0D8".toColorInt(),
            keyBg = "#F5F5F5".toColorInt(),
            funcBg = "#BDBDBD".toColorInt(),
            keyBorder = "#E0E0E0".toColorInt(),
            text = "#1A1A2E".toColorInt(),
            accent = "#448AFF".toColorInt(),
            popupBg = "#FFFFFFFF".toColorInt(),
            suggestBg = "#E8E8F0".toColorInt(),
            popupText = "#1A1A2E".toColorInt(),
            funcText = "#1A1A2E".toColorInt(),
            suggestionText = "#333366".toColorInt(),
        ),
        "dark_clean" to ThemeColors(
            bg = "#202124".toColorInt(),
            keyBg = "#3C4043".toColorInt(),
            funcBg = "#292A2D".toColorInt(),
            keyBorder = "#2D2E30".toColorInt(),
            text = "#E8EAED".toColorInt(),
            accent = "#8AB4F8".toColorInt(),
            popupBg = "#5F6368".toColorInt(),
            suggestBg = "#292A2D".toColorInt(),
            popupText = "#E8EAED".toColorInt(),
            funcText = "#DADCE0".toColorInt(),
            suggestionText = "#AECBFA".toColorInt(),
        ),
        "ocean_blue" to ThemeColors(
            bg = "#0F2840".toColorInt(),
            keyBg = "#1A3A5C".toColorInt(),
            funcBg = "#153050".toColorInt(),
            keyBorder = "#153050".toColorInt(),
            text = "#E0F0FF".toColorInt(),
            accent = "#40A0FF".toColorInt(),
            popupBg = "#1E4A70".toColorInt(),
            suggestBg = "#153050".toColorInt(),
            popupText = "#E0F0FF".toColorInt(),
            funcText = "#B0D8FF".toColorInt(),
            suggestionText = "#80D0FF".toColorInt(),
        ),
        "forest_green" to ThemeColors(
            bg = "#0F281A".toColorInt(),
            keyBg = "#1A3A28".toColorInt(),
            funcBg = "#153020".toColorInt(),
            keyBorder = "#153020".toColorInt(),
            text = "#E0F5E8".toColorInt(),
            accent = "#40D070".toColorInt(),
            popupBg = "#1E452E".toColorInt(),
            suggestBg = "#153020".toColorInt(),
            popupText = "#E0F5E8".toColorInt(),
            funcText = "#B0E8C0".toColorInt(),
            suggestionText = "#80E0A0".toColorInt(),
        ),
        "sunset_orange" to ThemeColors(
            bg = "#2E180E".toColorInt(),
            keyBg = "#4A2818".toColorInt(),
            funcBg = "#3A2010".toColorInt(),
            keyBorder = "#3A2010".toColorInt(),
            text = "#FFF0E0".toColorInt(),
            accent = "#FF7030".toColorInt(),
            popupBg = "#552E1A".toColorInt(),
            suggestBg = "#3A2010".toColorInt(),
            popupText = "#FFF0E0".toColorInt(),
            funcText = "#FFD0B0".toColorInt(),
            suggestionText = "#FFB080".toColorInt(),
        ),
        "midnight_purple" to ThemeColors(
            bg = "#1A0E28".toColorInt(),
            keyBg = "#2E1A45".toColorInt(),
            funcBg = "#241438".toColorInt(),
            keyBorder = "#241438".toColorInt(),
            text = "#F0E0FF".toColorInt(),
            accent = "#9040FF".toColorInt(),
            popupBg = "#352050".toColorInt(),
            suggestBg = "#241438".toColorInt(),
            popupText = "#F0E0FF".toColorInt(),
            funcText = "#D0B0FF".toColorInt(),
            suggestionText = "#C080FF".toColorInt(),
        ),
        "coral_pink" to ThemeColors(
            bg = "#2E0E1A".toColorInt(),
            keyBg = "#4A1A2E".toColorInt(),
            funcBg = "#3A1420".toColorInt(),
            keyBorder = "#3A1420".toColorInt(),
            text = "#FFF0F0".toColorInt(),
            accent = "#FF4070".toColorInt(),
            popupBg = "#552035".toColorInt(),
            suggestBg = "#3A1420".toColorInt(),
            popupText = "#FFF0F0".toColorInt(),
            funcText = "#FFD0D8".toColorInt(),
            suggestionText = "#FF80A0".toColorInt(),
        ),
        "slate_gray" to ThemeColors(
            bg = "#1E1E28".toColorInt(),
            keyBg = "#3A3A45".toColorInt(),
            funcBg = "#282838".toColorInt(),
            keyBorder = "#2E2E3A".toColorInt(),
            text = "#F0F0F5".toColorInt(),
            accent = "#6080C0".toColorInt(),
            popupBg = "#45455A".toColorInt(),
            suggestBg = "#282838".toColorInt(),
            popupText = "#F0F0F5".toColorInt(),
            funcText = "#C0C0D8".toColorInt(),
            suggestionText = "#A0A0D0".toColorInt(),
        ),
        "neon_cyber" to ThemeColors(
            bg = "#0E0520".toColorInt(),
            keyBg = "#1A0A2E".toColorInt(),
            funcBg = "#140830".toColorInt(),
            keyBorder = "#00FFE0".toColorInt(),
            text = "#E0FFE0".toColorInt(),
            accent = "#FF00AA".toColorInt(),
            popupBg = "#22103A".toColorInt(),
            suggestBg = "#140830".toColorInt(),
            popupText = "#E0FFE0".toColorInt(),
            funcText = "#00FFE0".toColorInt(),
            suggestionText = "#00FFE0".toColorInt(),
        ),
        "paper_white" to ThemeColors(
            bg = "#E0E0E0".toColorInt(),
            keyBg = "#FFFFFFFF".toColorInt(),
            funcBg = "#CCCCCC".toColorInt(),
            keyBorder = "#D0D0D0".toColorInt(),
            text = "#222222".toColorInt(),
            accent = "#3366CC".toColorInt(),
            popupBg = "#FFFFFFFF".toColorInt(),
            suggestBg = "#F0F0F0".toColorInt(),
            popupText = "#222222".toColorInt(),
            funcText = "#222222".toColorInt(),
            suggestionText = "#5555AA".toColorInt(),
        ),
    )

    private var activeTheme: ThemeColors? = null
    private val th get() = activeTheme ?: themes[themeId] ?: themes.getValue("dark_clean")

    private fun loadPrefs() {
        val prefs = getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
        fun string(key: String, fallback: String? = null): String? =
            runCatching { prefs.getString(key, fallback) }.getOrDefault(fallback)
        fun boolean(key: String, fallback: Boolean): Boolean =
            runCatching { prefs.getBoolean(key, fallback) }.getOrDefault(fallback)
        fun integer(key: String, fallback: Int): Int =
            runCatching { prefs.getInt(key, fallback) }.getOrDefault(fallback)
        themeId = string("theme_id", "dark_clean") ?: "dark_clean"
        val fallback = themes[themeId] ?: themes.getValue("dark_clean")
        fun color(key: String, fallbackColor: Int): Int {
            val raw = string("theme_$key")?.trim() ?: return fallbackColor
            val normalized = raw
                .removePrefix("#")
                .removePrefix("0x")
                .removePrefix("0X")
            if (normalized.length != 6 && normalized.length != 8) return fallbackColor
            return runCatching { "#$normalized".toColorInt() }.getOrDefault(fallbackColor)
        }
        val background = color("bg", fallback.bg)
        val keyBackground = color("keyBg", fallback.keyBg)
        val functionBackground = color("funcBg", fallback.funcBg)
        val popupBackground = color("popupBg", fallback.popupBg)
        val suggestionBackground = color("suggestBg", fallback.suggestBg)
        activeTheme = fallback.copy(
            bg = background,
            keyBg = keyBackground,
            funcBg = functionBackground,
            keyBorder = color("keyBorder", fallback.keyBorder),
            text = readableColor(color("text", fallback.text), keyBackground),
            accent = color("accent", fallback.accent),
            popupBg = popupBackground,
            suggestBg = suggestionBackground,
            popupText = readableColor(color("popupText", fallback.popupText), popupBackground),
            funcText = readableColor(color("funcText", fallback.funcText), functionBackground),
            suggestionText = readableColor(
                color("suggestionText", fallback.suggestionText),
                suggestionBackground,
            ),
            keyPressed = color("keyBgPressed", fallback.keyPressed),
            gradientStart = color(
                "gradientStart",
                ColorUtils.blendARGB(fallback.bg, fallback.keyBg, 0.22f),
            ),
            gradientEnd = color(
                "gradientEnd",
                ColorUtils.blendARGB(fallback.bg, fallback.accent, 0.42f),
            ),
            gradientHighlight = color(
                "gradientHighlight",
                fallback.accent,
            ),
            gradientHighlight2 = color(
                "gradientHighlight2",
                fallback.accent,
            ),
            gradientAngle = integer("gradient_angle", 135).coerceIn(0, 360).toFloat(),
            gradientEnabled = boolean("gradient_enabled", true),
        )
        vibrateOnPress = boolean("vibrate_on_press", true)
        soundOnPress = boolean("sound_on_press", false)
        popupOnKeyPress = boolean("popup_on_key_press", true)
        autoCapitalize = boolean("auto_capitalize", true)
        val savedOneHandedMode = string("one_handed_mode", "none")
        oneHandedMode = when (savedOneHandedMode) {
            "left" -> "left"
            "right" -> "right"
            else -> "none"
        }
        verticalOffsetDp = (integer("keyboard_vertical_offset", 0).coerceIn(0, 160) / 5) * 5
        showNumberRow = boolean("show_number_row", true)
        predictionEnabled = boolean("prediction_enabled", true) && suggestionsAllowed
        autocorrectMode = if (string("autocorrect_mode", "apply") == "suggestions") "suggestions" else "apply"
        clipboardHistoryEnabled = boolean("clipboard_enabled", false)
        clipboardExpiryMinutes = integer(
            "clipboard_expiry_minutes",
            CLIPBOARD_DEFAULT_EXPIRY_MINUTES,
        ).coerceIn(0, 10080)

    }
    override fun onCreate() {
        super.onCreate()
        clipboardManager =
            getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
        clipboardManager?.addPrimaryClipChangedListener(clipboardListener)
    }
    override fun onCreateInputView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            )
            isHapticFeedbackEnabled = true
        }
        // onStartInputView supplies the editor profile and builds the rows once.
        keyboardRoot = root
        return root
    }

    @Suppress("DEPRECATION")
    override fun onStartInput(info: EditorInfo?, restarting: Boolean) {
        super.onStartInput(info, restarting)
        ic = currentInputConnection
        cancelSuggestionUpdate()
        clearPress()
        updateInputProfile(info)
    }

    @Suppress("DEPRECATION")
    override fun onStartInputView(info: EditorInfo?, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        handler.removeCallbacksAndMessages(null)
        cancelPendingLearning()
        cancelSuggestionUpdate()
        destroyed = false
        inputSessionId++
        updateInputProfile(info)
        ic = currentInputConnection
        quickSettingsVisible = false
        lastAutoCorrection = null
        spellingWord = ""
        spellingSessionId = inputSessionId
        renderedSuggestionText = ""
        spellCheckRunnable?.let { handler.removeCallbacks(it) }
        spellCheckRunnable = null
        lastSpaceTime = 0
        lastSpaceContext = ""
        lastShiftTapTime = 0
        visibleCandidates = emptyList()
        emojiMode = false
        val options = info?.imeOptions ?: 0
        imeAction = if (options and EditorInfo.IME_FLAG_NO_ENTER_ACTION != 0) EditorInfo.IME_ACTION_NONE
            else options and EditorInfo.IME_MASK_ACTION
        loadPrefs()
        (getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager)
            ?.currentInputMethodSubtype?.let { languageTag = subtypeLanguage(it) }
        val capFlags = currentInputType and (InputType.TYPE_TEXT_FLAG_CAP_SENTENCES or
            InputType.TYPE_TEXT_FLAG_CAP_WORDS or InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS)
        shiftOn = autoCapitalize && inputClass == InputType.TYPE_CLASS_TEXT && !privateInput &&
            capFlags != 0 && ((info?.initialCapsMode ?: 0) and capFlags != 0 || info?.initialSelStart == 0)
        capsLock = shiftOn && capFlags and InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS != 0
        symbolsMode = false
        extendedSymbolsMode = false
        applyOneHandedLayout()
        resetSpellCheckerSession()

        if (info != null && info.inputType == 0) {
            handler.postDelayed({ requestHideSelf(0) }, 150)
            return
        }

        buildAll()
        scheduleSuggestionUpdate()

        window?.window?.let { w ->
            w.setSoftInputMode(android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
            w.navigationBarColor = th.bg
            w.decorView.setBackgroundColor(th.bg)
        }
    }

    @Suppress("DEPRECATION")
    private fun subtypeLanguage(subtype: InputMethodSubtype): String =
        (if (Build.VERSION.SDK_INT >= 24) subtype.languageTag else "")
            .ifBlank { subtype.locale.replace('_', '-') }.ifBlank { "en-US" }

    override fun onCurrentInputMethodSubtypeChanged(newSubtype: InputMethodSubtype) {
        if (destroyed) return
        super.onCurrentInputMethodSubtypeChanged(newSubtype)
        languageTag = subtypeLanguage(newSubtype)
        resetSpellCheckerSession()
        buildAll()
        updateSuggestionsNow()
    }
    override fun onFinishInput() {
        super.onFinishInput()
        clearPress()
        resetSpellCheckerSession()
        inputSessionId++
        ic = null
        quickSettingsVisible = false
        spellingWord = ""
        spellingSessionId = inputSessionId
        renderedSuggestionText = ""
        lastSpaceContext = ""
        lastAutoCorrection = null
        visibleCandidates = emptyList()
        cancelSuggestionUpdate()
        cancelPendingLearning()
        handler.removeCallbacksAndMessages(null)
    }

    override fun onFinishInputView(finishingInput: Boolean) {
        super.onFinishInputView(finishingInput)
        clearPress()
        cancelSuggestionUpdate()
    }

    override fun onUpdateSelection(
        oldSelStart: Int, oldSelEnd: Int, newSelStart: Int, newSelEnd: Int,
        candidatesStart: Int, candidatesEnd: Int,
    ) {
        super.onUpdateSelection(oldSelStart, oldSelEnd, newSelStart, newSelEnd, candidatesStart, candidatesEnd)
        if (!isInputViewShown || !predictionEnabled || !suggestionsAllowed ||
            (oldSelStart == newSelStart && oldSelEnd == newSelEnd)) return
        if (newSelStart != newSelEnd) {
            cancelSuggestionUpdate()
            lastSpaceTime = 0L
            lastAutoCorrection = null
            renderSuggestions(emptyList(), "")
        } else if (suggestionUpdateRunnable == null && !spaceMoved && !backspaceRepeating) {
            // External cursor moves do not go through the key click listener.
            scheduleSuggestionUpdate()
        }
    }

    override fun onWindowHidden() {
        clearPress()
        cancelSuggestionUpdate()
        super.onWindowHidden()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (destroyed || keyboardRoot == null) return
        // Rotation, split-screen resize or a density change invalidates the
        // measured rows; rebuild them instead of keeping stale dimensions.
        applyOneHandedLayout()
        buildAll()
    }

    override fun onDestroy() {
        destroyed = true
        inputSessionId++
        ic = null
        clearPress()
        keyboardRoot = null
        runCatching { keyPreviewWindow?.dismiss() }
        keyPreviewWindow = null
        keyPreviewText = null
        keyPreviewTheme = null
        spellCheckerSession?.close()
        spellCheckerSession = null
        languageServices?.close()
        languageServices = null
        clipboardManager?.removePrimaryClipChangedListener(clipboardListener)
        handler.removeCallbacks(clipboardCaptureRunnable)
        clipboardManager = null
        clipboardDatabaseExecutor.shutdownNow()
        predictionWorker.shutdownNow()
        cancelSuggestionUpdate()
        cancelPendingLearning()
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }
    override fun onComputeInsets(outInsets: Insets) {
        super.onComputeInsets(outInsets)
        outInsets.contentTopInsets = outInsets.visibleTopInsets
    }

    override fun onEvaluateFullscreenMode(): Boolean = false

    private fun buildAll() {
        if (destroyed) return
        val root = keyboardRoot ?: return
        // A rebuild can be triggered while a key, long press, or toolbar popup is
        // active. Clear those references before removing child views so no stale
        // anchor can receive a later callback.
        cancelSuggestionUpdate()
        clearPress()
        shiftKey = null
        glideKeyViews.clear()
        letterBounds.forEach { it.setEmpty() }
        boundsReady = false
        useGradients = gradientsAllowed()
        root.background = keyboardBackgroundDrawable()
        root.removeAllViews()
        suggestionBar = null
        suggestionViews.fill(null)
        if (emojiMode) {
            visibleCandidates = emptyList()
            root.addView(buildEmojiPanel())
            root.addView(buildEmojiModeBar())
        } else {
            val suggestions = buildSuggestions()
            suggestionBar = suggestions.takeIf { !symbolsMode }
            root.addView(suggestions)
            if (quickSettingsVisible) root.addView(buildQuickSettingsRow())
            if (showNumberRow && !symbolsMode && !numberPad) root.addView(buildRow(numberRow()))
            val rows = when {
                symbolsMode -> symbolRows()
                numberPad -> numericRows()
                else -> letterRows()
            }
            for ((index, row) in rows.withIndex()) {
                root.addView(buildRow(row, sideInset = !numberPad && index == 1))
            }
            refreshShiftIcon()
            if (!symbolsMode && predictionEnabled) {
                renderSuggestions(visibleCandidates)
            }
        }
    }

    private fun recentEmojiProvider(): RecentEmojiProvider {
        val prefs = getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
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

    private fun buildEmojiPanel(): EmojiPickerView {
        return EmojiPickerView(this).apply {
            layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(EMOJI_PANEL_HEIGHT_DP))
            emojiGridColumns = 8
            emojiGridRows = 4f
            setRecentEmojiProvider(recentEmojiProvider())
            setPadding(dp(4), 0, dp(4), 0)
            setBackgroundColor(th.bg)
            setOnEmojiPickedListener { item ->
                performToolbarFeedback()
                commitTextSafely(item.emoji)
                lastAutoCorrection = null
                updateSuggestionsNow()
            }
        }
    }

    private fun buildEmojiModeBar(): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(EMOJI_BAR_HEIGHT_DP))
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), 0, dp(4), 0)
            setBackgroundColor(th.bg)
            addView(makeEmojiLabel("ABC", "Return to letters") { setEmojiMode(false) })
            addView(View(this@ColibryKeyboardService).apply {
                layoutParams = lp(0, dp(48), 1f)
            })
            addView(makeBottomAction(R.drawable.ic_backspace, "Backspace") {
                handleBackspace()
                scheduleSuggestionUpdate()
            })
        }
    }

    private fun makeEmojiLabel(
        label: String,
        description: String,
        onClick: () -> Unit,
    ): TextView {
        return TextView(this).apply {
            text = label
            contentDescription = description
            gravity = Gravity.CENTER
            includeFontPadding = false
            textSize = if (label.length > 2) 14f else 22f
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(th.funcText)
            layoutParams = lp(dp(56), dp(44))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(14).toFloat()
                setColor(th.funcBg)
            }
            setOnClickListener {
                performToolbarFeedback()
                onClick()
            }
        }
    }

    private fun setEmojiMode(enabled: Boolean) {
        emojiMode = enabled
        if (enabled) {
            symbolsMode = false
            extendedSymbolsMode = false
        }
        shiftOn = false
        capsLock = false
        dismissPopup()
        buildAll()
        updateSuggestionsNow()
    }
    private fun toggleQuickSettings() {
        quickSettingsVisible = !quickSettingsVisible
        dismissPopup()
        buildAll()
    }

    private fun buildQuickSettingsRow(): LinearLayout = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(QUICK_SETTINGS_HEIGHT_DP)).apply {
            bottomMargin = dp(ROW_GAP_DP)
        }
        setPadding(dp(4), dp(2), dp(4), dp(2))
        setBackgroundColor(th.suggestBg)
        addView(makeQuickSettingAction("123", "Number row", showNumberRow) {
            showNumberRow = !showNumberRow
            getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
                .edit { putBoolean("show_number_row", showNumberRow) }
            buildAll()
        })
        addView(makeQuickSettingAction("Haptic", "Haptic feedback", vibrateOnPress) {
            vibrateOnPress = !vibrateOnPress
            getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
                .edit { putBoolean("vibrate_on_press", vibrateOnPress) }
            buildAll()
        })
        addView(makeQuickSettingAction("Sound", "Key sounds", soundOnPress) {
            soundOnPress = !soundOnPress
            getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
                .edit { putBoolean("sound_on_press", soundOnPress) }
            buildAll()
        })
        addView(makeQuickSettingAction("Lower", "Lower keyboard by 5dp", false) {
            adjustKeyboardPosition(-5)
        })
        addView(makeQuickSettingAction("Raise", "Raise keyboard by 5dp", false) {
            adjustKeyboardPosition(5)
        })
    }

    private fun makeQuickSettingAction(
        label: String,
        description: String,
        selected: Boolean,
        onClick: () -> Unit,
    ): TextView = TextView(this).apply {
        text = label
        contentDescription = description
        gravity = Gravity.CENTER
        includeFontPadding = false
        textSize = 11f
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(th.funcText)
        layoutParams = lp(0, dp(40), 1f).apply {
            leftMargin = dp(2)
            rightMargin = dp(2)
        }
        background = GradientDrawable().apply {
            cornerRadius = dp(12).toFloat()
            setColor(if (selected) th.funcBg else th.keyBg)
            setStroke(dp(1), if (selected) th.accent else th.keyBorder)
        }
        setOnClickListener {
            performToolbarFeedback()
            onClick()
        }
    }

    private fun adjustKeyboardPosition(deltaDp: Int) {
        val updated = ((verticalOffsetDp + deltaDp).coerceIn(0, 160) / 5) * 5
        if (updated == verticalOffsetDp) return
        verticalOffsetDp = updated
        getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
            .edit { putInt("keyboard_vertical_offset", verticalOffsetDp) }
        applyOneHandedLayout()
        buildAll()
    }

    private fun lp(w: Int, h: Int, weight: Float = 0f): LinearLayout.LayoutParams {
        return LinearLayout.LayoutParams(w, h).apply { this.weight = weight }
    }

    private fun activeInputConnection(): InputConnection? =
        if (destroyed) null else ic ?: currentInputConnection?.also { ic = it }

    private fun textBeforeCursor(maxChars: Int): String {
        val connection = activeInputConnection() ?: return ""
        return try {
            connection.getTextBeforeCursor(maxChars, 0)?.toString().orEmpty()
        } catch (_: RuntimeException) {
            if (ic === connection) ic = null
            ""
        }
    }

    // Null means the selection should be replaced normally. On Android 12+
    // fetch selection and context together, avoiding two synchronous IPCs.
    private fun unselectedContext(maxChars: Int): String? {
        val connection = activeInputConnection() ?: return null
        if (Build.VERSION.SDK_INT >= 31) {
            val around = runCatching { connection.getSurroundingText(maxChars, 0, 0) }.getOrNull()
            if (around != null) {
                if (around.selectionStart != around.selectionEnd) return null
                val end = around.selectionStart
                if (end in 0..around.text.length) return around.text.subSequence(0, end).toString().takeLast(maxChars)
            }
        }
        return if (hasSelection()) null else textBeforeCursor(maxChars)
    }

    private fun replaceSuffix(original: String, replacement: String): Boolean {
        if (original.isEmpty()) return commitTextSafely(replacement)
        val connection = activeInputConnection() ?: return false
        return try {
            connection.beginBatchEdit()
            try {
                if (!connection.deleteSurroundingText(original.length, 0)) return false
                if (connection.commitText(replacement, 1)) return true
                connection.commitText(original, 1)
                false
            } finally {
                connection.endBatchEdit()
            }
        } catch (_: RuntimeException) {
            if (ic === connection) ic = null
            false
        }
    }

    private fun commitTextSafely(value: String): Boolean {
        if (value.isEmpty()) return true
        val connection = activeInputConnection() ?: return false
        return try {
            connection.commitText(value, 1)
        } catch (_: RuntimeException) {
            if (ic === connection) ic = null
            false
        }
    }

    private fun deleteSurroundingTextSafely(beforeLength: Int, afterLength: Int = 0): Boolean {
        val connection = activeInputConnection() ?: return false
        return try {
            connection.deleteSurroundingText(beforeLength, afterLength)
        } catch (_: RuntimeException) {
            if (ic === connection) ic = null
            false
        }
    }

    private fun performKeyHaptic(view: View? = keyboardRoot, clockTick: Boolean = false) {
        if (!vibrateOnPress) return
        val target = view ?: return
        target.isHapticFeedbackEnabled = true
        val constant = if (clockTick) HapticFeedbackConstants.CLOCK_TICK else HapticFeedbackConstants.KEYBOARD_TAP
        if (!target.performHapticFeedback(constant)) {
            target.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
        }
    }

    private fun performToolbarFeedback() {
        if (vibrateOnPress) {
            performKeyHaptic()
        }
        if (soundOnPress) {
            audioManager.playSoundEffect(AudioManager.FX_KEY_CLICK)
        }
    }
    private fun buildSuggestions(): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(SUGGESTION_HEIGHT_DP)).apply {
                bottomMargin = dp(SUGGESTION_GAP_DP)
            }
            setPadding(dp(4), 0, dp(4), 0)
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(th.suggestBg)

            addView(makeIconAction(R.drawable.ic_apps, "Keyboard tools") {
                showToolsPopup(this)
            })
            if (symbolsMode || !predictionEnabled) {
                if (!isSensitiveField()) {
                    addView(makeIconAction(R.drawable.ic_content_paste, "Paste") { pasteFromClipboard() })
                }
                addView(View(this@ColibryKeyboardService).apply { layoutParams = lp(0, 1, 1f) })
            } else {
                val candidatesRow = LinearLayout(this@ColibryKeyboardService).apply {
                    orientation = LinearLayout.HORIZONTAL
                    layoutParams = lp(0, dp(SUGGESTION_HEIGHT_DP), 1f)
                    gravity = Gravity.CENTER_VERTICAL
                }
                repeat(3) { index ->
                    if (index > 0) {
                        candidatesRow.addView(View(this@ColibryKeyboardService).apply {
                            layoutParams = lp(dp(1), dp(24))
                            setBackgroundColor(th.keyBorder and 0x00FFFFFF or (0x70 shl 24))
                        })
                    }
                    val suggestion = TextView(this@ColibryKeyboardService).apply {
                        textSize = 16f
                        isSingleLine = true
                        ellipsize = android.text.TextUtils.TruncateAt.END
                        gravity = Gravity.CENTER
                        setIncludeFontPadding(false)
                        setPadding(dp(4), 0, dp(4), 0)
                        layoutParams = lp(0, dp(SUGGESTION_HEIGHT_DP), 1f)
                        setOnClickListener {
                            (tag as? SuggestionCandidate)?.let { candidate ->
                                replaceCurrentWord(candidate)
                                scheduleSuggestionUpdate()
                            }
                        }
                    }
                    suggestionViews[index] = suggestion
                    candidatesRow.addView(suggestion)
                }
                addView(candidatesRow)
            }
            addView(makeIconAction(R.drawable.ic_settings, "Quick settings", circular = true) { toggleQuickSettings() })
        }
    }

    private fun makeIconAction(
        iconRes: Int,
        description: String,
        circular: Boolean = false,
        onClick: () -> Unit,
    ): ImageView {
        return ImageView(this).apply {
            contentDescription = description
            setScaleType(ImageView.ScaleType.CENTER)
            layoutParams = lp(dp(48), dp(48))
            setImageResource(iconRes)
            setImageTintList(ColorStateList.valueOf(th.funcText))
            setPadding(dp(10), dp(10), dp(10), dp(10))
            background = GradientDrawable().apply {
                shape = if (circular) GradientDrawable.OVAL else GradientDrawable.RECTANGLE
                setColor(if (circular) th.funcBg else Color.TRANSPARENT)
            }
            setOnClickListener {
                performToolbarFeedback()
                onClick()
            }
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
        val tools = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(dp(6), dp(4), dp(6), dp(4))
            background = GradientDrawable().apply {
                cornerRadii = FloatArray(8) { dp(16).toFloat() }
                setColor(th.popupBg)
                setStroke(dp(1), th.keyBorder)
            }
        }
        fun addTool(iconRes: Int, description: String, action: () -> Unit) {
            tools.addView(makeToolAction(iconRes, description, action))
        }
        if (!isSensitiveField()) {
            addTool(R.drawable.ic_content_paste, "Paste") { pasteFromClipboard() }
            addTool(R.drawable.ic_translate, "Translate current sentence") { translateCurrentSentence() }
        }
        addTool(R.drawable.ic_settings, "Keyboard settings") { openSettings() }
        val window = PopupWindow(tools, dp(12 + tools.childCount * 50), dp(56), true).apply {
            elevation = 16f
            isOutsideTouchable = true
        }
        if (showPopupWindowSafely(window, anchor, 0, dp(4))) popup = window
    }

    private fun makeToolAction(
        iconRes: Int,
        description: String,
        action: () -> Unit,
    ): ImageView = ImageView(this).apply {
        contentDescription = description
        setScaleType(ImageView.ScaleType.CENTER)
        layoutParams = lp(dp(50), dp(48))
        setImageResource(iconRes)
        setImageTintList(ColorStateList.valueOf(th.popupText))
        setPadding(dp(12), dp(12), dp(12), dp(12))
        setOnClickListener {
            performToolbarFeedback()
            dismissPopup()
            action()
        }
    }

    private fun cancelSuggestionUpdate() {
        suggestionUpdateRunnable?.let(handler::removeCallbacks)
        suggestionUpdateRunnable = null
        spellCheckRunnable?.let(handler::removeCallbacks)
        spellCheckRunnable = null
        suggestionRequestId++
    }

    /**
     * Defers language-model work until after the input event has returned.
     * Repeated key events replace the pending request, so a fast typing burst
     * produces one fresh result instead of one expensive pass per key.
     */
    private fun scheduleSuggestionUpdate(delayMs: Long = 16L) {
        if (destroyed || !predictionEnabled || !suggestionsAllowed || emojiMode || symbolsMode) return
        suggestionUpdateRunnable?.let(handler::removeCallbacks)
        spellCheckRunnable?.let(handler::removeCallbacks)
        spellCheckRunnable = null
        val requestId = ++suggestionRequestId
        val sessionId = inputSessionId
        val runnable = Runnable {
            if (requestId != suggestionRequestId) return@Runnable
            suggestionUpdateRunnable = null
            if (!destroyed && sessionId == inputSessionId) {
                val debugTrace = applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
                val startedAt = if (debugTrace) {
                    SystemClock.elapsedRealtimeNanos()
                } else {
                    0L
                }
                if (debugTrace) Trace.beginSection("ColibryKeyboard.suggestions")
                try {
                    updateSuggestions()
                } finally {
                    if (debugTrace) {
                        Trace.endSection()
                        val elapsedMicros =
                            (SystemClock.elapsedRealtimeNanos() - startedAt) / 1_000L
                        Log.d("ColibryKeyboardLatency", "suggestions=${elapsedMicros}us")
                    }
                }
            }
        }
        suggestionUpdateRunnable = runnable
        handler.postDelayed(runnable, delayMs.coerceIn(0L, 32L))
    }

    private fun observeWordAsync(
        word: String,
        previousWord: String?,
        previousPreviousWord: String?,
    ) {
        if (destroyed || word.isBlank() || !suggestionsAllowed) return
        val sessionId = inputSessionId
        handler.post {
            if (!destroyed && sessionId == inputSessionId) {
                queueLearning(word, previousWord, previousPreviousWord, sessionId)
            }
        }
    }

    private fun queueLearning(
        word: String,
        previousWord: String?,
        previousPreviousWord: String?,
        sessionId: Int,
    ) {
        if (destroyed || !suggestionsAllowed || sessionId != inputSessionId || word.isBlank()) return
        pendingLearning.addLast(
            PendingLearning(word, previousWord, previousPreviousWord, sessionId),
        )
        if (!learningFlushScheduled) {
            learningFlushScheduled = true
            handler.post(learningFlushRunnable)
        }
    }

    private fun cancelPendingLearning() {
        handler.removeCallbacks(learningFlushRunnable)
        learningFlushScheduled = false
        pendingLearning.clear()
    }

    private fun updateSuggestionsNow() {
        cancelSuggestionUpdate()
        updateSuggestions()
    }
    private fun updateSuggestions() {
        if (destroyed) return
        if (emojiMode || symbolsMode || !predictionEnabled || !suggestionsAllowed) {
            spellCheckRunnable?.let { handler.removeCallbacks(it) }
            spellCheckRunnable = null
            spellingWord = ""
            visibleCandidates = emptyList()
            renderSuggestions(emptyList())
            return
        }
        val text = textBeforeCursor(120)
        if (isSensitiveField()) {
            spellCheckRunnable?.let { handler.removeCallbacks(it) }
            spellCheckRunnable = null
            spellingWord = ""
            renderSuggestions(emptyList())
            return
        }

        rankSuggestions(text, emptyList())
    }

    private fun rankSuggestions(text: String, corrections: List<String>) {
        val request = suggestionRequestId
        val session = inputSessionId
        val locale = languageTag
        predictionWorker.execute {
            if (destroyed || request != suggestionRequestId || session != inputSessionId) return@execute
            predictor.setLocale(locale)
            val candidates = candidateWords(text, corrections)
            val word = CURRENT_WORD_PATTERN.find(text)?.value.orEmpty()
            val needsSpellcheck = corrections.isEmpty() && word.length in 2..32 && !predictor.isAcceptedWord(word)
            handler.post {
                if (destroyed || session != inputSessionId || request != suggestionRequestId ||
                    !suggestionsAllowed || !predictionEnabled || emojiMode || symbolsMode) return@post
                renderSuggestions(candidates, text)
                if (needsSpellcheck) requestSpellingSuggestions(text)
            }
        }
    }

    private fun makeBottomAction(
        iconRes: Int,
        description: String,
        onClick: () -> Unit,
    ): ImageView = ImageView(this).apply {
        contentDescription = description
        setScaleType(ImageView.ScaleType.CENTER)
        layoutParams = lp(dp(48), dp(48))
        setImageResource(iconRes)
        setImageTintList(ColorStateList.valueOf(th.funcText))
        setPadding(dp(10), dp(10), dp(10), dp(10))
        background = GradientDrawable().apply {
            setColor(Color.TRANSPARENT)
        }
        setOnClickListener {
            performToolbarFeedback()
            onClick()
        }
    }

    private fun candidateWords(text: String, corrections: List<String>): List<SuggestionCandidate> {
        val current = CURRENT_WORD_PATTERN.find(text)?.value.orEmpty()
        val predicted = predictor.predict(text, 3)
        val accepted = predictor.isAcceptedWord(current)
        val needsCorrection = !accepted && current.length >= 3
        val context = if (needsCorrection) precedingWords(text, current) else emptyList()
        val correction = if (!needsCorrection) {
            null
        } else {
            corrections.firstOrNull()
                ?: predictor.correctionFor(
                    current,
                    context.getOrNull(0),
                    context.getOrNull(1),
                )
        }
        if (current.isNotEmpty() && correction != null) {
            val contextPredictions = predictor.predict(
                text.dropLast(current.length),
                3,
            )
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
            return listOf(
                SuggestionCandidate(current, isTypedWord = true),
                SuggestionCandidate(
                    correction,
                    isCorrection = true,
                    isAutoCorrection = autoCorrection,
                ),
                SuggestionCandidate(alternative),
            )
        }


        if (current.isNotEmpty()) {
            val alternatives = predicted.distinct().filterNot {
                it.equals(current, ignoreCase = true)
            }.take(2)
            return listOf(
                SuggestionCandidate(current, isTypedWord = true),
                SuggestionCandidate(alternatives.getOrNull(0).orEmpty()),
                SuggestionCandidate(alternatives.getOrNull(1).orEmpty()),
            )
        }
        val padded = predicted.distinct().take(3).toMutableList()
        while (padded.size < 3) padded += ""
        return listOf(
            SuggestionCandidate(padded[1]),
            SuggestionCandidate(padded[0]),
            SuggestionCandidate(padded[2]),
        )
    }

    private fun renderSuggestions(
        candidates: List<SuggestionCandidate>,
        sourceText: String? = null,
    ) {
        if (suggestionBar == null) return
        sourceText?.let { renderedSuggestionText = it }
        visibleCandidates = candidates.take(3)
        for (index in 0 until 3) {
            val view = suggestionViews[index] ?: continue
            val candidate = visibleCandidates.getOrNull(index) ?: SuggestionCandidate("")
            view.tag = candidate.takeIf { it.word.isNotEmpty() }
            view.text = candidate.word
            view.isEnabled = candidate.word.isNotEmpty()
            view.typeface = if (candidate.isCorrection) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            view.setTextColor(th.suggestionText)
        }
    }
    private fun requestSpellingSuggestions(text: String) {
        val word = CURRENT_WORD_PATTERN.find(text)?.value.orEmpty()
        spellCheckRunnable?.let { handler.removeCallbacks(it) }
        spellCheckRunnable = null
        spellingWord = word
        spellingSessionId = inputSessionId
        val request = suggestionRequestId

        spellCheckRunnable = Runnable {
            if (request == suggestionRequestId && spellingWord == word && spellingSessionId == inputSessionId) {
                prepareSpellChecker()
                runCatching {
                    spellCheckerSession?.getSentenceSuggestions(arrayOf(TextInfo(word, inputSessionId, request.toInt())), 3)
                }
            }
        }
        spellCheckRunnable?.let { handler.postDelayed(it, 90L) }
    }

    private fun prepareSpellChecker() {
        if (spellCheckerSession != null) return
        val manager = getSystemService(Context.TEXT_SERVICES_MANAGER_SERVICE) as? TextServicesManager ?: return
        spellCheckerSession = try {
            manager.newSpellCheckerSession(null, currentLocale(), spellCheckerListener, true)
        } catch (_: Exception) {
            null
        }
    }

    private fun resetSpellCheckerSession() {
        spellCheckerSession?.close()
        spellCheckerSession = null
        spellingWord = ""
    }

    private fun currentLocale(): Locale =
        Locale.forLanguageTag(languageTag.replace('_', '-'))

    private fun extractSuggestions(info: SuggestionsInfo): List<String> {
        if (info.cookie != inputSessionId || info.sequence != suggestionRequestId.toInt()) return emptyList()
        val attributes = info.suggestionsAttributes
        if (attributes and SuggestionsInfo.RESULT_ATTR_IN_THE_DICTIONARY != 0) return emptyList()
        return (0 until info.suggestionsCount)
            .map { info.getSuggestionAt(it) }
            .filter { it.isNotBlank() && !it.equals(spellingWord, ignoreCase = true) }
    }

    private fun applySpellingSuggestions(suggestions: List<String>) {
        if (destroyed || spellingWord.isEmpty() || spellingSessionId != inputSessionId) return
        if (!suggestionsAllowed || suggestions.isEmpty()) return
        val liveText = textBeforeCursor(120)
        if (liveText == renderedSuggestionText && CURRENT_WORD_PATTERN.find(liveText)?.value == spellingWord) {
            rankSuggestions(liveText, suggestions.distinct().take(3))
        }
    }

    private fun isSensitiveField(): Boolean {
        if (privateInput) return true
        val info = currentInputEditorInfo ?: return false
        val inputType = info.inputType
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        val typeClass = inputType and InputType.TYPE_MASK_CLASS
        if (typeClass != InputType.TYPE_CLASS_TEXT) return true
        return (info.imeOptions and EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING) != 0 ||
            (inputType and InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS) != 0 ||
            variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
            (typeClass == InputType.TYPE_CLASS_NUMBER &&
                variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD)
    }

    private fun updateInputProfile(info: EditorInfo?) {
        currentInputType = info?.inputType ?: 0
        val variation = currentInputType and InputType.TYPE_MASK_VARIATION
        val typeClass = currentInputType and InputType.TYPE_MASK_CLASS
        privateInput = info != null && (
            (info.imeOptions and EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING) != 0 ||
                (currentInputType and InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS) != 0 ||
                variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
                (typeClass == InputType.TYPE_CLASS_NUMBER &&
                    variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD)
        )
        val noSuggestions = (currentInputType and InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS) != 0
        val nonWordVariation = variation == InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS ||
            variation == InputType.TYPE_TEXT_VARIATION_URI ||
            variation == InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS ||
            variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD
        suggestionsAllowed = !privateInput &&
            typeClass == InputType.TYPE_CLASS_TEXT &&
            !noSuggestions &&
            !nonWordVariation
    }

    private fun replaceCurrentWord(candidate: SuggestionCandidate) {
        if (!suggestionsAllowed || candidate !in visibleCandidates) return
        val before = unselectedContext(120)
        if (before == null || before != renderedSuggestionText) {
            scheduleSuggestionUpdate()
            return
        }
        lastSpaceTime = 0L
        val current = CURRENT_WORD_PATTERN.find(before)?.value.orEmpty()
        val context = precedingWords(before, current)
        if (!replaceSuffix(current, "${candidate.word} ")) return
        observeWordAsync(
            if (candidate.isTypedWord) current.ifEmpty { candidate.word } else candidate.word,
            context.getOrNull(0),
            context.getOrNull(1),
        )
        lastAutoCorrection = null
        consumeShift()
    }

    private fun hasSelection() = runCatching {
        activeInputConnection()?.getSelectedText(0)?.isNotEmpty() == true
    }.getOrDefault(true)

    private fun commitSpace() {
        val now = SystemClock.uptimeMillis()
        val doubleTap = lastSpaceTime != 0L && now - lastSpaceTime in 1..400
        lastSpaceTime = 0
        lastAutoCorrection = null
        val before = if (suggestionsAllowed) unselectedContext(120) else null
        if (before == null) {
            commitTextSafely(" ")
            return
        }
        if (doubleTap && before == lastSpaceContext && before.endsWith(" ") &&
            before.getOrNull(before.lastIndex - 1)?.isLetterOrDigit() == true) {
            if (replaceSuffix(" ", ". ")) capitalizeAfterBoundary()
            return
        }
        val current = CURRENT_WORD_PATTERN.find(before)?.value.orEmpty()
        val context = if (current.isEmpty()) emptyList() else precedingWords(before, current)
        val best = if (renderedSuggestionText == before) {
            visibleCandidates.getOrNull(1)
        } else {
            null
        }
        if (predictionEnabled && autocorrectMode == "apply" && current.isNotEmpty() && best?.isCorrection == true && best?.isAutoCorrection == true) {
            if (!replaceSuffix(current, "${best.word} ")) return
            observeWordAsync(
                best.word,
                context.getOrNull(0),
                context.getOrNull(1),
            )
            lastAutoCorrection = AutoCorrection(current, best.word)
        } else {
            if (!commitTextSafely(" ")) return
            if (predictionEnabled && current.isNotEmpty()) {
                observeWordAsync(
                    current,
                    context.getOrNull(0),
                    context.getOrNull(1),
                )
            }
            if (currentInputType and InputType.TYPE_TEXT_FLAG_CAP_WORDS != 0 ||
                before.lastOrNull() in listOf('.', '!', '?', '\n')) capitalizeAfterBoundary()
        }
        lastSpaceTime = now
        lastSpaceContext = (before.dropLast(if (lastAutoCorrection != null) current.length else 0) +
            lastAutoCorrection?.replacement.orEmpty() + " ").takeLast(120)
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

    /**
     * Deletes the word (and trailing whitespace) before the cursor for the
     * Backspace swipe gesture, falling back to one character at a boundary.
     */
    private fun deleteWordBeforeCursor() {
        val before = unselectedContext(96)
        if (before == null) {
            runCatching { activeInputConnection()?.commitText("", 1) }
            backspaceWordDeleted = true
            return
        }
        if (before.isEmpty()) return
        val match = Regex("\\S+\\s*$").find(before)
        val count = (match?.value?.length ?: 1).coerceAtLeast(1)
        lastAutoCorrection = null
        if (deleteSurroundingTextSafely(count)) {
            backspaceWordDeleted = true
        }
    }

    private fun handleBackspace() {
        lastSpaceTime = 0
        val correction = lastAutoCorrection
        if (correction == null) {
            deletePreviousCharacter()
            return
        }
        val before = unselectedContext(120)
        if (before != null && before == lastSpaceContext && before.endsWith("${correction.replacement} ")) {
            val context = precedingWords(before, correction.replacement)
            if (!replaceSuffix("${correction.replacement} ", correction.original)) return
            observeWordAsync(
                correction.original,
                context.getOrNull(0),
                context.getOrNull(1),
            )
            lastAutoCorrection = null
            scheduleSuggestionUpdate()
            return
        }
        lastAutoCorrection = null
        deletePreviousCharacter()
    }
    private val deletionBoundary by lazy { android.icu.text.BreakIterator.getCharacterInstance(Locale.ROOT) }
    private fun deletePreviousCharacter() {
        val connection = activeInputConnection() ?: return
        try {
            val before = unselectedContext(128)
            if (before == null) { connection.commitText("", 1); return }
            if (before.isEmpty()) { connection.deleteSurroundingText(1, 0); return }
            if (Build.VERSION.SDK_INT < 24) {
                deleteSurroundingTextSafely(Character.charCount(before.codePointBefore(before.length)))
                return
            }
            if (before.last().code < 128) { deleteSurroundingTextSafely(1); return }
            deletionBoundary.setText(before)
            val boundary = deletionBoundary.preceding(before.length)
            val length = if (boundary >= 0) before.length - boundary else Character.charCount(before.codePointBefore(before.length))
            deleteSurroundingTextSafely(length)
        } catch (_: RuntimeException) { if (ic === connection) ic = null }
    }
    private fun pasteFromClipboard() {
        if (isSensitiveField()) return
        val cm = clipboardManager ?: return
        val clip = cm.primaryClip ?: return
        if (clip.itemCount == 0) return
        val text = clip.getItemAt(0).text?.toString() ?: return
        if (text.isNotEmpty() && commitTextSafely(text)) {
            scheduleSuggestionUpdate()
        }
    }

    private fun captureClipboardHistory() {
        val prefs = getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
        clipboardHistoryEnabled = prefs.getBoolean("clipboard_enabled", false)
        clipboardExpiryMinutes = prefs.getInt(
            "clipboard_expiry_minutes",
            CLIPBOARD_DEFAULT_EXPIRY_MINUTES,
        ).coerceIn(0, 10080)
        if (destroyed || !clipboardHistoryEnabled || isSensitiveField()) return
        val manager = clipboardManager ?: return
        val clip = manager.primaryClip ?: return
        if (clip.itemCount == 0) return
        val text = clip.getItemAt(0).coerceToText(this).toString()
        if (text.isBlank() || text.length > 65536) return

        val expiryMinutes = clipboardExpiryMinutes
        try {
            clipboardDatabaseExecutor.execute {
                if (!destroyed) persistClipboardHistory(text, expiryMinutes)
            }
        } catch (_: RuntimeException) {
            // The executor is shut down with the input method service.
        }
    }

    private fun persistClipboardHistory(text: String, expiryMinutes: Int) {
        if (destroyed) return
        val database = try {
            openOrCreateDatabase(CLIPBOARD_DATABASE_NAME, Context.MODE_PRIVATE, null)
        } catch (_: Exception) {
            return
        }

        try {
            database.execSQL(
                """
                CREATE TABLE IF NOT EXISTS $CLIPBOARD_TABLE (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    text TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    is_pinned INTEGER NOT NULL DEFAULT 0,
                    source_app TEXT,
                    is_favorite INTEGER NOT NULL DEFAULT 0
                )
                """.trimIndent(),
            )

            if (expiryMinutes > 0) {
                val cutoff = clipboardTimestamp(
                    System.currentTimeMillis() - expiryMinutes * 60_000L,
                )
                database.delete(
                    CLIPBOARD_TABLE,
                    "is_pinned = 0 AND created_at < ?",
                    arrayOf(cutoff),
                )
            }

            database.query(
                CLIPBOARD_TABLE,
                arrayOf("id"),
                "text = ?",
                arrayOf(text),
                null,
                null,
                null,
                "1",
            ).use { cursor ->
                if (cursor.moveToFirst()) return
            }

            var itemCount = 0
            database.rawQuery("SELECT COUNT(*) FROM $CLIPBOARD_TABLE", null).use { cursor ->
                if (cursor.moveToFirst()) itemCount = cursor.getInt(0)
            }
            if (itemCount >= CLIPBOARD_MAX_ITEMS) {
                database.query(
                    CLIPBOARD_TABLE,
                    arrayOf("id"),
                    "is_pinned = 0",
                    null,
                    null,
                    null,
                    "created_at ASC",
                    "1",
                ).use { cursor ->
                    if (!cursor.moveToFirst()) return
                    database.delete(
                        CLIPBOARD_TABLE,
                        "id = ?",
                        arrayOf(cursor.getLong(0).toString()),
                    )
                }
            }

            database.insert(
                CLIPBOARD_TABLE,
                null,
                ContentValues().apply {
                    put("text", text)
                    put("created_at", clipboardTimestamp(System.currentTimeMillis()))
                    put("is_pinned", 0)
                    put("is_favorite", 0)
                },
            )
        } catch (_: Exception) {
            // Clipboard capture is optional and must never affect typing.
        } finally {
            database.close()
        }
    }

    private fun clipboardTimestamp(timeMillis: Long): String {
        return SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }.format(Date(timeMillis))
    }

    private fun detectCurrentLanguage() {
        if (isSensitiveField()) return
        val text = textBeforeCursor(240).trim()
        if (text.length < 6) {
            Toast.makeText(this, "Type a little more text first", Toast.LENGTH_SHORT).show()
            return
        }

        val sessionId = inputSessionId
        languageTooling().identify(text) { detected ->
            if (destroyed || sessionId != inputSessionId) return@identify
            if (detected == null) {
                Toast.makeText(this, "Language not identified", Toast.LENGTH_SHORT).show()
                return@identify
            }
            languageTag = detected
            resetSpellCheckerSession()
            buildAll()
            updateSuggestionsNow()
            Toast.makeText(this, "Language: $detected", Toast.LENGTH_SHORT).show()
        }
    }

    private fun translateCurrentSentence() {
        if (isSensitiveField()) return
        val connection = activeInputConnection() ?: return
        val before = try {
            connection.getTextBeforeCursor(400, 0)?.toString().orEmpty()
        } catch (_: RuntimeException) {
            if (ic === connection) ic = null
            return
        }
        val boundary = maxOf(
            before.lastIndexOf('.'),
            before.lastIndexOf('!'),
            before.lastIndexOf('?'),
            before.lastIndexOf('\n'),
        )
        val segmentStart = boundary + 1
        val segment = before.substring(segmentStart)
        val leading = segment.takeWhile { it.isWhitespace() }
        val trailing = segment.takeLastWhile { it.isWhitespace() }
        val content = segment.trim()
        if (content.isBlank()) return

        val source = languageTag
        val target = if (source.startsWith("ro")) "en-US" else "ro-RO"
        val sessionId = inputSessionId
        languageTooling().translate(
            content,
            source,
            target,
            onResult = { translated ->
                if (!destroyed && sessionId == inputSessionId && connection === activeInputConnection() &&
                    !isSensitiveField() && !hasSelection() && textBeforeCursor(400) == before) {
                    try {
                        if (!connection.deleteSurroundingText(segment.length, 0)) return@translate
                        connection.commitText(leading + translated + trailing, 1)
                        updateSuggestionsNow()
                    } catch (_: RuntimeException) {
                        if (ic === connection) ic = null
                    }
                }
            },
            onFailure = {
                if (!destroyed && sessionId == inputSessionId) {
                    Toast.makeText(
                        this,
                        "Translation model needs Wi-Fi or is unavailable",
                        Toast.LENGTH_SHORT,
                    ).show()
                }
            },
        )
    }

    private fun languageTooling(): LanguageServices {
        return languageServices ?: LanguageServices().also { languageServices = it }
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
    private fun setOneHanded(mode: String) {
        val prefs = getSharedPreferences("zenith_prefs", Context.MODE_PRIVATE)
        val normalized = when (mode) {
            "left", "right" -> mode
            else -> "none"
        }
        prefs.edit { putString("one_handed_mode", normalized) }
        oneHandedMode = normalized
        applyOneHandedLayout()
        buildAll()
    }

    private fun applyOneHandedLayout() {
        val root = keyboardRoot ?: return
        val bottomInset = dp(KEYBOARD_BASELINE_INSET_DP + verticalOffsetDp)
        when (oneHandedMode) {
            "left" -> root.setPadding(0, 0, dp(52), bottomInset)
            "right" -> root.setPadding(dp(52), 0, 0, bottomInset)
            else -> root.setPadding(0, 0, 0, bottomInset)
        }
    }

    private fun gradientsAllowed(): Boolean {
        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
        return th.gradientEnabled && powerManager?.isPowerSaveMode != true
    }

    private fun keyboardBackgroundDrawable(): KeyboardGradientBackgroundDrawable =
        KeyboardGradientBackgroundDrawable(
            startColor = th.gradientStart,
            endColor = th.gradientEnd,
            highlightOne = th.gradientHighlight,
            highlightTwo = th.gradientHighlight2,
            angleDegrees = th.gradientAngle,
            enabled = useGradients,
        )
    private fun buildRow(keys: List<KeyDef>, sideInset: Boolean = false): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = lp(ViewGroup.LayoutParams.MATCH_PARENT, dp(ROW_HEIGHT_DP + ROW_GAP_DP))
            isMotionEventSplittingEnabled = true
            gravity = Gravity.CENTER
            if (sideInset) addView(makeRowSpacer(start = true))
            for (k in keys) addView(makeKey(k))
            if (sideInset) addView(makeRowSpacer(start = false))
        }
    }

    private fun makeRowSpacer(start: Boolean): View = View(this).apply {
        layoutParams = lp(0, dp(KEY_HEIGHT_DP), 0.5f).apply {
            if (start) leftMargin = dp(2) else rightMargin = dp(2)
        }
    }

    private fun numberRow(): List<KeyDef> = listOf(
        KeyDef(49, "1", 1f), KeyDef(50, "2", 1f), KeyDef(51, "3", 1f),
        KeyDef(52, "4", 1f), KeyDef(53, "5", 1f), KeyDef(54, "6", 1f),
        KeyDef(55, "7", 1f), KeyDef(56, "8", 1f), KeyDef(57, "9", 1f),
        KeyDef(48, "0", 1f),
    )

    private fun makeKey(k: KeyDef): View {
        val isFunc = k.code < 0
        val isSpace = k.code == -3
        val isShiftLocked = k.code == -1 && capsLock
        val iconRes = keyIconRes(k)
        val view = if (iconRes != 0) ImageView(this) else KeyboardKeyView(this)
        if (k.code in 97..122) {
            glideKeyViews[k.code] = view
            view.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> boundsReady = false }
        }
        if (k.code == -1) shiftKey = view as ImageView

        return view.apply {
            isHapticFeedbackEnabled = true
            contentDescription = keyDescription(k)
            if (this is TextView) {
                gravity = Gravity.CENTER
                text = displayLabel(k)
                setTextColor(if (isFunc) th.funcText else th.text)
                textSize = when {
                    isSpace -> 13f
                    k.code == -4 -> 13f
                    k.code == -8 -> 11f
                    k.code == -2 || k.code == -7 -> 15f
                    isFunc -> 19f
                    else -> 23f
                }
                setIncludeFontPadding(false)
                isSingleLine = true
                isAllCaps = false
                if (Build.VERSION.SDK_INT >= 26 && isFunc) {
                    setAutoSizeTextTypeUniformWithConfiguration(9, textSize.toInt().coerceAtLeast(10), 1, android.util.TypedValue.COMPLEX_UNIT_PX)
                }
            } else if (this is ImageView) {
                setScaleType(ImageView.ScaleType.CENTER)
                setImageResource(iconRes)
                setImageTintList(ColorStateList.valueOf(th.funcText))
                setPadding(dp(12), dp(12), dp(12), dp(12))
            }
            layoutParams = lp(0, ViewGroup.LayoutParams.MATCH_PARENT, k.weight)
            isSoundEffectsEnabled = false
            tag = k
            val baseColor = when {
                k.code == -4 -> ColorUtils.blendARGB(th.funcBg, th.accent, 0.26f)
                isFunc -> th.funcBg
                else -> th.keyBg
            }
            val cornerRadius = when {
                isSpace -> dp(18)
                k.code == -2 || k.code == -4 -> dp(27)
                else -> dp(13)
            }
            background = KeyboardKeyBackgroundDrawable(
                normalStart = ColorUtils.blendARGB(baseColor, th.gradientStart, 0.16f),
                normalEnd = ColorUtils.blendARGB(baseColor, th.gradientEnd, 0.16f),
                pressedColor = if (isFunc) ColorUtils.blendARGB(baseColor, th.accent, .45f) else th.keyPressed,
                borderColor = th.keyBorder,
                accentColor = th.accent,
                radius = cornerRadius.toFloat(),
                gradientEnabled = useGradients,
                active = isShiftLocked,
                inset = dp(2).toFloat(),
            )

            // Accessibility clicks and normal taps share one commit path.
            if (isSpace) setOnLongClickListener { showKeyboardPicker(); true }
            setOnClickListener {
                handleKey(k)
                if (k.code in 97..122) consumeShift()
                if (k.code != -1) scheduleSuggestionUpdate()
            }
            setOnTouchListener { v, event ->
                try {
                    handleTouch(v, k, event)
                } catch (error: RuntimeException) {
                    clearPress()
                    Log.w("Keyboard", "Key touch handling failed", error)
                }
                true
            }
        }
    }

    private var tapEligible = false
    private var highlightedKey: View? = null

    private fun highlightKey(view: View?) {
        if (highlightedKey === view) return
        (highlightedKey?.background as? KeyboardKeyBackgroundDrawable)?.setPressedState(false)
        highlightedKey = view
        (view?.background as? KeyboardKeyBackgroundDrawable)?.setPressedState(true)
    }

    // Keep the original key through small thumb movements. A deliberate slide
    // into the next letter previews exactly what a release will type.
    private fun tapTarget(view: View, key: KeyDef, x: Float, y: Float): View? {
        if (glideInProgress || isLongPressActive) return null
        if (tapEligible) return view
        if (key.code !in 97..122 || kotlin.math.abs(x - keyDownRawX) > view.width * 1.45f ||
            kotlin.math.abs(y - keyDownRawY) > view.height * 1.3f) return null
        return glideKeyAt(x, y)?.let(glideKeyViews::get)
    }

    private fun clearPress() {
        highlightKey(null)
        activeKey = null
        tapEligible = false
        backspaceRepeatStarted = false
        spaceActive = false
        spaceMoved = false
        isLongPressActive = false
        cancelLongPress()
        stopBackspaceRepeat()
        cancelGlide()
        dismissPopup()
        dismissAccentPopup()
    }

    private fun handleTouch(v: View, key: KeyDef, event: MotionEvent) {
        val x = event.rawX
        val y = event.rawY
        if (event.actionMasked == MotionEvent.ACTION_DOWN) {
            // Two thumbs often overlap. Finish an ordinary tap in press order;
            // its later UP must not dismiss the new finger's popup or repeat.
            val previous = highlightedKey
            val previousCode = (previous?.tag as? KeyDef)?.code
            val rollover = !isLongPressActive && !glideInProgress &&
                !spaceMoved && !backspaceRepeatStarted && !backspaceWordDeleted &&
                previousCode != null && (previousCode >= 0 || previousCode == -1 || previousCode == -3 || previousCode == -5)
            clearPress()
            if (rollover) previous?.performClick()
            activeKey = v
            tapEligible = true
            keyDownRawX = x
            keyDownRawY = y
            spaceActive = key.code == -3
            spaceMoved = false
            spaceLastX = x
            backspaceWordDeleted = false
            highlightKey(v)
            performToolbarFeedback()
            if (spaceActive) {
                longPressRunnable = Runnable {
                    if (destroyed || activeKey !== v || spaceMoved || !tapEligible || !v.isShown) return@Runnable
                    clearPress()
                    lastSpaceTime = 0L
                    v.performLongClick()
                }.also { handler.postDelayed(it, accentLongPressMs) }
            }
            if (key.code == -5) {
                backspaceRepeating = true
                backspaceRepeatStarted = false
                backspaceSwipeX = x
                handler.postDelayed(backspaceRepeatAction, 370L)
            }
            if (key.code in 97..122 && suggestionsAllowed) glideSequence.append(key.code.toChar())
            if (key.code >= 0 && !numberPad && !privateInput) {
                val options = alternateOptions(key)
                if (options.size > 1) {
                    longPressAccents = options
                    longPressRunnable = Runnable {
                        if (destroyed || v !== activeKey || !v.isShown || v.windowToken == null) return@Runnable
                        dismissPopup()
                        showAccentPopup(v, options)
                        isLongPressActive = accentPopup?.isShowing == true
                        if (isLongPressActive) performKeyHaptic(v, clockTick = true)
                    }.also { handler.postDelayed(it, accentLongPressMs) }
                }
                if (popupOnKeyPress) {
                    pendingKeyPopupAnchor = v
                    pendingKeyPopupLabel = displayLabel(key)
                    handler.post(keyPopupTask)
                }
            }
            return
        }
        if (v !== activeKey) return
        if (event.actionMasked == MotionEvent.ACTION_CANCEL) {
            clearPress()
            return
        }
        val slop = touchSlop.toFloat()
        tapEligible = event.x >= -slop && event.x < v.width + slop &&
            event.y >= -slop && event.y < v.height + slop
        if (event.actionMasked == MotionEvent.ACTION_MOVE) {
            if (isLongPressActive) {
                highlightAccent(x, y)
                return
            }
            val dx = x - keyDownRawX
            val dy = y - keyDownRawY
            if (!tapEligible || dx * dx + dy * dy > slop * slop) {
                cancelLongPress()
                if (popup != null || pendingKeyPopupAnchor != null) dismissPopup()
            }
            highlightKey(tapTarget(v, key, x, y))
            when {
                key.code == -5 -> {
                    if (!backspaceRepeatStarted && x < backspaceSwipeX - dp(36) &&
                        kotlin.math.abs(dy) < minOf(v.height * .6f, -dx * .65f)) {
                        stopBackspaceRepeat()
                        deleteWordBeforeCursor()
                        backspaceSwipeX = x
                        performKeyHaptic(v, clockTick = true)
                        scheduleSuggestionUpdate()
                    }
                    if (!tapEligible) stopBackspaceRepeat()
                }
                spaceActive -> {
                    val delta = x - spaceLastX
                    if (!spaceMoved && kotlin.math.abs(dy) * 1.5f > kotlin.math.abs(delta)) return
                    val step = cursorStep
                    if (kotlin.math.abs(delta) >= (if (spaceMoved) step else maxOf(dp(16).toFloat(), slop))) {
                        val moves = (delta / step).toInt()
                        moveCursor(moves)
                        spaceLastX += moves * step
                        spaceMoved = true
                        lastAutoCorrection = null
                        lastSpaceTime = 0
                        performKeyHaptic(v, clockTick = true)
                    }
                }
                glideSequence.isNotEmpty() && (glideInProgress || !tapEligible) -> {
                    val target = glideKeyAt(x, y) ?: return
                    if (target == glideSequence.last().code || glideSequence.length >= 64) return
                    glideSequence.append(target.toChar())
                    // A slight drift onto the neighbour is a tap correction,
                    // not a word with an automatic trailing space.
                    if (!glideInProgress && glideSequence.length >= 3 &&
                        glideSequence.any { it != glideSequence.first() && it.code != target } &&
                        target != glideSequence.first().code &&
                        dx * dx + dy * dy > v.width * v.width * 1.44f) {
                        glideInProgress = true
                        highlightKey(null)
                        performKeyHaptic(v, clockTick = true)
                    }
                }
            }
            return
        }
        if (event.actionMasked != MotionEvent.ACTION_UP) return
        val alternate = if (isLongPressActive && event.eventTime - event.downTime >= accentLongPressMs)
            longPressAccents.getOrNull(selectedAccentIndex) else null
        val tap = if (!spaceMoved && !backspaceRepeatStarted && !backspaceWordDeleted)
            tapTarget(v, key, x, y) else null
        when {
            alternate != null -> {
                commitAlternate(alternate)
                consumeShift()
            }
            glideInProgress -> {
                glideKeyAt(x, y)?.let { if (it != glideSequence.last().code) glideSequence.append(it.toChar()) }
                commitGlideWord()
                consumeShift()
            }
            tap != null -> {
                clearPress()
                tap.performClick()
                return
            }
        }
        clearPress()
        scheduleSuggestionUpdate()
    }

    private fun glideKeyAt(rawX: Float, rawY: Float): Int? {
        // Raw MotionEvent coordinates are screen relative; global visible
        // rectangles are window relative for an IME. Reuse until layout changes.
        if (!boundsReady) {
            for ((code, view) in glideKeyViews) {
                view.getLocationOnScreen(point)
                letterBounds[code - 97].set(point[0], point[1], point[0] + view.width, point[1] + view.height)
            }
            boundsReady = true
        }
        val index = letterBounds.indexOfFirst { it.contains(rawX.toInt(), rawY.toInt()) }
        return if (index >= 0) index + 97 else null
    }

    private fun moveCursor(delta: Int) {
        val connection = activeInputConnection() ?: return
        try {
            val extracted = connection.getExtractedText(ExtractedTextRequest().apply {
                hintMaxChars = 512
                hintMaxLines = 4
            }, 0) ?: return
            val text = extracted.text ?: return
            var pos = extracted.selectionEnd.coerceIn(0, text.length)
            // Never land inside a UTF-16 surrogate pair or a joined emoji.
            if (Build.VERSION.SDK_INT >= 24) {
                deletionBoundary.setText(text.toString())
                for (i in 0 until kotlin.math.abs(delta)) {
                    val next = if (delta < 0) deletionBoundary.preceding(pos) else deletionBoundary.following(pos)
                    if (next < 0) break
                    pos = next
                }
            } else {
                pos = (pos + delta).coerceIn(0, text.length)
                if (pos in 1 until text.length && text[pos].isLowSurrogate()) pos += if (delta > 0) 1 else -1
            }
            val target = extracted.startOffset + pos
            connection.setSelection(target, target)
        } catch (_: RuntimeException) {
            if (ic === connection) ic = null
        }
    }

    private fun commitAlternate(label: String) {
        val value = if (shiftOn && label.length == 1 && label[0].isLetter()) {
            label.uppercase(Locale.getDefault())
        } else {
            label
        }
        lastAutoCorrection = null
        commitTextSafely(value)
    }
    private fun commitGlideWord() {
        val word = glideSequence.toString()
        if (word.isNotEmpty()) {
            val matched = findBestMatch(word)
            val result = matched ?: word
            val committed = when {
                capsLock -> result.uppercase(currentLocale())
                shiftOn -> result.replaceFirstChar { it.uppercase(currentLocale()) }
                else -> result
            }
            lastAutoCorrection = null
            if (commitTextSafely("$committed ")) {
                // A glide gesture completes a word, just like a suggestion tap.
                if (matched != null && predictionEnabled) observeWordAsync(result, null, null)
            }
        }
    }

    private fun findBestMatch(word: String): String? {
        // A swipe from H to E to L to O crosses other keys, and a repeated
        // letter has only one stop. Prefer the longest ordered match with
        // both endpoints anchored, rather than completing an arbitrary prefix.
        val words = if (languageTag.startsWith("ro")) romanianDictionary else dictionary
        var best: String? = null
        var bestStops = 2
        for (candidate in words[word.first()].orEmpty()) {
            if (candidate == word) return candidate
            val path = if (languageTag.startsWith("ro")) candidate
                .replace('ă', 'a').replace('â', 'a').replace('î', 'i')
                .replace('ș', 's').replace('ț', 't') else candidate
            if (path.last() != word.last()) continue
            var stops = 1
            var index = 0
            for (i in 1 until path.length) {
                if (path[i] == path[i - 1]) continue
                index = word.indexOf(path[i], index + 1)
                if (index < 0) break
                stops++
            }
            if (index >= 0 && stops > bestStops && word.length <= stops * 4) {
                bestStops = stops
                best = candidate
            }
        }
        return best
    }

    private fun cancelLongPress() {
        longPressRunnable?.let { handler.removeCallbacks(it) }
        longPressRunnable = null
    }

    private fun cancelGlide() {
        glideSequence.clear()
        glideInProgress = false
    }

    private fun cancelKeyPopup() {
        handler.removeCallbacks(keyPopupTask)
        pendingKeyPopupAnchor = null
        pendingKeyPopupLabel = ""
    }

    private fun popupOffset(anchor: View, width: Int): Int {
        anchor.getLocationInWindow(point)
        val left = (point[0] + (anchor.width - width) / 2)
            .coerceIn(0, (anchor.rootView.width - width).coerceAtLeast(0))
        return left - point[0]
    }

    private fun showAccentPopup(anchor: View, accents: List<String>) {
        dismissAccentPopup()
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(dp(6), dp(5), dp(6), dp(5))
            gravity = Gravity.CENTER_VERTICAL
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadii = FloatArray(8) { dp(14).toFloat() }
                setColor(th.popupBg)
                setStroke(dp(1), th.keyBorder)
            }
        }
        for (accent in accents) {
            container.addView(TextView(this).apply {
                text = accent
                gravity = Gravity.CENTER
                setTextColor(th.popupText)
                textSize = 22f
                typeface = Typeface.DEFAULT_BOLD
                setIncludeFontPadding(false)
                layoutParams = lp(dp(42), dp(42))
                setPadding(0, 0, 0, 0)
                background = accentOptionBackground(false)
            })
        }
        selectedAccentIndex = 0
        if (container.childCount > 0) container.getChildAt(0).background = accentOptionBackground(true)
        val cell = minOf(dp(42), (anchor.rootView.width - dp(16)).coerceAtLeast(1) / accents.size)
        for (i in 0 until container.childCount) container.getChildAt(i).layoutParams.width = cell
        val pw = accents.size * cell + dp(12)
        val ph = dp(52)
        val window = PopupWindow(container, pw, ph, false).apply {
            elevation = 14f
            isTouchable = false
            isOutsideTouchable = false
            isClippingEnabled = false
        }
        if (showPopupWindowSafely(window, anchor, popupOffset(anchor, pw), -anchor.height - ph - dp(6))) {
            accentPopup = window
        }
    }
    private fun highlightAccent(touchX: Float, touchY: Float) {
        val popup = accentPopup ?: return
        if (!popup.isShowing) return
        val container = popup.contentView as? LinearLayout ?: return
        if (container.childCount == 0) return
        container.getLocationOnScreen(point)
        val optionWidth = container.getChildAt(0).width.coerceAtLeast(1)
        val idx = if (touchY <= point[1] + container.height + dp(12)) {
            ((touchX - point[0] - dp(6)) / optionWidth).toInt().coerceIn(0, container.childCount - 1)
        } else 0
        if (idx != selectedAccentIndex) {
            container.getChildAt(selectedAccentIndex)?.background = accentOptionBackground(false)
            container.getChildAt(idx).background = accentOptionBackground(true)
            selectedAccentIndex = idx
            performKeyHaptic()
        }
    }

    private fun accentOptionBackground(selected: Boolean): GradientDrawable = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadii = FloatArray(8) { dp(8).toFloat() }
        setColor(if (selected) th.accent and 0x55FFFFFF else Color.TRANSPARENT)
    }
    private fun dismissAccentPopup() {
        runCatching { accentPopup?.dismiss() }; accentPopup = null; selectedAccentIndex = -1
    }

    private fun keyIconRes(key: KeyDef): Int = when (key.code) {
        -1 -> R.drawable.ic_shift
        -4 -> when {
            imeAction == EditorInfo.IME_ACTION_SEARCH -> R.drawable.ic_search
            returnLabel == "Enter" -> R.drawable.ic_keyboard_return
            else -> 0
        }
        -5 -> R.drawable.ic_backspace
        -6 -> R.drawable.ic_emoji_emotions
        else -> 0
    }
    private fun keyDescription(k: KeyDef): String = when (k.code) {
        -1 -> "Shift"
        -2 -> if (symbolsMode) "Letters" else "Symbols"
        -3 -> "Space, hold to change language"
        -4 -> returnLabel
        -5 -> "Backspace"
        -6 -> "Emoji"
        -7 -> "More symbols"
        -8 -> "Number symbols"
        else -> displayLabel(k)
    }

    private fun displayLabel(k: KeyDef): String {
        if (k.code == -3) return currentLocale().let { it.getDisplayLanguage(it).replaceFirstChar { c -> c.titlecase(it) } }
        if (k.code == -1) return if (capsLock) "\u21EA" else "\u21E7"
        if (k.code == -5) return "⌫"
        if (k.code == -4) return returnLabel
        if (k.code == -2) return if (symbolsMode) (if (numberPad) "123" else "ABC") else "?123"
        if (k.code == -7) return if (extendedSymbolsMode) "?123" else "=\\<"
        if (k.code == -6) return "\u263A"
        if (shiftOn && k.label.length == 1 && k.label[0] in 'a'..'z') return k.label.uppercase()
        return k.label
    }

    private fun refreshShift() {
        for ((code, key) in glideKeyViews) {
            val label = (if (shiftOn) code - 32 else code).toChar().toString()
            (key as TextView).text = label
            key.contentDescription = label
        }
        refreshShiftIcon()
    }

    private fun refreshShiftIcon() {
        shiftKey?.let { key ->
            (key.background as? KeyboardKeyBackgroundDrawable)?.setActiveState(capsLock)
            key.imageTintList = ColorStateList.valueOf(when {
                capsLock -> readableColor(th.funcText, th.accent)
                shiftOn -> readableColor(th.accent, th.funcBg)
                else -> th.funcText
            })
            key.contentDescription = if (capsLock) "Caps lock" else if (shiftOn) "Shift on" else "Shift"
        }
    }

    private fun consumeShift() {
        lastShiftTapTime = 0
        if (shiftOn && !capsLock) {
            shiftOn = false
            refreshShift()
        }
    }

    private fun capitalizeAfterBoundary() {
        val flags = InputType.TYPE_TEXT_FLAG_CAP_SENTENCES or InputType.TYPE_TEXT_FLAG_CAP_WORDS
        if (autoCapitalize && suggestionsAllowed && !shiftOn && !symbolsMode && currentInputType and flags != 0) {
            shiftOn = true
            refreshShift()
        }
    }

    private fun showPopup(anchor: View, label: String) {
        if (!popupOnKeyPress) return
        dismissPopup()
        if (label.isEmpty() || label == " ") return
        val pw = dp(52)
        val popupTheme = th
        val tv = keyPreviewText ?: TextView(this).apply {
            gravity = Gravity.CENTER
            textSize = 26f
            typeface = Typeface.DEFAULT_BOLD
        }.also { keyPreviewText = it }
        if (keyPreviewTheme != popupTheme) {
            tv.setTextColor(popupTheme.popupText)
            tv.background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadii = FloatArray(8) { dp(10).toFloat() }
                setColor(popupTheme.popupBg)
                setStroke(dp(2), popupTheme.accent)
            }
            keyPreviewTheme = popupTheme
        }
        tv.text = label
        val window = keyPreviewWindow ?: PopupWindow(tv, pw, pw, false).apply {
            elevation = 12f
            isTouchable = false
            isOutsideTouchable = false
            isClippingEnabled = false
        }.also { keyPreviewWindow = it }
        if (showPopupWindowSafely(window, anchor, popupOffset(anchor, pw), -anchor.height - pw - dp(6))) {
            popup = window
        }
    }

    private fun dismissPopup() {
        cancelKeyPopup()
        runCatching { popup?.dismiss() }
        popup = null
    }

    private fun handleKey(k: KeyDef) {
        if (k.code != -3) lastSpaceTime = 0L
        if (k.code >= 0) {
            val ch = if (shiftOn && k.code in 97..122) (k.code - 32).toChar() else k.code.toChar()
            lastAutoCorrection = null
            commitTextSafely(ch.toString())
            return
        }
        when (k.code) {
            -1 -> {
                val now = SystemClock.uptimeMillis()
                if (lastShiftTapTime > 0 && now - lastShiftTapTime < 300) {
                    capsLock = !capsLock
                    shiftOn = capsLock
                } else {
                    shiftOn = !shiftOn
                    capsLock = false
                }
                lastShiftTapTime = if (capsLock) 0L else now
                refreshShift()
            }
            -2 -> {
                symbolsMode = !symbolsMode
                extendedSymbolsMode = false
                shiftOn = false
                capsLock = false
                buildAll()
            }
            -3 -> commitSpace()
            -4 -> {
                lastAutoCorrection = null
                if (!sendDefaultEditorAction(true)) {
                    if (commitTextSafely("\n")) capitalizeAfterBoundary()
                }
            }
            -5 -> handleBackspace()
            -6 -> setEmojiMode(!emojiMode)
            -7 -> {
                extendedSymbolsMode = !extendedSymbolsMode
                buildAll()
            }
            -8 -> {
                extendedSymbolsMode = !extendedSymbolsMode
                buildAll()
            }
        }
    }

    private fun showKeyboardPicker() {
        (getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager)?.showInputMethodPicker()
    }

    private fun openSettings() {
        try {
            startActivity(Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            })
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                })
            } catch (_: Exception) {}
        }
    }

    private fun numericRows(): List<List<KeyDef>> {
        fun digit(c: Char) = KeyDef(c.code, c.toString(), 1f)
        val phone = inputClass == InputType.TYPE_CLASS_PHONE
        val date = inputClass == InputType.TYPE_CLASS_DATETIME
        val sign = currentInputType and InputType.TYPE_NUMBER_FLAG_SIGNED != 0
        val decimal = currentInputType and InputType.TYPE_NUMBER_FLAG_DECIMAL != 0
        val left = when {
            phone -> listOf(digit('*'), digit('#'))
            date -> listOf(digit('/'), digit(':'))
            decimal -> listOf(digit('.'))
            else -> emptyList()
        }
        return listOf(
            "123".map(::digit) + KeyDef(-5, "⌫", 1f),
            "456".map(::digit) + when {
                phone -> listOf(digit('+'))
                date || sign -> listOf(digit('-'))
                else -> emptyList()
            },
            "789".map(::digit) + KeyDef(-2, "?123", 1f),
            left + KeyDef(48, "0", 3f - left.size) + KeyDef(-4, "\n", 1f),
        )
    }

    private fun letterRows(): List<List<KeyDef>> = listOf(
        listOf(
            KeyDef(113, "q", 1f), KeyDef(119, "w", 1f), KeyDef(101, "e", 1f),
            KeyDef(114, "r", 1f), KeyDef(116, "t", 1f), KeyDef(121, "y", 1f),
            KeyDef(117, "u", 1f), KeyDef(105, "i", 1f), KeyDef(111, "o", 1f),
            KeyDef(112, "p", 1f),
        ),
        listOf(
            KeyDef(97, "a", 1f), KeyDef(115, "s", 1f), KeyDef(100, "d", 1f),
            KeyDef(102, "f", 1f), KeyDef(103, "g", 1f), KeyDef(104, "h", 1f),
            KeyDef(106, "j", 1f), KeyDef(107, "k", 1f), KeyDef(108, "l", 1f),
        ),
        listOf(
            KeyDef(-1, "\u21E7", 1.5f),
            KeyDef(122, "z", 1f), KeyDef(120, "x", 1f), KeyDef(99, "c", 1f),
            KeyDef(118, "v", 1f), KeyDef(98, "b", 1f), KeyDef(110, "n", 1f),
            KeyDef(109, "m", 1f),
            KeyDef(-5, "\u232B", 1.5f),
        ),
        listOf(
            KeyDef(-2, "?123", 1.5f),
            when (currentInputType and InputType.TYPE_MASK_VARIATION) {
                InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS, InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS -> KeyDef(64, "@", 1f)
                InputType.TYPE_TEXT_VARIATION_URI -> KeyDef(47, "/", 1f)
                else -> KeyDef(44, ",", 1f)
            },
            KeyDef(-6, "\u263A", 1f),
            KeyDef(-3, " ", 4f),
            KeyDef(46, ".", 1f),
            KeyDef(-4, "\n", 1.5f),
        ),
    )

    private fun symbolRows(): List<List<KeyDef>> = if (extendedSymbolsMode) listOf(
        listOf(
            KeyDef(126, "~", 1f), KeyDef(96, "\u0060", 1f), KeyDef(124, "|", 1f),
            KeyDef(183, "·", 1f), KeyDef(8730, "√", 1f), KeyDef(960, "π", 1f),
            KeyDef(247, "÷", 1f), KeyDef(215, "×", 1f), KeyDef(167, "§", 1f),
            KeyDef(916, "Δ", 1f),
        ),
        listOf(
            KeyDef(163, "£", 1f), KeyDef(934, "Φ", 1f), KeyDef(8364, "€", 1f),
            KeyDef(165, "¥", 1f), KeyDef(94, "^", 1f), KeyDef(176, "°", 1f),
            KeyDef(61, "=", 1f), KeyDef(123, "{", 1f), KeyDef(125, "}", 1f),
            KeyDef(92, "\\", 1f),
        ),
        listOf(
            KeyDef(-7, "?123", 1.5f), KeyDef(37, "%", 1f), KeyDef(169, "©", 1f),
            KeyDef(174, "®", 1f), KeyDef(8482, "™", 1f), KeyDef(10003, "✓", 1f),
            KeyDef(91, "[", 1f), KeyDef(93, "]", 1f), KeyDef(-5, "\u232B", 1.5f),
        ),
        listOf(
            KeyDef(-2, "ABC", 1.5f), KeyDef(60, "<", 1f), KeyDef(-8, "1234", 1f),
            KeyDef(-3, " ", 4f), KeyDef(62, ">", 1f), KeyDef(-4, "\n", 1.5f),
        ),
    ) else listOf(
        listOf(
            KeyDef(49, "1", 1f), KeyDef(50, "2", 1f), KeyDef(51, "3", 1f),
            KeyDef(52, "4", 1f), KeyDef(53, "5", 1f), KeyDef(54, "6", 1f),
            KeyDef(55, "7", 1f), KeyDef(56, "8", 1f), KeyDef(57, "9", 1f),
            KeyDef(48, "0", 1f),
        ),
        listOf(
            KeyDef(64, "@", 1f), KeyDef(35, "#", 1f), KeyDef(36, "\$", 1f),
            KeyDef(95, "_", 1f), KeyDef(38, "&", 1f), KeyDef(45, "-", 1f),
            KeyDef(43, "+", 1f), KeyDef(40, "(", 1f), KeyDef(41, ")", 1f),
            KeyDef(47, "/", 1f),
        ),
        listOf(
            KeyDef(-7, "=\\<", 1.5f), KeyDef(42, "*", 1f), KeyDef(34, "\"", 1f),
            KeyDef(39, "'", 1f), KeyDef(58, ":", 1f), KeyDef(59, ";", 1f),
            KeyDef(33, "!", 1f), KeyDef(63, "?", 1f), KeyDef(-5, "\u232B", 1.5f),
        ),
        listOf(
            KeyDef(-2, "ABC", 1.5f), KeyDef(44, ",", 1f), KeyDef(-8, "1234", 1f),
            KeyDef(-3, " ", 4f), KeyDef(61, "=", 1f), KeyDef(46, ".", 1f),
            KeyDef(-4, "\n", 1.5f),
        ),
    )
    data class KeyDef(val code: Int, val label: String, val weight: Float)

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()
}
