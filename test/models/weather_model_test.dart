import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/models/air_quality_model.dart';
import 'package:weather_app/models/weather_model.dart';

void main() {
  group('WeatherModel.fromJson', () {
    test('parses complete OpenWeatherMap current weather payload', () {
      final json = {
        'coord': {'lon': 105.8542, 'lat': 21.0285},
        'weather': [
          {
            'id': 801,
            'main': 'Clouds',
            'description': 'mây thưa',
            'icon': '02d',
          },
        ],
        'main': {
          'temp': 29.6,
          'feels_like': 33.1,
          'temp_min': 28.0,
          'temp_max': 31.2,
          'pressure': 1009,
          'humidity': 74,
        },
        'visibility': 10000,
        'wind': {'speed': 3.5, 'deg': 135.4},
        'clouds': {'all': 20},
        'dt': 1767938400,
        'sys': {
          'country': 'VN',
          'sunrise': 1767915000,
          'sunset': 1767954600,
        },
        'timezone': 25200,
        'name': 'Hanoi',
      };

      final model = WeatherModel.fromJson(json);

      expect(model.cityName, 'Hanoi');
      expect(model.country, 'VN');
      expect(model.temperature, 29.6);
      expect(model.feelsLike, 33.1);
      expect(model.tempMin, 28.0);
      expect(model.tempMax, 31.2);
      expect(model.humidity, 74);
      expect(model.windSpeed, 3.5);
      expect(model.windDeg, 135);
      expect(model.pressure, 1009);
      expect(model.visibility, 10000);
      expect(model.timezoneOffsetSeconds, 25200);
      expect(model.sunriseUtc, isNotNull);
      expect(model.sunsetUtc, isNotNull);
    });

    test('handles missing wind, empty weather array, and empty city name safely', () {
      final json = {
        'weather': <dynamic>[],
        'main': {'temp': 22},
        'name': '',
      };

      final model = WeatherModel.fromJson(
        json,
        fallbackLat: 16.05,
        fallbackLon: 108.2,
      );

      expect(model.temperature, 22.0);
      expect(model.feelsLike, 22.0);
      expect(model.mainCondition, 'Unknown');
      expect(model.iconCode, '01d');
      expect(model.windSpeed, 0.0);
      expect(model.windDeg, 0);
      expect(model.displayCityName, '16.05°N, 108.20°E');
    });

    test('roundtrips through cache JSON cleanly', () {
      final original = WeatherModel(
        cityName: 'Tokyo',
        country: 'JP',
        lat: 35.68,
        lon: 139.76,
        temperature: 14.5,
        feelsLike: 13.8,
        tempMin: 11.0,
        tempMax: 16.0,
        mainCondition: 'Clear',
        description: 'trời quang',
        iconCode: '01n',
        humidity: 55,
        windSpeed: 4.2,
        windDeg: 315,
        pressure: 1018,
        visibility: 10000,
        clouds: 5,
        pop: 0.15,
        timestampUtc: DateTime.utc(2026, 1, 10, 12, 0),
        timezoneOffsetSeconds: 32400,
        sunriseUtc: DateTime.utc(2026, 1, 9, 21, 50),
        sunsetUtc: DateTime.utc(2026, 1, 10, 7, 45),
      );

      final restored = WeatherModel.fromCacheJson(original.toCacheJson());

      expect(restored.cityName, original.cityName);
      expect(restored.country, original.country);
      expect(restored.temperature, original.temperature);
      expect(restored.timezoneOffsetSeconds, original.timezoneOffsetSeconds);
      expect(restored.timestampUtc, original.timestampUtc);
      expect(restored.sunriseUtc, original.sunriseUtc);
      expect(restored.sunsetUtc, original.sunsetUtc);
      expect(restored.pop, original.pop);
    });
  });

  group('AirQualityModel', () {
    test('parses OpenWeatherMap air pollution payload and roundtrips cache', () {
      final json = {
        'list': [
          {
            'main': {'aqi': 2},
            'components': {
              'co': 250.3,
              'no2': 14.2,
              'o3': 68.1,
              'so2': 4.1,
              'pm2_5': 12.8,
              'pm10': 21.4,
            },
            'dt': 1767938400,
          },
        ],
      };

      final aqi = AirQualityModel.fromApiJson(json);
      expect(aqi.aqi, 2);
      expect(aqi.pm25, 12.8);
      expect(aqi.pm10, 21.4);

      final restored = AirQualityModel.fromCacheJson(aqi.toCacheJson());
      expect(restored.aqi, 2);
      expect(restored.o3, 68.1);
    });
  });
}
