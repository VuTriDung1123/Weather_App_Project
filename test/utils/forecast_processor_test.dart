import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/config/app_config.dart';
import 'package:weather_app/models/weather_model.dart';
import 'package:weather_app/utils/forecast_processor.dart';

WeatherModel _makePoint({
  required DateTime utc,
  required double temp,
  required int tzOffset,
  String icon = '01d',
  double pop = 0.0,
}) {
  return WeatherModel(
    cityName: 'Hanoi',
    country: 'VN',
    lat: 21.0285,
    lon: 105.8542,
    temperature: temp,
    feelsLike: temp,
    tempMin: temp,
    tempMax: temp,
    mainCondition: 'Clear',
    description: 'clear sky',
    iconCode: icon,
    humidity: 60,
    windSpeed: 3.0,
    windDeg: 90,
    pop: pop,
    timestampUtc: utc,
    timezoneOffsetSeconds: tzOffset,
  );
}

void main() {
  group('ForecastProcessor timezone & aggregation', () {
    test('selects future day representative closest to 12:00 CITY LOCAL time (UTC+7), not 12:00 UTC', () {
      const vietnamOffset = 7 * 3600; // UTC+7
      // Current time: 2026-01-10 02:30 UTC -> 2026-01-10 09:30 Vietnam
      final current = _makePoint(
        utc: DateTime.utc(2026, 1, 10, 2, 30),
        temp: 24.0,
        tzOffset: vietnamOffset,
      );

      // Forecast points for tomorrow (2026-01-11 in Vietnam):
      // 2026-01-10 18:00 UTC = 2026-01-11 01:00 VN (temp 18)
      // 2026-01-11 00:00 UTC = 2026-01-11 07:00 VN (temp 20)
      // 2026-01-11 06:00 UTC = 2026-01-11 13:00 VN (temp 30, daytime icon 01d) <-- closest to 12:00 VN!
      // 2026-01-11 12:00 UTC = 2026-01-11 19:00 VN (temp 23, night icon 01n) <-- old bug picked this!
      final forecast = [
        _makePoint(utc: DateTime.utc(2026, 1, 10, 6, 0), temp: 27.0, tzOffset: vietnamOffset),
        _makePoint(utc: DateTime.utc(2026, 1, 10, 12, 0), temp: 22.0, tzOffset: vietnamOffset, icon: '01n'),
        _makePoint(utc: DateTime.utc(2026, 1, 10, 18, 0), temp: 18.0, tzOffset: vietnamOffset, icon: '01n'),
        _makePoint(utc: DateTime.utc(2026, 1, 11, 0, 0), temp: 20.0, tzOffset: vietnamOffset, icon: '02d'),
        _makePoint(utc: DateTime.utc(2026, 1, 11, 6, 0), temp: 30.0, tzOffset: vietnamOffset, icon: '01d', pop: 0.4),
        _makePoint(utc: DateTime.utc(2026, 1, 11, 12, 0), temp: 23.0, tzOffset: vietnamOffset, icon: '01n'),
      ];

      final bundle = ForecastProcessor.buildBundle(
        current: current,
        rawForecast: forecast,
        fetchedAtUtc: DateTime.utc(2026, 1, 10, 2, 30),
      );

      expect(bundle.dailyForecasts.length, 2);
      final tomorrow = bundle.dailyForecasts[1];
      expect(tomorrow.dateKey, '2026-01-11');
      // Must pick 13:00 VN (06:00 UTC, 30°C, 01d), NOT 19:00 VN (12:00 UTC, 01n)!
      expect(tomorrow.representative.iconCode, '01d');
      expect(tomorrow.representative.temperature, 30.0);
      expect(tomorrow.tempMin, 18.0);
      expect(tomorrow.tempMax, 30.0);
      expect(tomorrow.maxPop, 0.4);
    });

    test('produces continuous 24h forecast aligned to whole :00 hours crossing midnight', () {
      const nyOffset = -5 * 3600; // UTC-5
      // 2026-01-10 21:37 local NY = 2026-01-11 02:37 UTC
      final current = _makePoint(
        utc: DateTime.utc(2026, 1, 11, 2, 37),
        temp: 5.0,
        tzOffset: nyOffset,
      );

      final forecast = <WeatherModel>[];
      for (int h = 3; h <= 30; h += 3) {
        forecast.add(
          _makePoint(
            utc: DateTime.utc(2026, 1, 11, 0, 0).add(Duration(hours: h)),
            temp: 5.0 + h * 0.2,
            tzOffset: nyOffset,
          ),
        );
      }

      final bundle = ForecastProcessor.buildBundle(
        current: current,
        rawForecast: forecast,
        fetchedAtUtc: DateTime.utc(2026, 1, 11, 2, 37),
      );

      // Slot 0 = current (21:37), slots 1..24 = 22:00, 23:00, 00:00, ..., 21:00 next day
      expect(bundle.hourly24h.length, 25);
      for (int i = 1; i < bundle.hourly24h.length; i++) {
        expect(bundle.hourly24h[i].cityLocalTime.minute, 0);
        expect(bundle.hourly24h[i].cityLocalTime.second, 0);
      }
      expect(bundle.hourly24h[1].cityLocalTime.hour, 22);
      expect(bundle.hourly24h[3].cityLocalTime.hour, 0); // Crossed midnight!
    });
  });

  group('AppConfig security sanitization', () {
    test('redacts appid and token query parameters from error strings', () {
      const rawError =
          'ClientException: Connection failed, uri=https://api.openweathermap.org/data/2.5/weather?lat=21.0&lon=105.8&appid=supersecretkey123456&units=metric';
      final sanitized = AppConfig.sanitizeSensitiveData(rawError);
      expect(sanitized.contains('supersecretkey123456'), isFalse);
      expect(sanitized.contains('appid=***REDACTED***'), isTrue);
    });
  });
}
