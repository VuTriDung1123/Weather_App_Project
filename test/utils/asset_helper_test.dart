import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/models/app_settings.dart';
import 'package:weather_app/models/weather_model.dart';
import 'package:weather_app/services/notification_service.dart';
import 'package:weather_app/utils/asset_helper.dart';
import 'package:weather_app/utils/weather_formatter.dart';

void main() {
  group('AssetHelper', () {
    test('maps all 10 custom icons accurately', () {
      expect(AssetHelper.getLocalIconPath('01d'), 'assets/icons/sun.png');
      expect(AssetHelper.getLocalIconPath('01n'), 'assets/icons/crescent-moon.png');
      expect(AssetHelper.getLocalIconPath('02d'), 'assets/icons/cloudy.png');
      expect(AssetHelper.getLocalIconPath('02n'), 'assets/icons/cloudy.png');
      expect(AssetHelper.getLocalIconPath('03d'), 'assets/icons/overcast.png');
      expect(AssetHelper.getLocalIconPath('04n'), 'assets/icons/overcast.png');
      expect(AssetHelper.getLocalIconPath('50d'), 'assets/icons/overcast.png');
      expect(AssetHelper.getLocalIconPath('09d'), 'assets/icons/rainy-day.png');
      expect(AssetHelper.getLocalIconPath('10n'), 'assets/icons/cloudy_and_rain.png');
      expect(AssetHelper.getLocalIconPath('11d'), 'assets/icons/storm.png');
      expect(AssetHelper.getLocalIconPath('13d'), 'assets/icons/snow.png');
      expect(AssetHelper.getLocalIconPath('unknown'), 'assets/icons/sun.png');
    });

    test('computes thermometer icons with configurable thresholds', () {
      expect(AssetHelper.getThermometerIcon(35.0), 'assets/icons/hot.png');
      expect(AssetHelper.getThermometerIcon(18.0), 'assets/icons/cold.png');
      expect(AssetHelper.getThermometerIcon(26.0), isNull);
      expect(
        AssetHelper.getThermometerIcon(32.0, hotThresholdC: 30.0),
        'assets/icons/hot.png',
      );
    });

    test('handles compass wind degree edge cases without RangeError', () {
      expect(AssetHelper.getWindDirection(0, isVi: false), 'N');
      expect(AssetHelper.getWindDirection(90, isVi: false), 'E');
      expect(AssetHelper.getWindDirection(180, isVi: false), 'S');
      expect(AssetHelper.getWindDirection(270, isVi: false), 'W');
      expect(AssetHelper.getWindDirection(359, isVi: false), 'N');
      expect(AssetHelper.getWindDirection(360, isVi: false), 'N');
      expect(AssetHelper.getWindDirection(-10, isVi: false), 'N');
      expect(AssetHelper.getWindDirection(765, isVi: true), 'Đông Bắc (NE)');
    });
  });

  group('WeatherFormatter', () {
    test('formats temperatures, wind speeds, and UTC offsets correctly', () {
      expect(
        WeatherFormatter.formatTemp(0, TemperatureUnit.fahrenheit, showUnitLetter: true),
        '32°F',
      );
      expect(
        WeatherFormatter.formatTemp(100, TemperatureUnit.fahrenheit, showUnitLetter: true),
        '212°F',
      );
      expect(
        WeatherFormatter.formatWind(10.0, WindSpeedUnit.kilometersPerHour),
        '36.0 km/h',
      );
      expect(WeatherFormatter.formatUtcOffset(25200), 'UTC+7');
      expect(WeatherFormatter.formatUtcOffset(-18000), 'UTC-5');
      expect(WeatherFormatter.formatUtcOffset(19800), 'UTC+5:30');
    });
  });

  group('NotificationService.evaluateWeatherAlert', () {
    WeatherModel makeWeather({
      double temp = 25,
      String main = 'Clear',
      String icon = '01d',
    }) {
      return WeatherModel(
        cityName: 'Hanoi',
        temperature: temp,
        feelsLike: temp,
        tempMin: temp,
        tempMax: temp,
        mainCondition: main,
        iconCode: icon,
        humidity: 60,
        windSpeed: 2.0,
        windDeg: 0,
        timestampUtc: DateTime.utc(2026, 1, 10, 5, 0),
        timezoneOffsetSeconds: 25200,
      );
    }

    test('returns null for normal weather (prevents notification spam)', () {
      final alert = NotificationService.evaluateWeatherAlert(
        weather: makeWeather(temp: 26, main: 'Clouds', icon: '02d'),
        settings: const AppSettings(),
      );
      expect(alert, isNull);
    });

    test('triggers heat, cold, rain, and storm alerts appropriately', () {
      const settings = AppSettings(hotAlertThresholdC: 35, coldAlertThresholdC: 18);

      final heat = NotificationService.evaluateWeatherAlert(
        weather: makeWeather(temp: 37),
        settings: settings,
      );
      expect(heat?.signature, startsWith('heat_'));

      final cold = NotificationService.evaluateWeatherAlert(
        weather: makeWeather(temp: 14),
        settings: settings,
      );
      expect(cold?.signature, startsWith('cold_'));

      final rain = NotificationService.evaluateWeatherAlert(
        weather: makeWeather(temp: 25, main: 'Rain', icon: '10d'),
        settings: settings,
      );
      expect(rain?.signature, startsWith('rain_'));

      final storm = NotificationService.evaluateWeatherAlert(
        weather: makeWeather(temp: 25, main: 'Thunderstorm', icon: '11d'),
        settings: settings,
      );
      expect(storm?.signature, startsWith('storm_'));
    });

    test('respects disabled notification setting', () {
      final alert = NotificationService.evaluateWeatherAlert(
        weather: makeWeather(temp: 42),
        settings: const AppSettings(notificationsEnabled: false),
      );
      expect(alert, isNull);
    });
  });
}
