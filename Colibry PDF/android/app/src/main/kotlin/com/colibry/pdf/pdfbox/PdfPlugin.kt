package com.colibry.pdf.pdfbox

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/// Flutter plugin that registers the PDF platform view and lightweight
/// thumbnail renderer with the engine.
class PdfPlugin : FlutterPlugin, ActivityAware {
    private var factory: PdfPlatformViewFactory? = null
    private var thumbnailChannel: MethodChannel? = null
    private var thumbnailExecutor: ExecutorService? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        factory = PdfPlatformViewFactory(binding.binaryMessenger)
        binding.platformViewRegistry
            .registerViewFactory("zenith_pdf/pdf_view", factory!!)

        val appContext = binding.applicationContext
        val executor = Executors.newSingleThreadExecutor()
        thumbnailExecutor = executor
        thumbnailChannel = MethodChannel(
            binding.binaryMessenger,
            "zenith/pdf/thumbnails",
        ).also { channel ->
            channel.setMethodCallHandler(object : MethodChannel.MethodCallHandler {
                override fun onMethodCall(
                    call: MethodCall,
                    result: MethodChannel.Result,
                ) {
                    if (call.method != "render") {
                        result.notImplemented()
                        return
                    }

                    val source = call.argument<String>("source")
                    if (source.isNullOrBlank()) {
                        result.error(
                            "BAD_SOURCE",
                            "source is null or empty",
                            null,
                        )
                        return
                    }
                    val maxDimension = (call.argument<Int>("maxDimension") ?: 180)
                        .coerceIn(96, 320)

                    try {
                        executor.execute {
                            try {
                                val bytes = PdfThumbnailRenderer.render(
                                    appContext,
                                    source,
                                    maxDimension,
                                )
                                mainHandler.post {
                                    result.success(bytes)
                                }
                            } catch (t: Throwable) {
                                mainHandler.post {
                                    result.error(
                                        "THUMBNAIL_FAILED",
                                        t.message ?: "Could not render PDF preview",
                                        null,
                                    )
                                }
                            }
                        }
                    } catch (_: RejectedExecutionException) {
                        result.error(
                            "DISPOSED",
                            "PDF thumbnail renderer is unavailable",
                            null,
                        )
                    }
                }
            })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        thumbnailChannel?.setMethodCallHandler(null)
        thumbnailChannel = null
        thumbnailExecutor?.shutdownNow()
        thumbnailExecutor = null
        factory = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {}
    override fun onDetachedFromActivityForConfigChanges() {}
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {}
    override fun onDetachedFromActivity() {}
}
