package com.colibry.desktop.cast

import android.content.Context
import android.media.MediaRouter
import android.os.Build

/**
 * Discovers wireless displays (Miracast / WifiDisplay) via MediaRouter.
 * On API 34+ these appear as ROUTE_TYPE_LIVE_VIDEO routes and also as
 * DisplayManager DISPLAY_CATEGORY_PRESENTATION displays once connected.
 */
class WifiDisplayDiscovery(context: Context) {

    private val mediaRouter = context.getSystemService(Context.MEDIA_ROUTER_SERVICE) as MediaRouter

    data class WifiRoute(val id: String, val name: String, val description: String?)

    fun scan(onRoutes: (List<WifiRoute>) -> Unit) {
        val routes = mutableListOf<WifiRoute>()
        for (i in 0 until mediaRouter.routeCount) {
            val route = mediaRouter.getRouteAt(i)
            if (route.playbackType == MediaRouter.RouteInfo.PLAYBACK_TYPE_REMOTE) {
                routes.add(WifiRoute("$i", route.name?.toString() ?: "Wireless Display", route.description?.toString()))
            }
        }
        onRoutes(routes)
    }

    fun register(callback: MediaRouter.Callback) {
        mediaRouter.addCallback(MediaRouter.ROUTE_TYPE_LIVE_VIDEO, callback)
    }

    fun unregister(callback: MediaRouter.Callback) {
        mediaRouter.removeCallback(callback)
    }
}
