package com.colibry.pdf.pdfbox

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.GestureDetector
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.Surface
import android.view.SurfaceView
import android.view.ViewConfiguration
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.cos.COSDictionary
import com.tom_roush.pdfbox.multipdf.PDFCloneUtility
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.PDPage
import com.tom_roush.pdfbox.pdmodel.PDPageContentStream
import com.tom_roush.pdfbox.pdmodel.PDResources
import com.tom_roush.pdfbox.pdmodel.font.PDFont
import com.tom_roush.pdfbox.pdmodel.font.PDType1Font
import com.tom_roush.pdfbox.pdmodel.font.PDType0Font
import com.tom_roush.pdfbox.pdmodel.common.PDRectangle
import com.tom_roush.pdfbox.pdmodel.graphics.color.PDColor
import com.tom_roush.pdfbox.pdmodel.graphics.color.PDDeviceRGB
import com.tom_roush.pdfbox.pdmodel.interactive.annotation.PDAnnotationText
import com.tom_roush.pdfbox.pdmodel.interactive.annotation.PDAnnotationTextMarkup
import com.tom_roush.pdfbox.pdmodel.interactive.annotation.PDAnnotationMarkup
import com.tom_roush.pdfbox.pdmodel.interactive.annotation.PDAnnotation
import com.tom_roush.pdfbox.pdmodel.interactive.form.PDCheckBox
import com.tom_roush.pdfbox.pdmodel.interactive.form.PDChoice
import com.tom_roush.pdfbox.pdmodel.interactive.form.PDSignatureField
import com.tom_roush.pdfbox.pdmodel.interactive.form.PDTerminalField
import com.tom_roush.pdfbox.pdmodel.interactive.documentnavigation.outline.PDOutlineItem
import com.tom_roush.pdfbox.rendering.ImageType
import com.tom_roush.pdfbox.rendering.PDFRenderer
import com.tom_roush.pdfbox.text.PDFTextStripper
import com.tom_roush.pdfbox.text.TextPosition
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.concurrent.Executors
import java.util.concurrent.PriorityBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/// Platform view backed by Apache PDFBox.
///
/// Pages are rendered off the UI thread and fitted to the SurfaceView. The
/// document remains local to the device; content:// URIs from Android's
/// document provider are read through ContentResolver instead of being treated
/// as ordinary filesystem paths.
class PdfPlatformView(
    context: Context,
    viewId: Int,
    messenger: BinaryMessenger,
) : PlatformView, MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "PdfPlatformView"
        private const val DEFAULT_DPI = 150
        private const val MIN_ZOOM = 0.5f
        private const val MAX_ZOOM = 4.0f
        private const val MAX_RENDER_DIMENSION = 4096f
        private const val MAX_RENDER_PIXELS = 8_000_000L
        private const val MAX_DOCUMENT_BYTES = 128L * 1024L * 1024L
        private const val MAX_ANNOTATION_TEXT = 10_000
        private const val SWIPE_DISTANCE_DP = 64f
        private const val SWIPE_VELOCITY_DP_PER_SECOND = 800f
        private const val SWIPE_HORIZONTAL_RATIO = 1.5f
    }

    private val appContext = context.applicationContext
    private val surfaceView: SurfaceView
    private val density = context.resources.displayMetrics.density
    private val swipeMinDistance = max(
        SWIPE_DISTANCE_DP * density,
        ViewConfiguration.get(context).scaledTouchSlop * 8f,
    )
    private val swipeMinVelocity = max(
        SWIPE_VELOCITY_DP_PER_SECOND * density,
        ViewConfiguration.get(context).scaledMinimumFlingVelocity.toFloat(),
    )
    private val channel: MethodChannel
    private class PdfWork(
        val preview: Boolean,
        val order: Long,
        val action: Runnable,
    ) : Runnable, Comparable<PdfWork> {
        override fun run() = action.run()
        override fun compareTo(other: PdfWork): Int {
            val priority = preview.compareTo(other.preview)
            return if (priority == 0) order.compareTo(other.order) else priority
        }
    }

    private val renderExecutor = ThreadPoolExecutor(
        1, 1, 0L, TimeUnit.MILLISECONDS, PriorityBlockingQueue<Runnable>(),
    )
    private val workOrder = AtomicLong()
    private val pendingPreviews = AtomicInteger()
    private fun enqueuePdfWork(preview: Boolean = false, action: Runnable) {
        renderExecutor.execute(PdfWork(preview, workOrder.getAndIncrement(), action))
    }
    private val searchExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val documentLock = Any()
    private lateinit var scaleGestureDetector: ScaleGestureDetector
    private lateinit var gestureDetector: GestureDetector

    @Volatile
    private var surface: Surface? = null
    private var document: PDDocument? = null
    private var renderer: PDFRenderer? = null
    @Volatile
    private var pageCount = 0
    @Volatile
    private var currentPage = 0
    @Volatile
    private var zoom = 1.0f
    @Volatile
    private var panX = 0f
    @Volatile
    private var panY = 0f
    private var dpi = DEFAULT_DPI
    private var documentPath: String? = null
    @Volatile private var documentGeneration = 0
    private var renderRequestGeneration = 0
    private val disposed = AtomicBoolean(false)
    private val redrawQueued = AtomicBoolean(false)
    @Volatile
    private var surfaceReady = false

    // The last raster is reused for panning and live pinch feedback. It is
    // replaced only after a page/quality render succeeds.
    private var renderedBitmap: Bitmap? = null
    private var renderedPage = -1
    private var renderedDocumentGeneration = -1
    private var scaleGestureChanged = false

    private var searchQuery: String? = null
    private val searchMatches: MutableList<SearchMatch> = mutableListOf()
    private var currentMatchIndex = -1
    private val searchRequestGeneration = AtomicInteger(0)
    private val pageText = object : android.util.LruCache<Int, String>(2 * 1024 * 1024) {
        override fun sizeOf(key: Int, value: String) = 64 + value.length * 2
    }
    private data class Edit(val undo: () -> Unit, val redo: () -> Unit)
    private val undoEdits = java.util.ArrayDeque<Edit>()
    private val redoEdits = java.util.ArrayDeque<Edit>()
    private fun rememberEdit(undo: () -> Unit, redo: () -> Unit) {
        redoEdits.clear()
        undoEdits.addLast(Edit(undo, redo))
        while (undoEdits.size > 30) undoEdits.removeFirst()
    }
    private fun insertPage(doc: PDDocument, index: Int, page: PDPage) {
        if (index >= doc.numberOfPages) doc.addPage(page) else doc.pages.insertBefore(page, doc.getPage(index))
    }
    private fun removeAnnotation(page: PDPage, annotation: PDAnnotation) {
        val annotations = page.annotations
        val index = annotations.indexOfFirst { it.cosObject === annotation.cosObject }
        if (index >= 0) annotations.removeAt(index)
    }
    private val highlightGeometry = java.util.LinkedHashMap<String, FloatArray>()

    /** Reading-order glyph coordinates, normalized for the page's rotation. */
    private fun matchingQuads(pageIndex: Int, query: String): FloatArray {
        val needle = query.filterNot { it.isWhitespace() }.lowercase().take(512)
        if (needle.isBlank()) return floatArrayOf()
        val key = "$documentGeneration:$pageIndex:$needle"
        highlightGeometry[key]?.let { return it }
        val doc = document ?: return floatArrayOf()
        val page = doc.getPage(pageIndex)
        val glyphs = mutableListOf<TextPosition>()
        val text = StringBuilder()
        val stripper = object : PDFTextStripper() {
            override fun writeString(value: String, positions: MutableList<TextPosition>) {
                for (position in positions) {
                    for (character in position.unicode.orEmpty().lowercase()) {
                        if (!character.isWhitespace() && text.length < 200000) { text.append(character); glyphs.add(position) }
                    }
                }
            }
        }
        stripper.sortByPosition = true; stripper.startPage = pageIndex + 1; stripper.endPage = pageIndex + 1
        stripper.getText(doc)
        val box = page.cropBox
        val rotation = (page.rotation % 360 + 360) % 360
        val width = if (rotation % 180 == 0) box.width else box.height
        val height = if (rotation % 180 == 0) box.height else box.width
        fun point(x: Float, y: Float): Pair<Float, Float> {
            val u = x / width; val v = y / height
            val normalized = when (rotation) {
                90 -> v to u
                180 -> (1f - u) to v
                270 -> (1f - v) to (1f - u)
                else -> u to (1f - v)
            }
            return (box.lowerLeftX + normalized.first * box.width) to (box.lowerLeftY + normalized.second * box.height)
        }
        val quads = mutableListOf<Float>()
        var start = text.indexOf(needle, 0, ignoreCase = true)
        while (start >= 0 && quads.size < 16000) {
            for (glyph in glyphs.subList(start, (start + needle.length).coerceAtMost(glyphs.size))) {
                val left = glyph.x; val bottom = glyph.y
                val right = left + glyph.width; val top = bottom - glyph.height
                for ((x, y) in listOf(point(left, top), point(right, top), point(left, bottom), point(right, bottom))) {
                    quads.add(x); quads.add(y)
                }
                if (quads.size >= 16000) break
            }
            start = text.indexOf(needle, start + needle.length, ignoreCase = true)
        }
        val result = quads.toFloatArray()
        highlightGeometry[key] = result
        while (highlightGeometry.size > 8) highlightGeometry.remove(highlightGeometry.keys.first())
        return result
    }
    private fun highlight(quads: FloatArray): PDAnnotationTextMarkup {
        require(quads.isNotEmpty()) { "The selected text was not found on this page" }
        val xs = quads.filterIndexed { index, _ -> index % 2 == 0 }
        val ys = quads.filterIndexed { index, _ -> index % 2 == 1 }
        return PDAnnotationTextMarkup(PDAnnotationTextMarkup.SUB_TYPE_HIGHLIGHT).apply {
            quadPoints = quads
            rectangle = PDRectangle(xs.min(), ys.min(), xs.max() - xs.min(), ys.max() - ys.min())
            color = PDColor(floatArrayOf(1f, .83f, .15f), PDDeviceRGB.INSTANCE)
            constantOpacity = .4f
            constructAppearances(document)
        }
    }

    init {
        try {
            PDFBoxResourceLoader.init(context)
        } catch (t: Throwable) {
            Log.w(TAG, "PDFBoxResourceLoader.init failed: ${t.message}")
        }

        surfaceView = SurfaceView(context)
        scaleGestureDetector = ScaleGestureDetector(
            context,
            object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
                override fun onScaleBegin(detector: ScaleGestureDetector): Boolean {
                    scaleGestureChanged = false
                    return true
                }

                override fun onScale(detector: ScaleGestureDetector): Boolean {
                    updateZoomFromGesture(detector)
                    return true
                }

                override fun onScaleEnd(detector: ScaleGestureDetector) {
                    if (scaleGestureChanged) {
                        scaleGestureChanged = false
                        enqueueGestureRender()
                    }
                }
            },
        )
        gestureDetector = GestureDetector(
            context,
            object : GestureDetector.SimpleOnGestureListener() {
                override fun onDown(event: MotionEvent): Boolean = true

                override fun onScroll(
                    firstDown: MotionEvent?,
                    current: MotionEvent,
                    distanceX: Float,
                    distanceY: Float,
                ): Boolean {
                    if (!scaleGestureDetector.isInProgress && zoom > 1.01f) {
                        panX -= distanceX
                        panY -= distanceY
                        requestCachedRedraw()
                    }
                    return true
                }

                override fun onFling(
                    firstDown: MotionEvent?,
                    current: MotionEvent,
                    velocityX: Float,
                    velocityY: Float,
                ): Boolean {
                    if (firstDown == null || scaleGestureDetector.isInProgress) {
                        return true
                    }
                    if (abs(zoom - 1.0f) > 0.01f) return true

                    val distanceX = current.x - firstDown.x
                    val distanceY = current.y - firstDown.y
                    if (abs(distanceX) < swipeMinDistance ||
                        abs(velocityX) < swipeMinVelocity ||
                        distanceX * velocityX <= 0f ||
                        abs(distanceX) < abs(distanceY) * SWIPE_HORIZONTAL_RATIO ||
                        abs(velocityX) < abs(velocityY) * SWIPE_HORIZONTAL_RATIO
                    ) {
                        return true
                    }

                    // A left fling advances and a right fling goes back. The
                    // page operation is queued so buttons, search, and swipes
                    // all use the same serialized boundary check.
                    enqueuePageChange(if (distanceX < 0f) 1 else -1)
                    return true
                }

                override fun onDoubleTap(event: MotionEvent): Boolean {
                    toggleZoomAt(event.x, event.y)
                    return true
                }

                override fun onLongPress(event: MotionEvent) {
                    invokeChannel(
                        "onTextSelectionRequested",
                        mapOf("page" to currentPage),
                    )
                }
            },
        )
        surfaceView.setOnTouchListener { _, event ->
            scaleGestureDetector.onTouchEvent(event)
            gestureDetector.onTouchEvent(event)
            true
        }
        surfaceView.holder.addCallback(object : android.view.SurfaceHolder.Callback {
            override fun surfaceCreated(holder: android.view.SurfaceHolder) {
                surface = holder.surface
                surfaceReady = true
                if (!disposed.get() && pageCount > 0) {
                    try { enqueuePdfWork { renderCurrentPage() } } catch (_: RejectedExecutionException) {}
                }
            }

            override fun surfaceChanged(
                holder: android.view.SurfaceHolder,
                format: Int,
                width: Int,
                height: Int,
            ) {
                requestCachedRedraw()
            }

            override fun surfaceDestroyed(holder: android.view.SurfaceHolder) {
                surfaceReady = false
                surface = null
            }
        })

        channel = MethodChannel(messenger, "zenith/pdf/view/$viewId")
        channel.setMethodCallHandler(this)
    }

    override fun getView(): SurfaceView = surfaceView

    override fun dispose() {
        if (!disposed.compareAndSet(false, true)) return
        channel.setMethodCallHandler(null)
        searchRequestGeneration.incrementAndGet()
        searchExecutor.shutdownNow()
        surfaceReady = false
        surface = null
        // Never wait on rasterization/search from Android's UI thread.
        enqueuePdfWork { closeDocument() }
        renderExecutor.shutdown()
    }
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed.get()) {
            result.error("DISPOSED", "view is disposed", null)
            return
        }

        when (call.method) {
            "loadUri" -> {
                val uri = call.argument<String>("uri")
                if (uri.isNullOrEmpty()) {
                    result.error("BAD_URI", "uri is null or empty", null)
                    return
                }
                runOnPdfThread(result, "LOAD_FAILED", "Could not open PDF URI") {
                    loadDocument(uri)
                    null
                }
            }
            "loadPath" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("BAD_PATH", "path is null or empty", null)
                    return
                }
                runOnPdfThread(result, "LOAD_FAILED", "Could not open PDF") {
                    loadDocument(path)
                    null
                }
            }

            "loadBytes" -> {
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes == null || bytes.isEmpty()) {
                    result.error("BAD_BYTES", "bytes is null or empty", null)
                    return
                }
                if (bytes.size.toLong() > MAX_DOCUMENT_BYTES) {
                    result.error("DOCUMENT_TOO_LARGE", "PDF exceeds the 128 MB limit", null)
                    return
                }
                runOnPdfThread(result, "LOAD_FAILED", "Could not open PDF") {
                    loadDocument(PDDocument.load(bytes), null)
                    null
                }
            }

            "pageText" -> {
                runOnPdfThread(result, "TEXT_FAILED", "Could not extract page text") {
                    val page = call.argument<Int>("page") ?: currentPage
                    val doc = document ?: throw IllegalStateException("No PDF is open")
                    if (page < 0 || page >= pageCount) {
                        throw IllegalArgumentException("page out of range: $page")
                    }
                    val stripper = PDFTextStripper()
                    stripper.setSortByPosition(true)
                    stripper.setStartPage(page + 1)
                    stripper.setEndPage(page + 1)
                    stripper.getText(doc).trim()
                }
            }

            "renderThumbnail" -> {
                val revision = documentGeneration
                runOnPdfThread(result, "THUMBNAIL_FAILED", "Could not render page preview", preview = true) {
                    if (revision != documentGeneration) return@runOnPdfThread null
                    val page = call.argument<Int>("page") ?: currentPage
                    val maxDimension = (call.argument<Int>("maxDimension") ?: 160)
                        .coerceIn(80, 320)
                    renderThumbnail(page, maxDimension)
                }
            }
            "close" -> {
                runOnPdfThread(result, "CLOSE_FAILED", "Could not close PDF") {
                    closeDocument()
                    invokeChannel("onDocumentClosed", null)
                    null
                }
            }

            "gotoPage" -> {
                runOnPdfThread(result, "BAD_PAGE", "Could not change page") {
                    val page = call.argument<Int>("page") ?: 0
                    if (page < 0 || page >= pageCount) {
                        throw IllegalArgumentException("page out of range: $page")
                    }
                    val changed = currentPage != page
                    currentPage = page
                    panX = 0f
                    panY = 0f
                    if (changed) renderCurrentPage() else requestCachedRedraw()
                    null
                }
            }
            "nextPage" -> {
                runOnPdfThread(result, "PAGE_FAILED", "Could not go to the next page") {
                    moveToPageByLocked(1)
                    null
                }
            }
            "prevPage" -> {
                runOnPdfThread(result, "PAGE_FAILED", "Could not go to the previous page") {
                    moveToPageByLocked(-1)
                    null
                }
            }
            "resetView" -> {
                runOnPdfThread(result, "VIEW_FAILED", "Could not reset page view") {
                    zoom = 1.0f
                    panX = 0f
                    panY = 0f
                    invokeChannel("onZoomChanged", mapOf("zoom" to zoom.toDouble()))
                    renderCurrentPage()
                    null
                }
            }
            "setZoom" -> {
                runOnPdfThread(result, "ZOOM_FAILED", "Could not change zoom") {
                    val value = (call.argument<Double>("zoom") ?: 1.0).toFloat()
                    zoom = value.coerceIn(MIN_ZOOM, MAX_ZOOM)
                    if (zoom == 1.0f) {
                        panX = 0f
                        panY = 0f
                    }
                    invokeChannel("onZoomChanged", mapOf("zoom" to zoom.toDouble()))
                    renderCurrentPage()
                    null
                }
            }
            "setDpi" -> {
                runOnPdfThread(result, "DPI_FAILED", "Could not change render quality") {
                    val value = call.argument<Int>("dpi") ?: DEFAULT_DPI
                    dpi = value.coerceIn(72, 600)
                    renderCurrentPage()
                    null
                }
            }
            "currentPage" -> runOnPdfThread(result, "PAGE_FAILED", "Could not read current page") { currentPage }
            "pageCount" -> runOnPdfThread(result, "PAGE_FAILED", "Could not read page count") { pageCount }
            "search" -> {
                val query = call.argument<String>("query").orEmpty()
                val requestGeneration = searchRequestGeneration.incrementAndGet()
                runOnSearchThread(result, "SEARCH_FAILED", "Could not search PDF") {
                    if (query.isEmpty()) {
                        synchronized(documentLock) {
                            if (requestGeneration == searchRequestGeneration.get()) clearSearch(false)
                        }
                    } else {
                        performSearch(query, requestGeneration)
                    }
                    null
                }
            }
            "selectMatch" -> {
                val index = call.argument<Int>("index") ?: -1
                val query = call.argument<String>("query")
                runOnPdfThread(result, "NO_MATCHES", "Search results changed") {
                    if (index in searchMatches.indices && query == searchQuery) {
                        currentMatchIndex = index
                        currentPage = searchMatches[index].pageIndex
                        renderCurrentPage()
                        sendMatchChanged()
                    }
                    null
                }
            }
            "nextMatch" -> {
                runOnPdfThread(result, "NO_MATCHES", "No search matches") {
                    if (searchMatches.isEmpty()) {
                        throw IllegalStateException("no search matches")
                    }
                    currentMatchIndex = (currentMatchIndex + 1) % searchMatches.size
                    currentPage = searchMatches[currentMatchIndex].pageIndex
                    renderCurrentPage()
                    sendMatchChanged()
                    null
                }
            }
            "prevMatch" -> {
                runOnPdfThread(result, "NO_MATCHES", "No search matches") {
                    if (searchMatches.isEmpty()) {
                        throw IllegalStateException("no search matches")
                    }
                    currentMatchIndex =
                        (currentMatchIndex - 1 + searchMatches.size) % searchMatches.size
                    currentPage = searchMatches[currentMatchIndex].pageIndex
                    renderCurrentPage()
                    sendMatchChanged()
                    null
                }
            }
            "clearSearch" -> {
                val revision = searchRequestGeneration.incrementAndGet()
                runOnPdfThread(result, "SEARCH_FAILED", "Could not clear search") {
                    if (revision == searchRequestGeneration.get()) clearSearch(false)
                    null
                }
            }
            "saveAs" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("BAD_PATH", "Choose a writable output path", null)
                    return
                }
                runOnPdfThread(result, "SAVE_FAILED", "Could not save PDF") {
                    saveDocument(path)
                    path
                }
            }

            "exportCopy" -> {
                runOnPdfThread(result, "EXPORT_FAILED", "Could not export PDF") {
                    val file = File(
                        appContext.cacheDir,
                        "zenith-pdf-${System.currentTimeMillis()}.pdf",
                    )
                    saveDocument(file)
                    file.absolutePath
                }
            }

            "rotatePage" -> {
                runOnPdfThread(result, "EDIT_FAILED", "Could not rotate page") {
                    val page = call.argument<Int>("page") ?: currentPage
                    val degrees = call.argument<Int>("degrees") ?: 90
                    val pdfPage = document?.getPage(page)
                        ?: throw IllegalArgumentException("page out of range: $page")
                    val previous = pdfPage.rotation
                    val normalized = ((previous + degrees) % 360 + 360) % 360
                    pdfPage.rotation = normalized
                    rememberEdit({ pdfPage.rotation = previous }, { pdfPage.rotation = normalized })
                    currentPage = page
                    notifyDocumentChanged()
                    renderCurrentPage()
                    null
                }
            }
            "deletePage" -> {
                runOnPdfThread(result, "EDIT_FAILED", "Could not delete page") {
                    val page = call.argument<Int>("page") ?: currentPage
                    val doc = document
                        ?: throw IllegalStateException("No PDF is open")
                    if (page < 0 || page >= pageCount || pageCount <= 1) {
                        throw IllegalArgumentException("Cannot delete this page")
                    }
                    val removed = doc.getPage(page)
                    doc.removePage(page)
                    rememberEdit({ insertPage(doc, page, removed) }, { doc.removePage(removed) })
                    pageCount = doc.numberOfPages
                    currentPage = currentPage.coerceAtMost(pageCount - 1)
                    notifyDocumentChanged()
                    renderCurrentPage()
                    null
                }
            }
            "addBlankPage" -> {
                runOnPdfThread(result, "EDIT_FAILED", "Could not add a blank page") {
                    val doc = document
                        ?: throw IllegalStateException("No PDF is open")
                    val blank = PDPage()
                    doc.addPage(blank)
                    rememberEdit({ doc.removePage(blank) }, { doc.addPage(blank) })
                    pageCount = doc.numberOfPages
                    currentPage = pageCount - 1
                    notifyDocumentChanged()
                    renderCurrentPage()
                    null
                }
            }
            "historyState" -> runOnPdfThread(result, "EDIT_FAILED", "Could not read edit history") {
                listOf(mapOf("undo" to undoEdits.size, "redo" to redoEdits.size))
            }
            "undo", "redo" -> runOnPdfThread(result, "EDIT_FAILED", "No edit available") {
                val undo = call.method == "undo"
                val source = if (undo) undoEdits else redoEdits
                val destination = if (undo) redoEdits else undoEdits
                check(!source.isEmpty()) { "No edit available" }
                val edit = source.peekLast()
                if (undo) edit.undo() else edit.redo()
                source.removeLast(); destination.addLast(edit)
                pageCount = document?.numberOfPages ?: 0
                currentPage = currentPage.coerceIn(0, (pageCount - 1).coerceAtLeast(0))
                notifyDocumentChanged(); renderCurrentPage(); null
            }
            "formFields" -> runOnPdfThread(result, "FORM_FAILED", "Could not read form") {
                document?.documentCatalog?.acroForm?.fieldTree?.asSequence()?.filter { it is PDTerminalField }?.take(1000)?.map { field ->
                    mapOf("name" to field.fullyQualifiedName, "value" to field.valueAsString,
                        "readOnly" to (field.isReadOnly || field is PDSignatureField),
                        "type" to field.fieldType,
                        "options" to when (field) {
                            is PDCheckBox -> listOf("Off", field.onValue)
                            is PDChoice -> field.optionsExportValues
                            else -> emptyList<String>()
                        })
                }?.toList() ?: emptyList<Map<String, Any>>()
            }
            "setFormField" -> runOnPdfThread(result, "FORM_FAILED", "Could not fill form field") {
                val doc = document ?: error("No PDF is open")
                check(doc.currentAccessPermission.canFillInForm()) { "This PDF does not permit form filling" }
                val field = doc.documentCatalog.acroForm?.getField(call.argument<String>("name")) ?: error("Field not found")
                check(!field.isReadOnly && field !is PDSignatureField) { "This field cannot be filled" }
                val value = call.argument<String>("value").orEmpty().take(MAX_ANNOTATION_TEXT)
                val previous = field.valueAsString
                field.setValue(value)
                rememberEdit({ field.setValue(previous) }, { field.setValue(value) })
                clearSearch(); notifyDocumentChanged(); renderCurrentPage(); null
            }
            "comments" -> runOnPdfThread(result, "COMMENTS_FAILED", "Could not read comments") {
                val doc = document ?: error("No PDF is open")
                val comments = mutableListOf<Map<String, Any>>()
                for (page in 0 until doc.numberOfPages) {
                    doc.getPage(page).annotations.forEachIndexed { index, annotation ->
                        if (annotation is PDAnnotationMarkup && comments.size < 2000) {
                            comments.add(mapOf("page" to page, "index" to index, "type" to annotation.subtype,
                                "text" to (annotation.contents ?: "")))
                        }
                    }
                    if (comments.size >= 2000) break
                }
                comments
            }
            "deleteComment" -> runOnPdfThread(result, "EDIT_FAILED", "Could not remove annotation") {
                val page = document?.getPage(call.argument<Int>("page") ?: currentPage) ?: error("No PDF is open")
                val index = call.argument<Int>("index") ?: -1
                val annotation = page.annotations.getOrNull(index) ?: error("Annotation not found")
                check(annotation is PDAnnotationMarkup) { "This annotation cannot be removed here" }
                page.annotations.removeAt(index)
                rememberEdit({ page.annotations.add(index.coerceAtMost(page.annotations.size), annotation) }, { removeAnnotation(page, annotation) })
                clearSearch(); notifyDocumentChanged(); renderCurrentPage(); null
            }
            "movePage" -> runOnPdfThread(result, "EDIT_FAILED", "Could not reorder page") {
                val doc = document ?: error("No PDF is open")
                val from = call.argument<Int>("from") ?: currentPage
                val to = call.argument<Int>("to") ?: from
                require(from in 0 until pageCount && to in 0 until pageCount) { "Invalid page number" }
                val page = doc.getPage(from)
                doc.removePage(from)
                if (to == doc.numberOfPages) doc.addPage(page) else doc.pages.insertBefore(page, doc.getPage(to))
                rememberEdit({ doc.removePage(page); insertPage(doc, from, page) }, { doc.removePage(page); insertPage(doc, to, page) })
                currentPage = to; clearSearch(); notifyDocumentChanged(); renderCurrentPage(); null
            }
            "mergeDocument" -> runOnPdfThread(result, "EDIT_FAILED", "Could not merge PDF") {
                val doc = document ?: error("No PDF is open")
                val source = call.argument<String>("source") ?: error("Select a PDF")
                val uri = Uri.parse(source)
                val input = if (uri.scheme == "content") appContext.contentResolver.openInputStream(uri)
                    else File(if (uri.scheme == "file") uri.path!! else source).inputStream()
                requireNotNull(input).use { stream ->
                    PDDocument.load(SizeLimitedInputStream(stream, MAX_DOCUMENT_BYTES)).use { other ->
                        require(doc.numberOfPages + other.numberOfPages <= 10000) { "Merged PDF would exceed 10,000 pages" }
                        val imported = mutableListOf<PDPage>()
                        val cloner = PDFCloneUtility(doc)
                        try {
                            for (page in other.pages) imported.add(importPage(doc, page, cloner))
                        } catch (error: Exception) {
                            imported.forEach { doc.removePage(it) }
                            throw error
                        }
                        rememberEdit({ imported.forEach { doc.removePage(it) } }, { imported.forEach { doc.addPage(it) } })
                    }
                }
                pageCount = doc.numberOfPages; clearSearch(); notifyDocumentChanged(); renderCurrentPage(); null
            }
            "extractPages" -> runOnPdfThread(result, "EXPORT_FAILED", "Could not extract pages") {
                val doc = document ?: error("No PDF is open")
                val pages = call.argument<List<Int>>("pages") ?: error("Select pages")
                require(pages.isNotEmpty() && pages.size <= 10000 && pages.all { it in 0 until pageCount }) { "Invalid page selection" }
                val file = File.createTempFile("zenith-pdf-extract-", ".pdf", appContext.cacheDir)
                try {
                    PDDocument().use { output ->
                        val cloner = PDFCloneUtility(output)
                        for (page in pages.distinct()) importPage(output, doc.getPage(page), cloner)
                        output.save(file)
                    }
                    check(file.length() <= MAX_DOCUMENT_BYTES) { "Extracted PDF exceeds the 128 MB limit" }
                    file.absolutePath
                } catch (error: Throwable) { file.delete(); throw error }
            }
            "flattenForms" -> runOnPdfThread(result, "EDIT_FAILED", "Could not flatten form") {
                document?.documentCatalog?.acroForm?.flatten()
                undoEdits.clear(); redoEdits.clear()
                clearSearch(); notifyDocumentChanged(); renderCurrentPage(); null
            }
            "pageGeometry" -> runOnPdfThread(result, "PAGE_FAILED", "Could not read page geometry") {
                val page = document?.getPage(currentPage) ?: error("No PDF is open")
                val rotated = page.rotation % 180 != 0
                mapOf("aspect" to if (rotated) page.cropBox.height / page.cropBox.width else page.cropBox.width / page.cropBox.height)
            }
            "addInk" -> runOnPdfThread(result, "EDIT_FAILED", "Could not save ink") {
                val page = document?.getPage(call.argument<Int>("page") ?: currentPage) ?: error("No PDF is open")
                val strokes = call.argument<List<List<Double>>>("strokes") ?: error("Draw a signature or mark")
                require(strokes.size in 1..100 && strokes.sumOf { it.size } <= 20000) { "Drawing is too large" }
                val box = page.cropBox
                val ink = strokes.filter { it.size >= 4 && it.size % 2 == 0 }.map { stroke ->
                    FloatArray(stroke.size).also { points ->
                        for (i in stroke.indices step 2) {
                            val x = stroke[i].toFloat().coerceIn(0f, 1f); val y = stroke[i + 1].toFloat().coerceIn(0f, 1f)
                            val normalized = when ((page.rotation % 360 + 360) % 360) {
                                90 -> y to x
                                180 -> (1f - x) to y
                                270 -> (1f - y) to (1f - x)
                                else -> x to (1f - y)
                            }
                            points[i] = box.lowerLeftX + normalized.first * box.width
                            points[i + 1] = box.lowerLeftY + normalized.second * box.height
                        }
                    }
                }.toTypedArray()
                require(ink.isNotEmpty()) { "Draw at least one stroke" }
                val annotation = PDAnnotationMarkup().apply {
                    cosObject.setName(com.tom_roush.pdfbox.cos.COSName.SUBTYPE, "Ink")
                    rectangle = box
                    color = PDColor(floatArrayOf(0.12f, 0.24f, 0.58f), PDDeviceRGB.INSTANCE)
                    setInkList(ink)
                    contents = "Handwritten annotation"
                    constructAppearances()
                }
                page.annotations.add(annotation)
                rememberEdit({ removeAnnotation(page, annotation) }, { page.annotations.add(annotation) })
                clearSearch(); notifyDocumentChanged(); renderCurrentPage(); null
            }
            "getOutlines" -> {
                runOnPdfThread(result, "OUTLINES_FAILED", "Could not read PDF outline") {
                    sendOutlines()
                    null
                }
            }
            "addHighlight" -> {
                runOnPdfThread(result, "EDIT_FAILED", "Could not add highlight") {
                    val page = call.argument<Int>("page") ?: currentPage
                    val pdfPage = document?.getPage(page)
                        ?: throw IllegalArgumentException("page out of range: $page")
                    val annotation = highlight(matchingQuads(page, call.argument<String>("text").orEmpty()))
                    pdfPage.annotations.add(annotation)
                    rememberEdit({ removeAnnotation(pdfPage, annotation) }, { pdfPage.annotations.add(annotation) })
                    notifyDocumentChanged()
                    renderCurrentPage()
                    null
                }
            }
            "addText" -> {
                runOnPdfThread(result, "EDIT_FAILED", "Could not add text") {
                    val page = call.argument<Int>("page") ?: currentPage
                    val text = call.argument<String>("text").orEmpty()
                    val pdfPage = document?.getPage(page)
                    if (pdfPage == null || text.isBlank()) {
                        throw IllegalArgumentException("Page or text is invalid")
                    }
                    val doc = document ?: throw IllegalStateException("No PDF is open")
                    val rectangle = annotationRectangle(pdfPage, 0.22f)
                    PDPageContentStream(
                        doc,
                        pdfPage,
                        PDPageContentStream.AppendMode.APPEND,
                        true,
                        true,
                    ).use { stream ->
                        stream.beginText()
                         val font = unicodeFont(doc)
                         stream.setFont(font, 14f)
                        stream.newLineAtOffset(
                            rectangle.lowerLeftX,
                            rectangle.lowerLeftY + rectangle.height * 0.65f,
                        )
                          showTextSafely(stream, text.take(MAX_ANNOTATION_TEXT))
                         stream.endText()
                    }
                    undoEdits.clear(); redoEdits.clear()
                    notifyDocumentChanged()
                    renderCurrentPage()
                    null
                }
            }
            "addNote" -> {
                runOnPdfThread(result, "EDIT_FAILED", "Could not add note") {
                    val page = call.argument<Int>("page") ?: currentPage
                    val text = call.argument<String>("text").orEmpty()
                    val pdfPage = document?.getPage(page)
                    if (pdfPage == null || text.isBlank()) {
                        throw IllegalArgumentException("Page or note is invalid")
                    }
                    val annotation = PDAnnotationText()
                    annotation.contents = text
                    annotation.name = "Comment"
                    annotation.rectangle = annotationRectangle(pdfPage, 0.08f)
                    pdfPage.annotations.add(annotation)
                    rememberEdit({ removeAnnotation(pdfPage, annotation) }, { pdfPage.annotations.add(annotation) })
                    notifyDocumentChanged()
                    renderCurrentPage()
                    null
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun runOnPdfThread(
        result: MethodChannel.Result,
        errorCode: String,
        fallbackMessage: String,
        preview: Boolean = false,
        operation: () -> Any?,
    ) {
        if (preview && pendingPreviews.incrementAndGet() > 16) {
            pendingPreviews.decrementAndGet()
            result.success(null)
            return
        }
        try {
            enqueuePdfWork(preview) {
                try {
                    if (disposed.get()) {
                        postToMain { result.error("DISPOSED", "view is disposed", null) }
                        return@enqueuePdfWork
                    }
                    val value = synchronized(documentLock) { operation() }
                    postToMain {
                        if (disposed.get()) {
                            result.error("DISPOSED", "view is disposed", null)
                        } else {
                            result.success(value)
                        }
                    }
                } catch (t: Throwable) {
                    val message = t.message?.takeIf { it.isNotBlank() } ?: fallbackMessage
                    Log.e(TAG, "PDF operation failed: $message", t)
                    if (!preview) reportError(message)
                    postToMain { result.error(errorCode, message, null) }
                } finally {
                    if (preview) pendingPreviews.decrementAndGet()
                }
            }
        } catch (_: RejectedExecutionException) {
            if (preview) pendingPreviews.decrementAndGet()
            result.error("DISPOSED", "view is disposed", null)
        }
    }

    private fun runOnSearchThread(
        result: MethodChannel.Result,
        errorCode: String,
        fallbackMessage: String,
        operation: () -> Any?,
    ) {
        try {
            searchExecutor.execute {
                try {
                    val value = operation()
                    postToMain {
                        if (disposed.get()) {
                            result.error("DISPOSED", "view is disposed", null)
                        } else {
                            result.success(value)
                        }
                    }
                } catch (t: Throwable) {
                    val message = t.message?.takeIf { it.isNotBlank() } ?: fallbackMessage
                    Log.e(TAG, "PDF search failed: $message", t)
                    reportError(message)
                    postToMain { result.error(errorCode, message, null) }
                }
            }
        } catch (_: RejectedExecutionException) {
            result.error("DISPOSED", "view is disposed", null)
        }
    }

    private fun postToMain(action: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            action()
        } else {
            mainHandler.post(action)
        }
    }

    private fun invokeChannel(method: String, arguments: Any?) {
        postToMain {
            if (!disposed.get()) channel.invokeMethod(method, arguments)
        }
    }

    private fun loadDocument(path: String) {
        val uri = runCatching { Uri.parse(path) }.getOrNull()
        if (uri?.scheme == "content") {
            val input = appContext.contentResolver.openInputStream(uri)
                ?: throw IllegalStateException("Could not read document URI")
            input.use {
                loadDocument(PDDocument.load(SizeLimitedInputStream(it, MAX_DOCUMENT_BYTES)), path)
            }
            return
        }

        val file = if (uri?.scheme == "file") {
            File(uri.path ?: path)
        } else {
            File(path)
        }
        if (!file.exists() || !file.isFile) {
            throw IllegalStateException("File does not exist: $path")
        }
        if (file.length() > MAX_DOCUMENT_BYTES) {
            throw IllegalStateException("PDF exceeds the 128 MB limit")
        }
        loadDocument(PDDocument.load(file), path)
    }

    private fun loadDocument(newDocument: PDDocument, path: String?) {
        synchronized(documentLock) {
            if (newDocument.numberOfPages <= 0) {
                try {
                    newDocument.close()
                } catch (_: Throwable) {
                }
                throw IllegalStateException("PDF has no pages")
            }
            closeDocument()
            document = newDocument
            renderer = PDFRenderer(newDocument)
            pageCount = newDocument.numberOfPages
            currentPage = 0
            zoom = 1.0f
            panX = 0f
            panY = 0f
            dpi = DEFAULT_DPI
            documentPath = path
            invokeChannel(
                "onDocumentLoaded",
                mapOf(
                    "path" to path,
                    "pageCount" to pageCount,
                    "currentPage" to currentPage,
                    "title" to (newDocument.documentInformation?.title ?: ""),
                    "author" to (newDocument.documentInformation?.author ?: ""),
                ),
            )
            renderCurrentPage()
        }
    }

    private fun saveDocument(path: String) {
        val uri = runCatching { Uri.parse(path) }.getOrNull()
        if (uri?.scheme == "content") {
            val staged = File.createTempFile("zenith-pdf-save-", ".pdf", appContext.cacheDir)
            try {
                saveDocument(staged)
                val output = appContext.contentResolver.openOutputStream(uri, "wt")
                    ?: throw IllegalStateException("Could not open document provider for writing")
                output.use { stream ->
                    staged.inputStream().use { input -> input.copyTo(stream) }
                }
            } finally {
                staged.delete()
            }
            return
        }

        val file = if (uri?.scheme == "file") {
            File(uri.path ?: path)
        } else {
            File(path)
        }
        saveDocument(file)
    }

    private fun importPage(destination: PDDocument, source: PDPage, cloner: PDFCloneUtility): PDPage {
        val page = destination.importPage(source)
        try {
            val resources = source.resources
            if (resources != null) {
                val dictionary = cloner.cloneForNewDocument(resources) as COSDictionary
                page.resources = PDResources(dictionary)
            }
            return page
        } catch (error: Exception) {
            destination.removePage(page)
            throw error
        }
    }

    private fun saveDocument(file: File) {
        val doc = document ?: throw IllegalStateException("No PDF is open")
        file.parentFile?.mkdirs()
        val temporary = File(
            file.parentFile,
            ".${file.name}.${System.nanoTime()}.tmp",
        )
        try {
            doc.save(temporary)
            if (temporary.length() > MAX_DOCUMENT_BYTES) {
                throw IllegalStateException("Saved PDF exceeds the 128 MB limit")
            }
            Files.move(
                temporary.toPath(),
                file.toPath(),
                StandardCopyOption.ATOMIC_MOVE,
                StandardCopyOption.REPLACE_EXISTING,
            )
        } finally {
            if (temporary.exists()) temporary.delete()
        }
    }

    private fun closeDocument() {
        synchronized(documentLock) {
            undoEdits.clear(); redoEdits.clear()
            highlightGeometry.clear()
            pageText.evictAll()
            documentGeneration++
            renderRequestGeneration++
            clearSearch()
            renderer = null
            clearRenderedBitmapLocked()
            try {
                document?.close()
            } catch (_: Throwable) {
            }
            document = null
            pageCount = 0
            currentPage = 0
            documentPath = null
            panX = 0f
            panY = 0f
        }
    }

    private fun notifyDocumentChanged() {
        val doc = document ?: return
        pageText.evictAll()
        documentGeneration++
        clearSearch()
        invokeChannel(
            "onDocumentChanged",
            mapOf(
                "path" to documentPath,
                "pageCount" to pageCount,
                "currentPage" to currentPage,
                "title" to (doc.documentInformation?.title ?: ""),
                "author" to (doc.documentInformation?.author ?: ""),
            ),
        )
    }

    private fun enqueuePageChange(delta: Int) {
        try {
            enqueuePdfWork {
                synchronized(documentLock) {
                    moveToPageByLocked(delta)
                }
            }
        } catch (_: RejectedExecutionException) {
            // The platform view is already being disposed.
        }
    }

    private fun moveToPageByLocked(delta: Int): Boolean {
        val target = pageForDeltaLocked(delta) ?: return false
        currentPage = target
        panX = 0f
        panY = 0f
        renderCurrentPage()
        return true
    }

    private fun pageForDeltaLocked(delta: Int): Int? {
        if (pageCount <= 0 || delta == 0) return null
        val target = currentPage.toLong() + delta.toLong()
        return if (target in 0L until pageCount.toLong()) target.toInt() else null
    }

    private fun renderCurrentPage() {
        val request = synchronized(documentLock) {
            if (currentPage < 0 || currentPage >= pageCount || document == null) {
                null
            } else {
                renderRequestGeneration++
                RenderRequest(
                    pageIndex = currentPage,
                    documentGeneration = documentGeneration,
                    requestGeneration = renderRequestGeneration,
                    requestedScale =
                        (dpi * min(zoom, 2.0f)).toInt().coerceIn(72, 900) / 72f,
                )
            }
        } ?: return

        val runnable = Runnable {
            synchronized(documentLock) {
                if (disposed.get() ||
                    request.documentGeneration != documentGeneration ||
                    request.requestGeneration != renderRequestGeneration
                ) return@Runnable
                val outputSurface = surface
                if (outputSurface == null || !surfaceReady) return@Runnable
                val rendererForPage = renderer ?: return@Runnable
                if (request.pageIndex < 0 || request.pageIndex >= pageCount) return@Runnable
                var rendered: Bitmap? = null
                try {
                    val page = document?.getPage(request.pageIndex) ?: return@Runnable
                    val scale = safeRenderScale(page, request.requestedScale)
                    val query = searchQuery
                    val transient = if (query.isNullOrBlank()) null else runCatching {
                        matchingQuads(request.pageIndex, query).takeIf { it.isNotEmpty() }?.let { highlight(it) }
                    }.getOrNull()
                    if (transient != null) page.annotations.add(transient)
                    try {
                        rendered = rendererForPage.renderImage(request.pageIndex, scale, ImageType.RGB)
                    } finally { if (transient != null) removeAnnotation(page, transient) }
                    val raster = rendered ?: return@Runnable
                    if (disposed.get() || !surfaceReady || surface !== outputSurface) return@Runnable
                    val renderedWidth = raster.width
                    val renderedHeight = raster.height

                    val canvas = outputSurface.lockCanvas(null) ?: return@Runnable
                    try {
                        drawPage(canvas, raster)
                    } finally {
                        outputSurface.unlockCanvasAndPost(canvas)
                    }
                    val previous = renderedBitmap
                    renderedBitmap = raster
                    renderedPage = request.pageIndex
                    renderedDocumentGeneration = request.documentGeneration
                    rendered = null
                    previous?.recycle()
                    invokeChannel(
                        "onPageRendered",
                        mapOf(
                            "page" to request.pageIndex,
                            "width" to renderedWidth,
                            "height" to renderedHeight,
                        ),
                    )
                } catch (t: Throwable) {
                    Log.e(TAG, "render failed: ${t.message}", t)
                    reportError(t.message ?: "render failed")
                } finally {
                    rendered?.recycle()
                }
            }
        }

        enqueueRenderWork(runnable)
    }

    private fun enqueueRenderWork(runnable: Runnable): Boolean {
        if (disposed.get() || !surfaceReady) return false
        return try {
            enqueuePdfWork(action = runnable)
            true
        } catch (_: RejectedExecutionException) {
            false
        }
    }

    private fun requestCachedRedraw() {
        if (!redrawQueued.compareAndSet(false, true)) return
        val runnable = Runnable {
            try {
                synchronized(documentLock) {
                    if (!disposed.get() &&
                        surfaceReady &&
                        renderedBitmap != null &&
                        renderedPage == currentPage &&
                        renderedDocumentGeneration == documentGeneration
                    ) {
                        drawCachedPageLocked()
                    }
                }
            } catch (t: Throwable) {
                Log.e(TAG, "cached redraw failed: ${t.message}", t)
                reportError(t.message ?: "redraw failed")
            } finally {
                redrawQueued.set(false)
            }
        }
        if (!enqueueRenderWork(runnable)) redrawQueued.set(false)
    }

    private fun drawCachedPageLocked() {
        val outputSurface = surface ?: return
        val bitmap = renderedBitmap ?: return
        val canvas = outputSurface.lockCanvas(null) ?: return
        try {
            drawPage(canvas, bitmap)
        } finally {
            outputSurface.unlockCanvasAndPost(canvas)
        }
    }

    private fun updateZoomFromGesture(detector: ScaleGestureDetector) {
        val scaleFactor = detector.scaleFactor
        if (!scaleFactor.isFinite() || scaleFactor <= 0f) return
        val nextZoom: Float
        run {
            val oldZoom = zoom
            val next = (oldZoom * scaleFactor).coerceIn(MIN_ZOOM, MAX_ZOOM)
            if (next == oldZoom) return

            val factor = next / oldZoom
            val centerX = surfaceView.width / 2f
            val centerY = surfaceView.height / 2f
            panX = detector.focusX - centerX - (detector.focusX - centerX - panX) * factor
            panY = detector.focusY - centerY - (detector.focusY - centerY - panY) * factor
            zoom = next
            nextZoom = next
        }
        scaleGestureChanged = true
        invokeChannel("onZoomChanged", mapOf("zoom" to nextZoom.toDouble()))
        requestCachedRedraw()
    }

    private fun toggleZoomAt(x: Float, y: Float) {
        val nextZoom: Float
        run {
            val oldZoom = zoom
            nextZoom = if (oldZoom > 1.05f) 1.0f else 2.0f
            if (nextZoom == 1.0f) {
                panX = 0f
                panY = 0f
            } else {
                val factor = nextZoom / oldZoom
                val centerX = surfaceView.width / 2f
                val centerY = surfaceView.height / 2f
                panX = x - centerX - (x - centerX - panX) * factor
                panY = y - centerY - (y - centerY - panY) * factor
            }
            zoom = nextZoom
        }
        invokeChannel("onZoomChanged", mapOf("zoom" to zoom.toDouble()))
        enqueueGestureRender()
    }
    private fun enqueueGestureRender() {
        if (disposed.get()) return
        try { enqueuePdfWork { if (!disposed.get()) renderCurrentPage() } }
        catch (_: RejectedExecutionException) { }
    }
    private fun safeRenderScale(page: PDPage, requestedScale: Float): Float {
        val box = page.cropBox
        val width = box.width.toDouble().coerceAtLeast(1.0)
        val height = box.height.toDouble().coerceAtLeast(1.0)
        val maxDimensionScale = MAX_RENDER_DIMENSION.toDouble() / maxOf(width, height)
        val maxPixelScale = sqrt(MAX_RENDER_PIXELS.toDouble() / (width * height))
        return min(
            requestedScale.toDouble(),
            min(maxDimensionScale, maxPixelScale),
        ).toFloat().coerceAtLeast(0.001f)
    }

    private fun renderThumbnail(pageIndex: Int, maxDimension: Int): ByteArray {
        val doc = document ?: throw IllegalStateException("No PDF is open")
        val rendererForPage = renderer ?: throw IllegalStateException("No PDF renderer is ready")
        if (pageIndex < 0 || pageIndex >= doc.numberOfPages) {
            throw IllegalArgumentException("page out of range: $pageIndex")
        }

        val page = doc.getPage(pageIndex)
        val box = page.cropBox
        val longestSide = maxOf(box.width.toDouble(), box.height.toDouble())
            .coerceAtLeast(1.0)
        val requestedScale = (maxDimension / longestSide).toFloat()
        val scale = safeRenderScale(page, requestedScale)
        var bitmap: Bitmap? = null
        try {
            bitmap = rendererForPage.renderImage(pageIndex, scale, ImageType.RGB)
            val output = ByteArrayOutputStream()
            if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 78, output)) {
                throw IllegalStateException("Could not encode page preview")
            }
            return output.toByteArray()
        } finally {
            bitmap?.recycle()
        }
    }
    private fun drawPage(canvas: Canvas, bitmap: Bitmap) {
        if (canvas.width <= 0 || canvas.height <= 0) return
        canvas.drawColor(Color.rgb(28, 28, 34))
        val margin = 24f
        val fitScale = min(
            (canvas.width - margin * 2) / bitmap.width.toFloat(),
            (canvas.height - margin * 2) / bitmap.height.toFloat(),
        )
        val drawScale = fitScale * zoom
        val width = bitmap.width * drawScale
        val height = bitmap.height * drawScale
        val maxPanX = ((width - canvas.width + margin * 2) / 2f)
            .coerceAtLeast(0f)
        val maxPanY = ((height - canvas.height + margin * 2) / 2f)
            .coerceAtLeast(0f)
        val left = (canvas.width - width) / 2f + panX.coerceIn(-maxPanX, maxPanX)
        val top = (canvas.height - height) / 2f + panY.coerceIn(-maxPanY, maxPanY)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        canvas.drawBitmap(
            bitmap,
            null,
            RectF(left, top, left + width, top + height),
            paint,
        )
    }

    private fun clearRenderedBitmapLocked() {
        renderedBitmap?.let { bitmap ->
            if (!bitmap.isRecycled) bitmap.recycle()
        }
        renderedBitmap = null
        renderedPage = -1
        renderedDocumentGeneration = -1
    }

    private fun performSearch(query: String, requestGeneration: Int) {
        val snapshot = synchronized(documentLock) {
            if (requestGeneration != searchRequestGeneration.get() || document == null) {
                return
            }
            searchQuery = query
            searchMatches.clear()
            currentMatchIndex = -1
            pageCount to documentGeneration
        }
        val matches = mutableListOf<SearchMatch>()
        val pages = mutableListOf<Map<String, Any>>()

        for (pageIdx in 0 until snapshot.first) {
            if (requestGeneration != searchRequestGeneration.get()) return
            val text = synchronized(documentLock) {
                if (requestGeneration != searchRequestGeneration.get() ||
                    snapshot.second != documentGeneration
                ) {
                    return@synchronized null
                }
                val doc = document ?: return@synchronized null
                pageText.get(pageIdx)?.let { return@synchronized it }
                val stripper = PDFTextStripper()
                stripper.setSortByPosition(true)
                stripper.setStartPage(pageIdx + 1)
                stripper.setEndPage(pageIdx + 1)
                stripper.getText(doc).also { if (it.length <= 500_000) pageText.put(pageIdx, it) }
            } ?: return

            val first = matches.size
            var searchIndex = 0
            while (true) {
                if (requestGeneration != searchRequestGeneration.get()) return
                searchIndex = text.indexOf(query, searchIndex, ignoreCase = true)
                if (searchIndex < 0) break
                if (matches.size == first) {
                    val snippet = text.substring(maxOf(0, searchIndex - 35), minOf(text.length, searchIndex + 95))
                    pages.add(mapOf("page" to pageIdx, "index" to first, "snippet" to snippet.replace('\n', ' ').trim()))
                }
                matches.add(SearchMatch(pageIdx))
                searchIndex += query.length
            }
        }

        synchronized(documentLock) {
            if (requestGeneration != searchRequestGeneration.get() ||
                snapshot.second != documentGeneration
            ) {
                return
            }
            searchMatches.addAll(matches)
            invokeChannel(
                "onSearchComplete",
                mapOf("query" to query, "matchCount" to searchMatches.size, "pages" to pages),
            )

            if (searchMatches.isNotEmpty()) {
                currentMatchIndex = 0
                currentPage = searchMatches[0].pageIndex
                renderCurrentPage()
                sendMatchChanged()
            }
        }
    }

    private fun sendMatchChanged() {
        invokeChannel(
            "onMatchChanged",
            mapOf(
                "matchIndex" to currentMatchIndex,
                "matchCount" to searchMatches.size,
                "page" to currentPage,
            ),
        )
    }

    private fun clearSearch(cancel: Boolean = true) {
        if (cancel) searchRequestGeneration.incrementAndGet()
        if (searchMatches.isEmpty() && searchQuery == null) return
        searchQuery = null
        searchMatches.clear()
        currentMatchIndex = -1
        invokeChannel("onSearchCleared", null)
        renderCurrentPage()
    }

    private fun annotationRectangle(page: PDPage, widthFraction: Float = 0.8f): PDRectangle {
        val box = page.cropBox
        val width = box.width * widthFraction
        val height = (box.height * 0.10f).coerceAtLeast(36f)
        val left = box.lowerLeftX + box.width * 0.10f
        val bottom = box.lowerLeftY + box.height * 0.72f
        return PDRectangle(left, bottom, width, height)
    }

    private fun unicodeFont(doc: PDDocument): PDFont {
        return try {
            appContext.assets.open(
                "com/tom_roush/pdfbox/resources/ttf/LiberationSans-Regular.ttf",
            ).use { input -> PDType0Font.load(doc, input) }
        } catch (t: Throwable) {
            Log.w(TAG, "Unicode font unavailable: ${t.message}")
            PDType1Font.HELVETICA
        }
    }

    private fun showTextSafely(stream: PDPageContentStream, text: String) {
        try {
            stream.showText(text.replace("\n", " "))
        } catch (_: Throwable) {
            stream.setFont(PDType1Font.HELVETICA, 14f)
            stream.showText(
                text.replace("\n", " ").map { char ->
                    if (char.code in 32..255) char else '?'
                }.joinToString(""),
            )
        }
    }

    private fun sendOutlines() {
        val doc = document
        if (doc == null) {
            invokeChannel("onOutlines", emptyList<Map<String, Any>>())
            return
        }
        val items = mutableListOf<Map<String, Any>>()
        val outline = doc.documentCatalog.documentOutline
        var item = outline?.firstChild
        while (item != null) {
            appendOutline(doc, item, 0, items)
            item = item.nextSibling
        }
        invokeChannel("onOutlines", items)
    }

    private fun appendOutline(
        doc: PDDocument,
        item: PDOutlineItem,
        level: Int,
        output: MutableList<Map<String, Any>>,
    ) {
        val page = try {
            item.findDestinationPage(doc)
        } catch (_: Throwable) {
            null
        }
        var pageIndex = -1
        if (page != null) {
            for (index in 0 until doc.numberOfPages) {
                if (doc.getPage(index) === page) {
                    pageIndex = index
                    break
                }
            }
        }
        output.add(
            mapOf(
                "title" to (item.title ?: "Untitled"),
                "page" to pageIndex,
                "level" to level,
            ),
        )
        var child = item.firstChild
        while (child != null) {
            appendOutline(doc, child, level + 1, output)
            child = child.nextSibling
        }
    }
    private fun reportError(message: String) {
        invokeChannel("onError", mapOf("message" to message))
    }

    private data class RenderRequest(
        val pageIndex: Int,
        val documentGeneration: Int,
        val requestGeneration: Int,
        val requestedScale: Float,
    )

    private data class SearchMatch(val pageIndex: Int)
}

/// Factory registered with the Flutter engine.
class PdfPlatformViewFactory(
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        return PdfPlatformView(context, viewId, messenger)
    }
}








