package com.colibry.browser.granite

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

/**
 * Flutter plugin that registers [GranitePlatformViewFactory] with the
 * engine so Flutter can ask for a `GranitePlatformView` by name.
 *
 * Stage 1: the only PlatformView we expose is `zenith_browser/granite_view`.
 * Later stages will add `GraniteView` (Rust-rendered) and friends.
 */
class GranitePlugin : FlutterPlugin, ActivityAware {
    private var factory: GranitePlatformViewFactory? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        factory = GranitePlatformViewFactory(binding.binaryMessenger)
        binding.platformViewRegistry
            .registerViewFactory("zenith_browser/granite_view", factory!!)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        factory = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {}
    override fun onDetachedFromActivityForConfigChanges() {}
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {}
    override fun onDetachedFromActivity() {}
}
