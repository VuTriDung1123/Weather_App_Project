import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_app/services/weather_service.dart';

void main() {
  group('WeatherService', () {
    test('routes through Level 2 proxy with X-Proxy-Token and omits appid', () async {
      Uri? capturedUri;
      Map<String, String>? capturedHeaders;

      final mockClient = MockClient((request) async {
        capturedUri = request.url;
        capturedHeaders = request.headers;
        return http.Response(
          jsonEncode({
            'name': 'Hanoi',
            'coord': {'lat': 21.02, 'lon': 105.85},
            'weather': [
              {'main': 'Clear', 'description': 'trời quang', 'icon': '01d'},
            ],
            'main': {'temp': 27.5, 'humidity': 65},
            'wind': {'speed': 2.5, 'deg': 90},
            'timezone': 25200,
            'dt': 1767938400,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = WeatherService(
        client: mockClient,
        proxyUrl: 'https://weather-proxy.example.workers.dev',
        proxyToken: 'my-secret-token',
      );

      final weather = await service.getWeather(lat: 21.02, lon: 105.85, lang: 'vi');

      expect(weather.cityName, 'Hanoi');
      expect(capturedUri?.host, 'weather-proxy.example.workers.dev');
      expect(capturedUri?.queryParameters.containsKey('appid'), isFalse);
      expect(capturedHeaders?['X-Proxy-Token'], 'my-secret-token');
    });

    test('throws WeatherErrorType.invalidCoordinates on out-of-range coordinates', () async {
      final service = WeatherService(
        client: MockClient((_) async => http.Response('{}', 200)),
        apiKey: 'dummy_key',
      );

      await expectLater(
        () => service.getWeather(lat: 120.0, lon: 10.0),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.type,
            'type',
            WeatherErrorType.invalidCoordinates,
          ),
        ),
      );
    });

    test('maps HTTP 401 to invalidApiKey and 429 to rateLimited', () async {
      final service401 = WeatherService(
        client: MockClient((_) async => http.Response('Unauthorized', 401)),
        apiKey: 'bad_key',
      );
      await expectLater(
        () => service401.getWeather(lat: 10.0, lon: 106.0),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.type,
            'type',
            WeatherErrorType.invalidApiKey,
          ),
        ),
      );

      final service429 = WeatherService(
        client: MockClient((_) async => http.Response('Rate limited', 429)),
        apiKey: 'valid_key',
      );
      await expectLater(
        () => service429.getWeather(lat: 10.0, lon: 106.0),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.type,
            'type',
            WeatherErrorType.rateLimited,
          ),
        ),
      );
    });

    test('fetchWeatherBundle succeeds even when optional AQI request fails', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path.contains('air_pollution')) {
          return http.Response('Service unavailable', 503);
        }
        if (request.url.path.contains('forecast')) {
          return http.Response(
            jsonEncode({
              'city': {'name': 'Hanoi', 'country': 'VN', 'timezone': 25200},
              'list': [
                {
                  'dt': 1767949200,
                  'main': {'temp': 28.0, 'humidity': 62},
                  'weather': [
                    {'main': 'Clouds', 'description': 'ít mây', 'icon': '02d'},
                  ],
                  'wind': {'speed': 3.0, 'deg': 120},
                  'pop': 0.2,
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({
            'name': 'Hanoi',
            'coord': {'lat': 21.02, 'lon': 105.85},
            'weather': [
              {'main': 'Clear', 'description': 'trời quang', 'icon': '01d'},
            ],
            'main': {'temp': 27.0, 'humidity': 65},
            'wind': {'speed': 2.5, 'deg': 90},
            'timezone': 25200,
            'dt': 1767938400,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = WeatherService(client: mockClient, apiKey: 'test_key');
      final bundle = await service.fetchWeatherBundle(lat: 21.02, lon: 105.85);

      expect(bundle.current.cityName, 'Hanoi');
      expect(bundle.airQuality, isNull);
      expect(bundle.dailyForecasts, isNotEmpty);
    });

    test('searchCities parses Geocoding results', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode([
            {
              'name': 'Hanoi',
              'local_names': {'vi': 'Hà Nội'},
              'country': 'VN',
              'lat': 21.0294,
              'lon': 105.8544,
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = WeatherService(client: mockClient, apiKey: 'test_key');
      final results = await service.searchCities('Hanoi');

      expect(results.length, 1);
      expect(results.first.displayName(preferVietnamese: true), 'Hà Nội, VN');
      expect(results.first.displayName(preferVietnamese: false), 'Hanoi, VN');
    });
  });
}
