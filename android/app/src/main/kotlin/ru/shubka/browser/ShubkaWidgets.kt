package ru.shubka.browser

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews

/**
 * Виджеты главного экрана: строка поиска (4×1) и плитки быстрого доступа (4×2).
 * Любое нажатие открывает Shubka Browser.
 */
object WidgetIntents {
    fun launch(context: Context, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("from_widget", true)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }
}

class SearchWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_search)
            val pending = WidgetIntents.launch(context, widgetId)
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            views.setOnClickPendingIntent(R.id.widget_icon, pending)
            views.setOnClickPendingIntent(R.id.widget_hint, pending)
            views.setOnClickPendingIntent(R.id.widget_action, pending)
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}

class LinksWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val ids = intArrayOf(
            R.id.widget_root,
            R.id.widget_tile_1,
            R.id.widget_tile_2,
            R.id.widget_tile_3,
            R.id.widget_tile_4,
        )
        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_links)
            ids.forEachIndexed { index, viewId ->
                views.setOnClickPendingIntent(
                    viewId,
                    WidgetIntents.launch(context, widgetId * 10 + index),
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
