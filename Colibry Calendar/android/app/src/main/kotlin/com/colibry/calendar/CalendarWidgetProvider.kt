package com.colibry.calendar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class CalendarWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.zenith_calendar_widget)
            views.setTextViewText(
                R.id.widget_title,
                "ZENITH CALENDAR"
            )
            views.setTextViewText(
                R.id.widget_date,
                widgetData.getString("zenith_widget_date", "Today")
            )

            val count = widgetData.getInt("zenith_widget_count", 0)
            val empty = widgetData.getBoolean("zenith_widget_empty", count == 0)
            val rowIds = intArrayOf(
                R.id.widget_row_0,
                R.id.widget_row_1,
                R.id.widget_row_2
            )
            val eventIds = intArrayOf(
                R.id.widget_event_0,
                R.id.widget_event_1,
                R.id.widget_event_2
            )
            val detailIds = intArrayOf(
                R.id.widget_detail_0,
                R.id.widget_detail_1,
                R.id.widget_detail_2
            )
            val colorIds = intArrayOf(
                R.id.widget_color_0,
                R.id.widget_color_1,
                R.id.widget_color_2
            )

            for (index in rowIds.indices) {
                val prefix = "zenith_widget_event_" + index
                val title = widgetData.getString(prefix + "_title", "") ?: ""
                val visible = !empty && title.isNotEmpty() && index < count
                views.setViewVisibility(
                    rowIds[index],
                    if (visible) View.VISIBLE else View.GONE
                )
                if (!visible) continue

                views.setTextViewText(
                    eventIds[index],
                    title
                )
                views.setTextViewText(
                    detailIds[index],
                    widgetData.getString(prefix + "_detail", "") ?: ""
                )
                val color = try {
                    Color.parseColor(
                        widgetData.getString(prefix + "_color", "#6B7280")
                    )
                } catch (_: IllegalArgumentException) {
                    Color.parseColor("#6B7280")
                }
                views.setInt(colorIds[index], "setBackgroundColor", color)
            }

            views.setViewVisibility(
                R.id.widget_empty,
                if (empty) View.VISIBLE else View.GONE
            )

            val launchIntent =
                context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launchIntent != null) {
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    widgetId,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
