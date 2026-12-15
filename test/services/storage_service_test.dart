import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/models/app_settings.dart';
import 'package:weather_app/models/weather_model.dart';
import 'package:weather_app/services/storage_service.dart';
import 'package:weather_app/utils/forecast_processor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('StorageService saved locations', () {
    test('distinguishes same-named cities at different coordinates via coordinate ID', () async {
      final storage = StorageService();

      final parisFr = SavedLocation(name: 'Paris', country: 'FR', lat: 48.8566, lon: 2.3522);
      final parisUs = SavedLocation(name: 'Paris', country: 'US', lat: 33.6609, lon: -95.5555);

      expect(await storage.addLocation(parisFr), isTrue);
      expect(await storage.addLocation(parisUs), isTrue);
      // Duplicate coordinate should not be re-added
      expect(await storage.addLocation(parisFr), isFalse);

      final loaded = await storage.getSavedLocations();
      expect(loaded.length, 2);

      await storage.removeLocationById(parisFr.id);
      final remaining = await storage.getSavedLocations();
      expect(remaining.length, 1);
      expect(remaining.first.country, 'US');
    });

    test('recovers safely from corrupted JSON without throwing', () async {
      SharedPreferences.setMockInitialValues({
        'saved_locations': '{corrupt json!!!',
      });
      final storage = StorageService();
      final list = await storage.getSavedLocations();
      expect(list, isEmpty);
    });
  });

  group('StorageService settings & offline cache', () {
    test('persists and restores AppSettings', () async {
      final storage = StorageService();
      const custom = AppSettings(
        temperatureUnit: TemperatureUnit.fahrenheit,
        windSpeedUnit: WindSpeedUnit.kilometersPerHour,
        languageCode: 'en',
        notificationsEnabled: false,
        hotAlertThresholdC: 38.0,
        coldAlertThresholdC: 12.0,
        rainAlertEnabled: false,
        alertIntervalHours: 3,
      );

      await storage.saveSettings(custom);
      final loaded = await storage.loadSettings();

      expect(loaded.temperatureUnit, TemperatureUnit.fahrenheit);
      expect(loaded.windSpeedUnit, WindSpeedUnit.kilometersPerHour);
      expect(loaded.languageCode, 'en');
      expect(loaded.notificationsEnabled, isFalse);
      expect(loaded.hotAlertThresholdC, 38.0);
      expect(loaded.coldAlertThresholdC, 12.0);
      expect(loaded.alertIntervalHours, 3);
    });

    test('saves, loads, and clears offline weather cache', () async {
      final storage = StorageService();
      final current = WeatherModel(
        cityName: 'Da Nang',
        country: 'VN',
        lat: 16.0544,
        lon: 108.2022,
        temperature: 28.0,
        feelsLike: 30.0,
        tempMin: 26.0,
        tempMax: 31.0,
        mainCondition: 'Clear',
        iconCode: '01d',
        humidity: 70,
        windSpeed: 3.1,
        windDeg: 90,
        timestampUtc: DateTime.utc(2026, 1, 10, 5, 0),
        timezoneOffsetSeconds: 25200,
      );

      final bundle = ForecastProcessor.buildBundle(
        current: current,
        rawForecast: const [],
        fetchedAtUtc: DateTime.utc(2026, 1, 10, 5, 0),
      );

      await storage.saveWeatherCache(bundle);
      final cached = await storage.loadWeatherCache(lat: 16.0544, lon: 108.2022);
      expect(cached, isNotNull);
      expect(cached!.isFromCache, isTrue);
      expect(cached.current.cityName, 'Da Nang');

      await storage.clearWeatherCache();
      expect(await storage.loadWeatherCache(), isNull);
    });
  });
}
