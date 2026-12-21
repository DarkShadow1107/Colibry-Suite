package com.colibry.desktop.presentation

import android.app.ActivityManager
import android.app.ActivityOptions
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ResolveInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.drawable.GradientDrawable
import android.os.SystemClock
import android.text.Editable
import android.text.TextWatcher
import android.view.Display
import android.view.Gravity
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.PointerIcon
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.*
import com.colibry.desktop.ColibryDesktopApp
import com.colibry.desktop.linux.FedoraDesktopView
import com.colibry.desktop.linux.FedoraEnvironment
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/** An independent workspace hosted by an activity or an external display. */
class DesktopWorkspace(
    private val context: Context,
    private val display: Display,
    private val onError: (String) -> Unit,
    private val onExternalAppOpened: (() -> Unit)? = null,
    private val onWorkspaceRequested: (() -> Unit)? = null,
    private val onExit: (() -> Unit)? = null,
    private val onBrowserSharing: (() -> Unit)? = null,
    private val onFedoraFullscreen: (Boolean) -> Unit = {},
) {
    private lateinit var root: FrameLayout
    private lateinit var desktopHost: FrameLayout
    private lateinit var desktopStrip: LinearLayout
    private inner class DesktopTab(val number: Int, val surface: FrameLayout) {
        var activeWindow: DesktopWindow? = null
    }
    private val desktops = mutableListOf<DesktopTab>()
    private lateinit var currentDesktop: DesktopTab
    private var nextDesktopNumber = 1
    private val workspace get() = currentDesktop.surface
    private var activeWindow: DesktopWindow?
        get() = currentDesktop.activeWindow
        set(value) { currentDesktop.activeWindow = value }
    private lateinit var tasks: LinearLayout
    private lateinit var pins: LinearLayout
    private var startMenu: View? = null
    private var snapOverlay: View? = null
    private data class LauncherEntry(val info: ResolveInfo, val label: String, val component: ComponentName)
    private var appEntries: List<LauncherEntry> = emptyList()
    private val iconCache = android.util.LruCache<ComponentName, android.graphics.drawable.Drawable.ConstantState>(64)
    private var lastScan = -1L
    private val desktopPreferences get() = context.getSharedPreferences("mirror_desktop", 0)
    private val pinnedComponents get() = desktopPreferences.getString("start_pins", "")
        .orEmpty().split('|').mapNotNull(ComponentName::unflattenFromString)
    private lateinit var cursor: View
    private val windows = mutableListOf<DesktopWindow>()
    private var fedoraView: FedoraDesktopView? = null
    private var fedoraWindowBody: ViewGroup? = null
    private val fedora get() = (context.applicationContext as ColibryDesktopApp).fedora
    private val worker = Executors.newSingleThreadExecutor()
    private var released = false
    private var yieldedToApp = false
    private var workspaceVisible = true
    private var pointerX = 200f
    private var pointerY = 160f
    private var dragging = false
    private var phoneMouseButtons = 0
    private var pointerDownAt = 0L
    private val rootLocation = IntArray(2)
    private fun dp(value: Int) = (value * context.resources.displayMetrics.density).toInt()
    private fun panel(color: Int = 0xF51C1830.toInt()) = GradientDrawable().apply {
        setColor(color); cornerRadius = dp(12).toFloat(); setStroke(dp(1), 0xFF46405C.toInt())
    }

    fun createView(): View {
        root = object : FrameLayout(context) {
            override fun onResolvePointerIcon(event: MotionEvent, pointerIndex: Int): PointerIcon =
                PointerIcon.getSystemIcon(context, PointerIcon.TYPE_NULL)

            override fun dispatchTouchEvent(event: MotionEvent): Boolean {
                updateHardwarePointer(event)
                return super.dispatchTouchEvent(event)
            }

            override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
                updateHardwarePointer(event)
                return super.dispatchGenericMotionEvent(event)
            }
        }.apply {
            background = GradientDrawable(GradientDrawable.Orientation.TL_BR,
                intArrayOf(0xFF101B31.toInt(), 0xFF283455.toInt(), 0xFF111A2B.toInt()))
        }
        desktopHost = FrameLayout(context)
        root.addView(desktopHost, FrameLayout.LayoutParams(-1, -1).apply {
            topMargin = dp(48)
            bottomMargin = dp(58)
        })
        val topBar = LinearLayout(context).apply {
            gravity = Gravity.CENTER_VERTICAL
            background = panel()
        }
        desktopStrip = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
        val tabScroll = HorizontalScrollView(context).apply {
            isHorizontalScrollBarEnabled = false
            addView(desktopStrip)
        }
        topBar.addView(tabScroll, LinearLayout.LayoutParams(0, -1, 1f))
        topBar.addView(button("+") { newDesktop() }.apply { contentDescription = "New desktop tab" })
        topBar.addView(button("−") { closeDesktop() }.apply { contentDescription = "Close empty desktop tab" })
        onExit?.let { exit ->
            topBar.addView(button("Exit", exit).apply { contentDescription = "Exit local workspace" })
        }
        root.addView(topBar, FrameLayout.LayoutParams(-1, dp(48), Gravity.TOP))
        currentDesktop = makeDesktop()
        renderDesktopTabs()
        val dock = LinearLayout(context).apply {
            gravity = Gravity.CENTER_VERTICAL; setPadding(dp(12), dp(4), dp(12), dp(4)); background = panel()
        }
        root.addView(dock, FrameLayout.LayoutParams(-1, dp(58), Gravity.BOTTOM))
        val taskScroll = HorizontalScrollView(context).apply { isFillViewport = true }
        val center = LinearLayout(context).apply { gravity = Gravity.CENTER }
        center.addView(button("⊞ Start") { showApps() }.apply { contentDescription = "Open Start" })
        pins = LinearLayout(context)
        center.addView(pins)
        tasks = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
        center.addView(tasks)
        taskScroll.addView(center)
        dock.addView(taskScroll, LinearLayout.LayoutParams(0, -1, 1f))
        dock.addView(TextClock(context).apply {
            format12Hour = "h:mm a\nEEE, MMM d"; format24Hour = "HH:mm\nEEE, MMM d"; textSize = 13f; setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            setPadding(dp(12), 0, dp(12), 0)
        })
        dock.addView(button("▏") { closeStart(); closeSnapLayouts(); minimizeAll() }.apply {
            contentDescription = "Show desktop"
        })
        cursor = object : View(context) {
            private val arrow = Path().apply {
                moveTo(1.5f, 1.5f)
                lineTo(1.5f, 21f)
                lineTo(6.5f, 16.5f)
                lineTo(10.5f, 24f)
                lineTo(14f, 22.2f)
                lineTo(10f, 14.8f)
                lineTo(17.5f, 14.8f)
                close()
            }
            private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
            private val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = 0xFF13161B.toInt()
                style = Paint.Style.STROKE
                strokeWidth = 1.7f
                strokeJoin = Paint.Join.ROUND
            }
            override fun onDraw(canvas: Canvas) {
                canvas.save()
                canvas.scale(width / 20f, height / 27f)
                canvas.drawPath(arrow, fill)
                canvas.drawPath(arrow, border)
                canvas.restore()
            }
        }.apply {
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            isClickable = false
            isFocusable = false
            visibility = if (onExit == null) View.VISIBLE else View.INVISIBLE
        }
        root.addView(cursor, FrameLayout.LayoutParams(dp(20), dp(27)))
        root.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> clampPointer() }
        refreshPins()
        loadApps { refreshPins() }
        root.post { pointerX = root.width / 2f; pointerY = root.height / 2f; updatePointer() }
        return root
    }

    private fun makeDesktop(): DesktopTab {
        val surface = FrameLayout(context)
        surface.addView(TextView(context).apply {
            text = "COLIBRY DESKTOP\n\nOpen Start for Web, Notes, Fedora and installed apps."
            textSize = 20f
            setTextColor(0xFFB9C7E1.toInt())
            setPadding(dp(24), dp(28), dp(24), 0)
        })
        surface.addOnLayoutChangeListener { _, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom ->
            if (right - left != oldRight - oldLeft || bottom - top != oldBottom - oldTop) {
                windows.filter { it.desktop.surface === surface }.forEach { it.fitToDesktop() }
            }
        }
        desktopHost.addView(surface, FrameLayout.LayoutParams(-1, -1))
        return DesktopTab(nextDesktopNumber++, surface).also(desktops::add)
    }

    private fun renderDesktopTabs() {
        desktopStrip.removeAllViews()
        for (desktop in desktops) {
            desktopStrip.addView(button("Desktop ${desktop.number}") { selectDesktop(desktop) }.apply {
                isSelected = desktop === currentDesktop
                if (isSelected) background = panel(0xFF365A70.toInt())
            })
        }
    }

    private fun newDesktop() {
        if (desktops.size >= 4) { onError("Up to four desktop tabs can stay open"); return }
        selectDesktop(makeDesktop())
    }

    private fun closeDesktop() {
        if (desktops.size == 1) return
        if (windows.any { it.desktop === currentDesktop }) {
            onError("Close this desktop’s windows before closing the tab")
            return
        }
        val old = currentDesktop
        val index = desktops.indexOf(old)
        selectDesktop(desktops[if (index == 0) 1 else index - 1])
        desktopHost.removeView(old.surface)
        desktops.remove(old)
        renderDesktopTabs()
    }

    private fun selectDesktop(desktop: DesktopTab) {
        if (desktop === currentDesktop) return
        cancelDrag()
        closeStart()
        closeSnapLayouts()
        val previous = currentDesktop
        previous.surface.findFocus()?.clearFocus()
        currentDesktop = desktop
        previous.surface.visibility = View.GONE
        desktop.surface.visibility = View.VISIBLE
        windows.forEach { it.syncContentVisibility() }
        tasks.removeAllViews()
        windows.filter { it.desktop === desktop }.forEach { tasks.addView(it.task) }
        desktop.activeWindow?.restore()
        refreshTasks()
        renderDesktopTabs()
    }

    private fun button(label: String, action: () -> Unit) = Button(context).apply {
        text = label; isAllCaps = false; textSize = 13f; setTextColor(Color.WHITE)
        background = panel(0xE52B3047.toInt())
        setOnClickListener { action() }; minWidth = dp(48); minimumHeight = dp(44)
    }

    private fun refreshTasks() {
        windows.forEach { window ->
            val selected = window === activeWindow && window.visibility == View.VISIBLE
            window.task.background = panel(if (selected) 0xFF365A70.toInt() else 0xE52B3047.toInt())
            window.task.contentDescription = "${window.title}, ${if (selected) "active" else if (window.visibility == View.GONE) "minimized" else "open"}"
        }
    }

    private fun minimizeAll() {
        windows.filter { it.desktop === currentDesktop }.forEach { it.minimize() }
    }

    private inner class DesktopWindow(val desktop: DesktopTab, val title: String, val content: View,
        private val onClose: () -> Unit = {},
        private val onPause: () -> Unit = {},
        private val onResume: () -> Unit = {}) : FrameLayout(context) {
        private var maximized = false
        private var restoreX = 0f; private var restoreY = 0f
        private var restoreWidth = dp(680); private var restoreHeight = dp(460)
        private var contentActive = true
        val task = button(title) {
            if (visibility == VISIBLE && activeWindow === this) minimize() else restore()
        }
        override fun dispatchTouchEvent(event: MotionEvent): Boolean {
            // Clicking anywhere on a window, not only its title bar, should
            // raise it above its siblings before the interaction continues.
            if (event.actionMasked == MotionEvent.ACTION_DOWN) activate()
            return super.dispatchTouchEvent(event)
        }
        init {
            background = panel(); elevation = dp(12).toFloat(); clipToOutline = true
            val column = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
            addView(column, LayoutParams(-1, -1))
            val bar = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL; background = panel(0xFF28223B.toInt()) }
            val name = TextView(context).apply { text = title; setTextColor(Color.WHITE); textSize = 14f; setPadding(dp(14), 0, 0, 0) }
            bar.addView(name, LinearLayout.LayoutParams(0, -1, 1f))
            if (content is FedoraDesktopView && onExit != null) {
                bar.addView(button("⌨") {
                    content.requestFocus()
                    context.getSystemService(android.view.inputmethod.InputMethodManager::class.java)
                        ?.showSoftInput(content, android.view.inputmethod.InputMethodManager.SHOW_IMPLICIT)
                }.apply { contentDescription = "Show Fedora keyboard" })
            }
            bar.addView(button("−") { minimize() }.apply { contentDescription = "Minimize $title" })
            bar.addView(button("▦") { showSnapLayouts(this) }.apply { contentDescription = "Snap layouts for $title" })
            bar.addView(button("□") { maximize() }.apply { contentDescription = "Maximize or restore $title" })
            bar.addView(button("×") { close() }.apply { contentDescription = "Close $title" })
            for (index in 1 until bar.childCount) {
                bar.getChildAt(index).layoutParams = LinearLayout.LayoutParams(dp(48), -1)
            }
            column.addView(bar, LinearLayout.LayoutParams(-1, dp(48)))
            column.addView(content, LinearLayout.LayoutParams(-1, 0, 1f))
            var downX = 0f; var downY = 0f; var startX = 0f; var startY = 0f
            var lastTapAt = 0L
            name.setOnTouchListener { _, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        activate(); downX = event.rawX; downY = event.rawY; startX = x; startY = y
                    }
                    MotionEvent.ACTION_MOVE -> if (!maximized) {
                        x = (startX + event.rawX - downX).coerceIn(0f, (workspace.width - dp(100)).coerceAtLeast(0).toFloat())
                        y = (startY + event.rawY - downY).coerceIn(0f, (workspace.height - dp(48)).coerceAtLeast(0).toFloat())
                    }
                    MotionEvent.ACTION_UP -> {
                        val stationary = abs(event.rawX - downX) < dp(12) &&
                            abs(event.rawY - downY) < dp(12)
                        val now = SystemClock.uptimeMillis()
                        if (stationary && lastTapAt != 0L && now - lastTapAt <= 350) {
                            // Double tap on the title bar toggles maximize/restore.
                            lastTapAt = 0L
                            maximize()
                        } else {
                            lastTapAt = if (stationary) now else 0L
                            if (!stationary && !maximized) snapFromEdge(event.rawX)
                        }
                    }
                }
                true
            }
            val resize = TextView(context).apply { text = "◢"; textSize = 24f; setTextColor(0xFF76E9DF.toInt()); gravity = Gravity.BOTTOM or Gravity.END }
            addView(resize, LayoutParams(dp(28), dp(28), Gravity.BOTTOM or Gravity.END))
            var resizeStartX = 0f; var resizeStartY = 0f
            var resizeWidth = 0; var resizeHeight = 0
            resize.setOnTouchListener { _, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        activate()
                        resizeStartX = event.rawX; resizeStartY = event.rawY
                        resizeWidth = width; resizeHeight = height
                    }
                    MotionEvent.ACTION_MOVE -> if (!maximized) {
                        val availableWidth = (workspace.width - x).toInt().coerceAtLeast(1)
                        val availableHeight = (workspace.height - y).toInt().coerceAtLeast(1)
                        layoutParams = layoutParams.apply {
                            width = (resizeWidth + event.rawX - resizeStartX).toInt()
                                .coerceIn(dp(260).coerceAtMost(availableWidth), availableWidth)
                            height = (resizeHeight + event.rawY - resizeStartY).toInt()
                                .coerceIn(dp(180).coerceAtMost(availableHeight), availableHeight)
                        }
                    }
                }
                true
            }
        }
        private fun activate() {
            desktop.activeWindow = this
            bringToFront()
            refreshTasks()
        }
        fun minimize() {
            if (visibility != VISIBLE) return
            visibility = GONE
            syncContentVisibility()
            if (desktop.activeWindow === this) desktop.activeWindow = null
            refreshTasks()
        }
        fun restore() {
            selectDesktop(desktop)
            visibility = VISIBLE
            activate()
            syncContentVisibility()
            content.requestFocus()
        }
        fun syncContentVisibility() {
            val active = workspaceVisible && desktop === currentDesktop && visibility == VISIBLE &&
                (fedoraWindowBody == null || content === fedoraView)
            if (active == contentActive) return
            contentActive = active
            if (active) onResume() else onPause()
        }
        fun fitToDesktop() {
            val surface = desktop.surface
            if (maximized || surface.width <= 0 || surface.height <= 0) return
            val params = layoutParams
            val newWidth = params.width.coerceIn(1, surface.width)
            val newHeight = params.height.coerceIn(1, surface.height)
            if (params.width != newWidth || params.height != newHeight) {
                params.width = newWidth
                params.height = newHeight
                layoutParams = params
            }
            x = x.coerceIn(0f, (surface.width - newWidth).toFloat())
            y = y.coerceIn(0f, (surface.height - newHeight).toFloat())
        }
        fun maximize() {
            if (!maximized) {
                restoreX = x; restoreY = y; restoreWidth = width; restoreHeight = height
                x = 0f; y = 0f; layoutParams = LayoutParams(-1, -1)
            } else {
                layoutParams = LayoutParams(restoreWidth, restoreHeight); x = restoreX; y = restoreY
            }
            maximized = !maximized
            fitToDesktop()
        }
        /** Releasing a drag near the left/right edge snaps the window to that half. */
        private fun snapFromEdge(rawX: Float) {
            if (workspace.width <= 0) return
            val location = IntArray(2)
            workspace.getLocationOnScreen(location)
            val localX = rawX - location[0]
            val half = (workspace.width / 2).coerceAtLeast(dp(280)).coerceAtMost(workspace.width)
            when {
                localX <= dp(24) -> snapTo(0, 0, half, workspace.height)
                localX >= workspace.width - dp(24) -> snapTo(workspace.width - half, 0, half, workspace.height)
            }
        }
        fun snapTo(left: Int, top: Int, width: Int, height: Int) {
            val w = width.coerceAtMost(workspace.width)
            val h = height.coerceAtMost(workspace.height)
            if (w <= 0 || h <= 0) return
            maximized = false
            layoutParams = LayoutParams(w, h)
            x = left.toFloat().coerceIn(0f, (workspace.width - w).coerceAtLeast(0).toFloat())
            y = top.toFloat().coerceIn(0f, (workspace.height - h).coerceAtLeast(0).toFloat())
            restoreX = x; restoreY = y; restoreWidth = w; restoreHeight = h
        }
        fun close() {
            desktop.surface.removeView(this)
            tasks.removeView(task)
            windows.remove(this)
            if (desktop.activeWindow === this) desktop.activeWindow = null
            onClose()
            refreshTasks()
        }
    }

    private fun showSnapLayouts(target: DesktopWindow) {
        closeStart()
        closeSnapLayouts()
        val overlay = FrameLayout(context).apply { setOnClickListener { closeSnapLayouts() } }
        val menu = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            background = panel()
            setPadding(dp(8), dp(8), dp(8), dp(8))
            isClickable = true
        }
        menu.addView(TextView(context).apply {
            text = "Snap ${target.title}"
            setTextColor(Color.WHITE)
            setPadding(dp(8), dp(4), dp(8), dp(4))
        })
        val layouts = listOf(
            "Left half" to intArrayOf(0, 0, 1, 2),
            "Right half" to intArrayOf(1, 0, 2, 2),
            "Top left" to intArrayOf(0, 0, 1, 1),
            "Top right" to intArrayOf(1, 0, 2, 1),
            "Bottom left" to intArrayOf(0, 1, 1, 2),
            "Bottom right" to intArrayOf(1, 1, 2, 2),
        )
        for (pair in layouts.chunked(2)) {
            val row = LinearLayout(context)
            for ((label, edges) in pair) {
                val choice = button(label) {
                    closeSnapLayouts()
                    val left = workspace.width * edges[0] / 2
                    val top = workspace.height * edges[1] / 2
                    val right = workspace.width * edges[2] / 2
                    val bottom = workspace.height * edges[3] / 2
                    target.snapTo(left, top, right - left, bottom - top)
                }
                row.addView(choice, LinearLayout.LayoutParams(0, dp(44), 1f))
            }
            menu.addView(row, LinearLayout.LayoutParams(-1, dp(48)))
        }
        val width = minOf(dp(272), workspace.width.coerceAtLeast(1))
        overlay.addView(menu, FrameLayout.LayoutParams(width, -2).apply {
            leftMargin = (target.x.toInt() + target.width - width).coerceIn(0, (workspace.width - width).coerceAtLeast(0))
            topMargin = (target.y.toInt() + dp(48)).coerceIn(0, (workspace.height - dp(188)).coerceAtLeast(0))
        })
        root.addView(overlay, FrameLayout.LayoutParams(-1, -1).apply {
            topMargin = dp(48)
            bottomMargin = dp(58)
        })
        snapOverlay = overlay
        cursor.bringToFront()
    }

    private fun closeSnapLayouts() {
        snapOverlay?.let(root::removeView)
        snapOverlay = null
    }

    private fun openWindow(title: String, content: View, onPause: () -> Unit = {},
        onResume: () -> Unit = {}, onClose: () -> Unit = {}) {
        if (released) return
        if (windows.size >= 6) { onError("Close a desktop window before opening another (limit: 6)"); return }
        val offset = dp(20 + windows.count { it.desktop === currentDesktop } * 22)
        val view = DesktopWindow(currentDesktop, title, content, onClose, onPause, onResume)
        workspace.addView(view, FrameLayout.LayoutParams(
            dp(720).coerceAtMost(workspace.width.coerceAtLeast(dp(280))),
            dp(480).coerceAtMost(workspace.height.coerceAtLeast(dp(200)))))
        view.x = offset.toFloat().coerceAtMost((workspace.width - dp(280)).coerceAtLeast(0).toFloat())
        view.y = offset.toFloat().coerceAtMost((workspace.height - dp(200)).coerceAtLeast(0).toFloat())
        windows.add(view); tasks.addView(view.task); view.restore()
        view.fitToDesktop()
    }

    fun openBrowser() {
        if (!::root.isInitialized || windows.size >= 6) return
        val column = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL; setBackgroundColor(Color.WHITE) }
        val address = EditText(context).apply { setSingleLine(true); hint = "Search or enter an HTTPS address"; inputType = android.text.InputType.TYPE_CLASS_TEXT or android.text.InputType.TYPE_TEXT_VARIATION_URI }
        val web = WebView(context).apply {
            webViewClient = object : WebViewClient() {
                override fun onPageFinished(view: WebView, url: String?) {
                    super.onPageFinished(view, url)
                    if (!address.hasFocus() && !url.isNullOrBlank() && url != "about:blank") {
                        address.setText(url)
                    }
                }
            }
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            settings.mediaPlaybackRequiresUserGesture = true
            settings.mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
            setDownloadListener { url, _, _, _, _ ->
                if (url.startsWith("https://")) launchIntent(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)))
            }
        }
        address.setOnEditorActionListener { _, _, _ ->
            val input = address.text.toString().trim()
            val url = when {
                input.startsWith("https://") -> input
                input.contains('.') && !input.contains(' ') && !input.contains(":") -> "https://$input"
                else -> "https://www.google.com/search?q=${android.net.Uri.encode(input)}"
            }
            web.loadUrl(url); web.requestFocus(); true
        }
        val navigation = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
        navigation.addView(button("‹") { if (web.canGoBack()) web.goBack() }.apply { contentDescription = "Back" })
        navigation.addView(button("›") { if (web.canGoForward()) web.goForward() }.apply { contentDescription = "Forward" })
        navigation.addView(button("↻") { web.reload() }.apply { contentDescription = "Reload" })
        navigation.addView(address, LinearLayout.LayoutParams(0, dp(48), 1f))
        column.addView(navigation, LinearLayout.LayoutParams(-1, dp(48)))
        column.addView(web, LinearLayout.LayoutParams(-1, 0, 1f))
        openWindow("Web", column, onPause = { web.onPause() }, onResume = { web.onResume() }) {
            web.stopLoading()
            web.destroy()
        }
    }

    fun openFedora() {
        if (!::root.isInitialized || released) return
        if (fedoraWindowBody != null) return
        val external = display.displayId != Display.DEFAULT_DISPLAY
        val existing = windows.firstOrNull { it.content === fedoraView }
        if (existing != null) {
            val view = fedoraView
            if (view != null && fedora.ownsGraphics(view)) {
                existing.restore()
                if (external) enterFedoraFullscreen(view)
                return
            }
            existing.close()
        }
        if (windows.size >= 6) { onError("Close a window before opening Fedora"); return }
        if (!fedora.supported || !fedora.status.value.graphicsInstalled) {
            openFedoraSetup()
            return
        }
        val view = FedoraDesktopView(context)
        val w = if (external) root.width.takeIf { it > 0 } ?: display.mode.physicalWidth else 1280
        val h = if (external) root.height.takeIf { it > 0 } ?: display.mode.physicalHeight else 800
        val scale = minOf(1.0, 1920.0 / w, 1200.0 / h)
        if (!fedora.startGraphics(view, (w * scale).toInt().coerceAtLeast(1), (h * scale).toInt().coerceAtLeast(1), view::run) { failure ->
                if (fedoraView === view) {
                    leaveFedoraFullscreen()
                    view.showFailure(failure)
                    if (failure == null) windows.firstOrNull { it.content === view }?.close()
                    else onError(failure)
                }
            }) {
            view.close()
            onError("Fedora is already open in another workspace or is busy")
            return
        }
        fedoraView = view
        openWindow("Fedora", view, onPause = { view.pauseFrames() }, onResume = { view.resumeFrames() }) {
            stopFedoraView()
        }
        if (external) enterFedoraFullscreen(view)
    }

    private fun enterFedoraFullscreen(view: FedoraDesktopView) {
        val body = view.parent as? ViewGroup ?: return
        closeStart()
        closeSnapLayouts()
        releaseInput()
        fedoraWindowBody = body
        body.removeView(view)
        for (index in 0 until root.childCount) {
            val child = root.getChildAt(index)
            if (child !== cursor) child.visibility = View.INVISIBLE
        }
        root.addView(view, FrameLayout.LayoutParams(-1, -1))
        cursor.bringToFront()
        view.requestFocus()
        windows.forEach { it.syncContentVisibility() }
        onFedoraFullscreen(true)
    }

    private fun leaveFedoraFullscreen() {
        val body = fedoraWindowBody ?: return
        val view = checkNotNull(fedoraView)
        releaseInput()
        fedoraWindowBody = null
        root.removeView(view)
        for (index in 0 until root.childCount) {
            val child = root.getChildAt(index)
            if (child !== cursor) child.visibility = View.VISIBLE
        }
        body.addView(view, LinearLayout.LayoutParams(-1, 0, 1f))
        windows.forEach { it.syncContentVisibility() }
        view.requestFocus()
        onFedoraFullscreen(false)
    }

    private fun openFedoraSetup() {
        windows.firstOrNull { it.title == "Fedora setup" }?.let { it.restore(); return }
        val setup = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(12), dp(16), dp(12))
        }
        val status = TextView(context).apply {
            setTextColor(Color.WHITE)
            text = when {
                !fedora.supported -> "This build does not include the ARM64 Fedora runtime."
                fedora.status.value.hasData && !fedora.status.value.installed ->
                    "The saved Fedora environment is incomplete. Manage it from Desktop settings."
                else -> "Install Fedora’s full Xfce desktop environment. Keep at least 6 GB free. Existing Fedora files are retained."
            }
        }
        setup.addView(status)
        var progress: Job? = null
        if (fedora.supported && (fedora.status.value.installed || !fedora.status.value.hasData)) {
            fun openPrepared() {
                val window = windows.firstOrNull { it.content === setup } ?: return
                window.restore()
                window.close()
                openFedora()
            }
            val install = button("Install and open") { }
            val stop = button("Stop setup") { fedora.stop() }.apply { visibility = View.GONE }
            install.setOnClickListener {
                if (fedora.status.value.graphicsInstalled) {
                    openPrepared()
                    return@setOnClickListener
                }
                if (!fedora.prepareDesktop { failure ->
                        if (released || windows.none { it.content === setup }) return@prepareDesktop
                        progress?.cancel()
                        stop.visibility = View.GONE
                        install.isEnabled = true
                        status.text = failure ?: if (fedora.status.value.graphicsInstalled) {
                            "Fedora is ready."
                        } else {
                            "Fedora setup was stopped."
                        }
                        if (fedora.status.value.graphicsInstalled) {
                            install.text = "Open Fedora"
                            if (setup.isShown && workspaceVisible) openPrepared()
                        }
                    }) {
                    status.text = "Fedora is busy. Finish its current operation and try again."
                    return@setOnClickListener
                }
                install.isEnabled = false
                stop.visibility = View.VISIBLE
                progress = CoroutineScope(Dispatchers.Main.immediate).launch {
                    fedora.status.collect { update ->
                        if (update.operation == FedoraEnvironment.SETUP_OPERATION) {
                            val latest = update.output.trimEnd().lineSequence().lastOrNull().orEmpty().takeLast(240)
                            status.text = "Preparing Fedora…\n$latest"
                        }
                    }
                }
            }
            setup.addView(install)
            setup.addView(stop)
        }
        openWindow("Fedora setup", setup) { progress?.cancel() }
    }

    private fun stopFedoraView() {
        val view = fedoraView ?: return
        leaveFedoraFullscreen()
        fedoraView = null
        view.close()
        fedora.stopGraphics(view)
    }

    fun openNotes() {
        if (!::root.isInitialized || released) return
        windows.firstOrNull { it.title == "Notes" }?.let { it.restore(); return }
        if (windows.size >= 6) { onError("Close a window before opening Notes"); return }
        val prefs = context.getSharedPreferences("mirror_desktop", 0)
        val field = EditText(context).apply {
            gravity = Gravity.TOP; setTextColor(Color.WHITE); textSize = 18f
            setPadding(dp(18), dp(18), dp(18), dp(18)); hint = "A private desktop scratchpad…"
            setHintTextColor(0xFF9CAAC0.toInt()); setText(prefs.getString("scratchpad", ""))
        }
        // The phone and DeX can have separate tasks open on the same scratchpad.
        // Publish each edit in memory immediately; SharedPreferences queues disk writes.
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { store, key ->
            if (key == "scratchpad") {
                val latest = store.getString(key, "").orEmpty()
                if (field.text.toString() != latest) {
                    val caret = field.selectionEnd.coerceIn(0, latest.length)
                    field.setText(latest)
                    field.setSelection(caret)
                }
            }
        }
        field.filters = arrayOf(android.text.InputFilter.LengthFilter(100000))
        prefs.registerOnSharedPreferenceChangeListener(listener)
        field.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) { }
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                val value = s.toString()
                if (prefs.getString("scratchpad", "") != value) prefs.edit().putString("scratchpad", value).apply()
            }
            override fun afterTextChanged(s: Editable?) { }
        })
        openWindow("Notes", field) {
            prefs.unregisterOnSharedPreferenceChangeListener(listener)
        }
    }

    private fun loadApps(onLoaded: (List<LauncherEntry>) -> Unit) {
        if (lastScan >= 0 && android.os.SystemClock.elapsedRealtime() - lastScan < 30_000L) {
            onLoaded(appEntries)
            return
        }
        worker.execute {
            val pm = context.packageManager
            val entries = try {
                pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
                    .distinctBy { it.component() }
                    .filter { it.activityInfo.packageName != context.packageName }
                    .map { LauncherEntry(it, runCatching { it.loadLabel(pm).toString() }.getOrDefault(it.activityInfo.packageName), it.component()) }
                    .sortedBy { it.label.lowercase() }
            } catch (_: Exception) {
                root.post { if (!released) onError("Could not load the app launcher. Try again.") }
                return@execute
            }
            root.post {
                if (released) return@post
                lastScan = android.os.SystemClock.elapsedRealtime()
                iconCache.evictAll()
                appEntries = entries
                onLoaded(entries)
            }
        }
    }

    private fun ResolveInfo.component() = ComponentName(activityInfo.packageName, activityInfo.name)

    private fun refreshPins() {
        pins.removeAllViews()
        pinnedComponents.forEach { component ->
            val app = appEntries.firstOrNull { it.component == component } ?: return@forEach
            pins.addView(button(app.label) { launchApp(component) }.apply {
                maxLines = 1
                maxWidth = dp(116)
                ellipsize = android.text.TextUtils.TruncateAt.END
                setOnLongClickListener { togglePin(component); true }
            })
        }
    }

    private fun togglePin(component: ComponentName) {
        val updated = pinnedComponents.toMutableList()
        if (!updated.remove(component)) {
            updated.retainAll(appEntries.map { it.component }.toSet())
            if (updated.size >= 6) { onError("Unpin an app before pinning another (limit: 6)"); return }
            updated.add(component)
        }
        desktopPreferences.edit().putString("start_pins", updated.joinToString("|") { it.flattenToShortString() }).apply()
        refreshPins()
    }

    private fun closeStart() {
        startMenu?.let(root::removeView)
        startMenu = null
    }

    fun showApps() {
        if (!::root.isInitialized || released || yieldedToApp) return
        leaveFedoraFullscreen()
        closeSnapLayouts()
        if (startMenu != null) { closeStart(); return }
        val backdrop = FrameLayout(context).apply { setOnClickListener { closeStart() } }
        val menu = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(12), dp(16), dp(12))
            background = panel()
            elevation = dp(18).toFloat()
            isClickable = true
        }
        val shortcuts = LinearLayout(context).apply {
            addView(button("Fedora") { closeStart(); openFedora() })
            addView(button("Web") { closeStart(); openBrowser() })
            addView(button("Scratchpad") { closeStart(); openNotes() })
        }
        val search = EditText(context).apply {
            hint = "Search installed apps"
            setTextColor(Color.WHITE)
            setHintTextColor(Color.LTGRAY)
            setSingleLine()
        }
        val grid = GridView(context).apply {
            numColumns = GridView.AUTO_FIT
            columnWidth = dp(100)
            verticalSpacing = dp(6)
        }
        val heading = TextView(context).apply { setTextColor(Color.LTGRAY); text = "Loading apps…" }
        menu.addView(shortcuts)
        onBrowserSharing?.let { share ->
            menu.addView(button("Wireless browser sharing") { closeStart(); share() })
        }
        val apps = button("Installed Android apps") { }
        menu.addView(apps)
        menu.addView(search, LinearLayout.LayoutParams(-1, dp(48)))
        menu.addView(heading)
        menu.addView(grid, LinearLayout.LayoutParams(-1, 0, 1f))
        val appList = listOf(search, heading, grid)
        appList.forEach { it.visibility = View.GONE }
        apps.setOnClickListener {
            val expand = grid.visibility == View.GONE
            appList.forEach { it.visibility = if (expand) View.VISIBLE else View.GONE }
            apps.text = if (expand) "Hide Android apps" else "Installed Android apps"
            menu.layoutParams = menu.layoutParams.apply {
                height = if (expand) minOf(dp(450), workspace.height.coerceAtLeast(1)) else -2
            }
        }
        backdrop.addView(menu, FrameLayout.LayoutParams(
            dp(560).coerceAtMost((root.width - dp(16)).coerceAtLeast(1)),
            -2,
            Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL,
        ).apply { bottomMargin = dp(8) })
        root.addView(backdrop, FrameLayout.LayoutParams(-1, -1).apply { bottomMargin = dp(58) })
        startMenu = backdrop
        cursor.bringToFront()

        val pm = context.packageManager
        var filtered = emptyList<LauncherEntry>()
        val adapter = object : BaseAdapter() {
                override fun getCount() = filtered.size
                override fun getItem(position: Int) = filtered[position]
                override fun getItemId(position: Int) = position.toLong()
                override fun getView(position: Int, recycled: View?, parent: ViewGroup?): View {
                    val (app, label, component) = getItem(position)
                    return ((recycled as? TextView) ?: TextView(context)).apply {
                        text = label; textSize = 13f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
                        setPadding(dp(8), dp(10), dp(8), dp(10)); maxLines = 2
                        val cell = this
                        cell.tag = component
                        fun bind(icon: android.graphics.drawable.Drawable?) {
                            icon?.setBounds(0, 0, dp(32), dp(32))
                            cell.setCompoundDrawables(null, icon, null, null)
                        }
                        val cached = iconCache.get(component)
                        bind(cached?.newDrawable(resources))
                        if (cached == null && !released) worker.execute {
                            val icon = runCatching { app.loadIcon(pm) }.getOrNull() ?: return@execute
                            root.post {
                                if (released || startMenu !== backdrop) return@post
                                icon.constantState?.let { iconCache.put(component, it) }
                                if (cell.tag == component) bind(icon)
                            }
                        }
                        setOnClickListener { launchApp(component) }
                        setOnLongClickListener {
                            togglePin(component)
                            true
                        }
                    }
                }
        }
        grid.adapter = adapter
        fun showResults(entries: List<LauncherEntry>) {
            val query = search.text.toString().trim()
            filtered = if (query.isEmpty()) entries else entries.filter {
                it.label.contains(query, ignoreCase = true) || it.component.packageName.contains(query, ignoreCase = true)
            }.sortedByDescending { it.label.startsWith(query, ignoreCase = true) }
            heading.text = if (filtered.isEmpty()) "No apps found" else "${filtered.size} apps · Hold to pin or unpin"
            adapter.notifyDataSetChanged()
            grid.setSelection(0)
        }
        search.imeOptions = android.view.inputmethod.EditorInfo.IME_ACTION_SEARCH
        search.setOnEditorActionListener { _, action, event ->
            if (action == android.view.inputmethod.EditorInfo.IME_ACTION_SEARCH ||
                (event?.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_DOWN)) {
                filtered.firstOrNull()?.let { launchApp(it.component) }
                true
            } else false
        }
        search.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = showResults(appEntries)
            override fun afterTextChanged(s: Editable?) {}
        })
        if (appEntries.isNotEmpty()) showResults(appEntries)
        loadApps { entries ->
            refreshPins()
            if (startMenu === backdrop) showResults(entries)
        }
    }

    private fun launchApp(component: ComponentName) {
        closeStart()
        launchIntent(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER).setComponent(component))
    }

    private fun launchIntent(intent: Intent) {
        try {
            // Reuse Android's normal task when possible instead of creating a
            // fresh task on every click. Apps still control their own instances.
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val activityManager = context.getSystemService(ActivityManager::class.java)
            val targetId = root.display?.displayId ?: display.displayId
            if (activityManager == null || !activityManager.isActivityStartAllowedOnDisplay(context, targetId, intent)) {
                onError("Android does not allow this app on the selected display"); return
            }
            context.startActivity(intent, ActivityOptions.makeBasic().apply { launchDisplayId = targetId }.toBundle())
            // Android owns the launched task. Yield the external presentation,
            // preserving its desktops for Return to Desktop.
            onExternalAppOpened?.let { yield ->
                cancelDrag()
                yieldedToApp = true
                setForeground(false)
                yield()
            }
        } catch (error: Exception) { onError(error.message ?: "The app could not open on this display") }
    }

    fun showWorkspace() {
        leaveFedoraFullscreen()
        if (released || !yieldedToApp) return
        try {
            onWorkspaceRequested?.invoke()
            yieldedToApp = false
            setForeground(true)
        } catch (error: Exception) {
            onError(error.message ?: "The desktop could not return to this display")
        }
    }

    fun handleKey(event: KeyEvent): Boolean {
        if (!::root.isInitialized || released) return false
        if (fedoraWindowBody != null) {
            if (event.isCtrlPressed && event.isAltPressed && event.keyCode == KeyEvent.KEYCODE_F11) {
                if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) leaveFedoraFullscreen()
                return true
            }
            return false
        }
        if (event.action == KeyEvent.ACTION_DOWN && event.keyCode == KeyEvent.KEYCODE_ESCAPE &&
            (startMenu != null || snapOverlay != null)) {
            closeStart()
            closeSnapLayouts()
            return true
        }
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0 &&
            event.keyCode == KeyEvent.KEYCODE_TAB && event.isAltPressed) {
            val step = if (event.isShiftPressed) -1 else 1
            if (event.isCtrlPressed) {
                val current = desktops.indexOf(currentDesktop)
                selectDesktop(desktops[(current + step).mod(desktops.size)])
                return true
            }
            // Guest programs keep their normal shortcuts.
            if (root.findFocus() !is FedoraDesktopView) return cycleWindows(event.isShiftPressed)
        }
        return false
    }

    private fun cycleWindows(backwards: Boolean): Boolean {
        val currentWindows = windows.filter { it.desktop === currentDesktop }
        if (currentWindows.isEmpty()) return false
        val active = currentWindows.indexOf(activeWindow)
        val next = if (active < 0) 0 else (active + if (backwards) -1 else 1).mod(currentWindows.size)
        currentWindows[next].restore()
        return true
    }

    fun movePointer(dx: Float, dy: Float) {
        if (!acceptsPointer() || !dx.isFinite() || !dy.isFinite()) return
        pointerX += dx
        pointerY += dy
        cursor.visibility = View.VISIBLE
        clampPointer()
        if (dragging) dispatchPointer(MotionEvent.ACTION_MOVE)
        else dispatchPointer(MotionEvent.ACTION_HOVER_MOVE)
    }

    private fun acceptsPointer() = ::cursor.isInitialized && workspaceVisible && !released && !yieldedToApp

    private fun updateHardwarePointer(event: MotionEvent) {
        if (!acceptsPointer()) return
        if (!event.isFromSource(InputDevice.SOURCE_MOUSE)) {
            if (event.actionMasked == MotionEvent.ACTION_DOWN) cursor.visibility = View.INVISIBLE
            return
        }
        if (event.actionMasked == MotionEvent.ACTION_HOVER_EXIT) {
            cursor.visibility = View.INVISIBLE
            return
        }
        pointerX = event.x
        pointerY = event.y
        cursor.visibility = View.VISIBLE
        clampPointer()
    }

    private fun clampPointer() {
        if (!::cursor.isInitialized) return
        pointerX = pointerX.coerceIn(0f, (root.width - 1).coerceAtLeast(0).toFloat())
        pointerY = pointerY.coerceIn(0f, (root.height - 1).coerceAtLeast(0).toFloat())
        updatePointer()
    }

    private fun updatePointer() {
        cursor.translationX = pointerX - dp(1)
        cursor.translationY = pointerY - dp(1)
        if (root.indexOfChild(cursor) != root.childCount - 1) cursor.bringToFront()
    }

    fun click(secondary: Boolean = false) {
        if (!acceptsPointer()) return
        if (dragging) { setDragging(false); return }
        val button = if (secondary) MotionEvent.BUTTON_SECONDARY else MotionEvent.BUTTON_PRIMARY
        dispatchPointer(MotionEvent.ACTION_DOWN, button)
        dispatchPointer(MotionEvent.ACTION_UP, 0)
        updatePointer()
    }

    private fun dispatchPointer(action: Int, buttons: Int = if (dragging) MotionEvent.BUTTON_PRIMARY else 0,
        scroll: Float = 0f) {
        val now = SystemClock.uptimeMillis()
        if (action == MotionEvent.ACTION_DOWN) pointerDownAt = now
        root.getLocationOnScreen(rootLocation)
        val coordinates = MotionEvent.PointerCoords().apply {
            x = pointerX + rootLocation[0]
            y = pointerY + rootLocation[1]
            setAxisValue(MotionEvent.AXIS_VSCROLL, scroll)
        }
        val properties = MotionEvent.PointerProperties().apply {
            id = 0
            toolType = MotionEvent.TOOL_TYPE_MOUSE
        }
        val generic = action == MotionEvent.ACTION_HOVER_MOVE || action == MotionEvent.ACTION_SCROLL ||
            action == MotionEvent.ACTION_BUTTON_PRESS || action == MotionEvent.ACTION_BUTTON_RELEASE
        val event = MotionEvent.obtain(if (generic) now else pointerDownAt, now, action, 1,
            arrayOf(properties), arrayOf(coordinates), 0, buttons, 1f, 1f, 0, 0, InputDevice.SOURCE_MOUSE, 0)
        event.offsetLocation(-rootLocation[0].toFloat(), -rootLocation[1].toFloat())
        try {
            if (generic) root.dispatchGenericMotionEvent(event) else root.dispatchTouchEvent(event)
        } finally {
            event.recycle()
        }
    }

    fun setDragging(enabled: Boolean) {
        if (!acceptsPointer() || enabled == dragging) return
        dragging = enabled
        dispatchPointer(if (enabled) MotionEvent.ACTION_DOWN else MotionEvent.ACTION_UP)
    }

    fun cancelDrag() {
        if (phoneMouseButtons != 0) {
            phoneMouseButtons = 0
            dispatchPointer(MotionEvent.ACTION_CANCEL, 0)
        }
        if (!dragging) return
        dragging = false
        dispatchPointer(MotionEvent.ACTION_CANCEL)
    }

    /** Relative mouse events captured by the foreground phone controls only. */
    fun capturedMouse(event: MotionEvent) {
        if (!acceptsPointer()) return
        if (event.actionMasked == MotionEvent.ACTION_CANCEL) { cancelDrag(); return }
        if (event.actionMasked == MotionEvent.ACTION_MOVE || event.actionMasked == MotionEvent.ACTION_HOVER_MOVE) {
            pointerX += event.x
            pointerY += event.y
            cursor.visibility = View.VISIBLE
            clampPointer()
        }
        val buttons = event.buttonState and (MotionEvent.BUTTON_PRIMARY or MotionEvent.BUTTON_SECONDARY or MotionEvent.BUTTON_TERTIARY)
        val old = phoneMouseButtons
        phoneMouseButtons = buttons
        when {
            old == 0 && buttons != 0 -> dispatchPointer(MotionEvent.ACTION_DOWN, buttons)
            old != 0 && buttons == 0 -> dispatchPointer(MotionEvent.ACTION_UP, 0)
            event.actionMasked == MotionEvent.ACTION_SCROLL -> dispatchPointer(MotionEvent.ACTION_SCROLL, buttons, event.getAxisValue(MotionEvent.AXIS_VSCROLL))
            old != buttons -> dispatchPointer(if (old and buttons == old) MotionEvent.ACTION_BUTTON_PRESS else MotionEvent.ACTION_BUTTON_RELEASE, buttons)
            event.actionMasked == MotionEvent.ACTION_MOVE || event.actionMasked == MotionEvent.ACTION_HOVER_MOVE ->
                dispatchPointer(if (buttons == 0) MotionEvent.ACTION_HOVER_MOVE else MotionEvent.ACTION_MOVE, buttons)
        }
    }

    fun scroll(amount: Float) {
        if (!acceptsPointer() || !amount.isFinite() || amount == 0f) return
        dispatchPointer(MotionEvent.ACTION_SCROLL, scroll = amount)
    }
    fun type(text: String) {
        if (!::root.isInitialized || released || yieldedToApp) return
        val focused = root.findFocus()
        if (text == "\n" && focused is EditText && focused.maxLines == 1) focused.onEditorAction(EditorInfo.IME_ACTION_GO)
        else focused?.onCreateInputConnection(EditorInfo())?.commitText(text.take(16384), 1)
    }
    fun backspace() {
        if (!::root.isInitialized || released || yieldedToApp) return
        val linux = root.findFocus() as? FedoraDesktopView
        if (linux != null) {
            linux.onCreateInputConnection(EditorInfo()).deleteSurroundingText(1, 0)
            return
        }
        val input = root.findFocus()?.onCreateInputConnection(EditorInfo()) ?: return
        val selected = input.getSelectedText(0)
        if (!selected.isNullOrEmpty()) {
            input.commitText("", 1)
            return
        }
        val before = input.getTextBeforeCursor(256, 0)?.toString().orEmpty()
        if (before.isEmpty()) return
        val iterator = android.icu.text.BreakIterator.getCharacterInstance()
        iterator.setText(before)
        val start = iterator.preceding(before.length)
        if (start != android.icu.text.BreakIterator.DONE) {
            input.deleteSurroundingText(before.length - start, 0)
        }
    }
    fun releaseInput() {
        cancelDrag()
        fedoraView?.releaseInput()
    }

    fun setForeground(active: Boolean) {
        if (released || !::root.isInitialized || active == workspaceVisible) return
        if (!active) releaseInput()
        workspaceVisible = active
        windows.forEach { it.syncContentVisibility() }
    }

    fun releaseWorkspace() {
        if (released) return
        cancelDrag()
        released = true
        closeStart()
        closeSnapLayouts()
        windows.toList().forEach { it.close() }
        stopFedoraView()
        worker.shutdownNow()
    }
}
