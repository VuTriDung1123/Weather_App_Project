# Keep Flutter plugin & Android AppWidget / WorkManager classes for R8 release builds
-keep class com.vutridung.weather_app.WeatherWidgetProvider { *; }
-keep class es.antonborri.home_widget.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class dev.fluttercommunity.workmanager.** { *; }
-keep class androidx.work.** { *; }
