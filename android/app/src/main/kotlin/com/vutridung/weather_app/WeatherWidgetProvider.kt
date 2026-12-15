package com.vutridung.weather_app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class WeatherWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_weather).apply {
                val widgetData = HomeWidgetPlugin.getData(context)

                val city = widgetData.getString("city", "No Data")
                val temp = widgetData.getString("temp", "--")
                val status = widgetData.getString("status", "Open App")

                setTextViewText(R.id.tv_city, city)
                setTextViewText(R.id.tv_temp, temp)
                setTextViewText(R.id.tv_status, status)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
