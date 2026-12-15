package com.vutridung.weather_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class WeatherWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        appWidgetIds.forEach { widgetId ->
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                widgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val views = RemoteViews(context.packageName, R.layout.widget_weather).apply {
                val widgetData = HomeWidgetPlugin.getData(context)

                val city = widgetData.getString("city", "Weather App")
                val temp = widgetData.getString("temp", "--°C")
                val status = widgetData.getString("status", "Chạm để mở ứng dụng")
                val details = widgetData.getString("details", "💧 --%  •  💨 --")
                val updated = widgetData.getString("updated", "")
                val iconEmoji = widgetData.getString("icon_emoji", "🌤️")

                setTextViewText(R.id.tv_city, city)
                setTextViewText(R.id.tv_temp, temp)
                setTextViewText(R.id.tv_status, status)
                setTextViewText(R.id.tv_details, details)
                setTextViewText(R.id.tv_updated, updated)
                setTextViewText(R.id.tv_icon_emoji, iconEmoji)

                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
