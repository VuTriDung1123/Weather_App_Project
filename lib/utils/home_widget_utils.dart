import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import '../config/app_config.dart';
import '../models/app_settings.dart';
import '../models/weather_model.dart';
import 'weather_formatter.dart';

class HomeWidgetUtils {
  HomeWidgetUtils._();

  static String _emojiForIcon(String iconCode) {
    switch (iconCode) {
      case '01d':
        return '☀️';
      case '01n':
        return '🌙';
      case '02d':
      case '02n':
        return '⛅';
      case '03d':
      case '03n':
      case '04d':
      case '04n':
        return '☁️';
      case '09d':
      case '09n':
      case '10d':
      case '10n':
        return '🌧️';
      case '11d':
      case '11n':
        return '⛈️';
      case '13d':
      case '13n':
        return '❄️';
      case '50d':
      case '50n':
        return '🌫️';
      default:
        return '🌤️';
    }
  }

  static Future<void> updateWidget(
    WeatherModel weather, {
    AppSettings settings = const AppSettings(),
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    try {
      final tempStr = WeatherFormatter.formatTemp(
        weather.temperature,
        settings.temperatureUnit,
        showUnitLetter: true,
      );
      final statusStr = weather.description.isNotEmpty
          ? WeatherFormatter.capitalizeFirst(weather.description)
          : weather.mainCondition;
      final windStr = WeatherFormatter.formatWindCompact(
        weather.windSpeed,
        settings.windSpeedUnit,
      );
      final detailsStr = '💧 ${weather.humidity}%  •  💨 $windStr';
      final cityNow = DateTime.now()
          .toUtc()
          .add(Duration(seconds: weather.timezoneOffsetSeconds));
      final updatedPrefix = settings.isVietnamese ? 'Cập nhật' : 'Updated';
      final updatedStr =
          '$updatedPrefix ${WeatherFormatter.formatHourMinute(cityNow)}';

      await Future.wait([
        HomeWidget.saveWidgetData<String>('city', weather.displayCityName),
        HomeWidget.saveWidgetData<String>('temp', tempStr),
        HomeWidget.saveWidgetData<String>('status', statusStr),
        HomeWidget.saveWidgetData<String>('details', detailsStr),
        HomeWidget.saveWidgetData<String>('updated', updatedStr),
        HomeWidget.saveWidgetData<String>(
          'icon_emoji',
          _emojiForIcon(weather.iconCode),
        ),
      ]);

      await HomeWidget.updateWidget(
        name: 'WeatherWidgetProvider',
        androidName: 'WeatherWidgetProvider',
      );
    } catch (e) {
      AppConfig.safeLog('Failed to update Android home widget', e);
    }
  }
}
