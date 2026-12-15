import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/controllers/settings_controller.dart';
import 'package:weather_app/models/air_quality_model.dart';
import 'package:weather_app/models/app_settings.dart';
import 'package:weather_app/models/weather_bundle.dart';
import 'package:weather_app/models/weather_model.dart';
import 'package:weather_app/screens/home_screen.dart';
import 'package:weather_app/screens/location_list_screen.dart';
import 'package:weather_app/screens/settings_screen.dart';
import 'package:weather_app/services/storage_service.dart';
import 'package:weather_app/services/weather_service.dart';
import 'package:weather_app/utils/forecast_processor.dart';

class _FakeWeatherService extends WeatherService {
  final WeatherBundle? bundleToReturn;
  final WeatherErrorType? errorToThrow;

  _FakeWeatherService({this.bundleToReturn, this.errorToThrow})
      : super(apiKey: 'fake');

  @override
  Future<WeatherBundle> fetchWeatherBundle({
    double? lat,
    double? lon,
    String lang = 'vi',
  }) async {
    if (errorToThrow != null) {
      throw WeatherException(errorToThrow!, 'Simulated failure');
    }
    return bundleToReturn!;
  }

  @override
  Future<WeatherModel> getWeather({
    double? lat,
    double? lon,
    String lang = 'vi',
  }) async {
    if (errorToThrow != null) {
      throw WeatherException(errorToThrow!, 'Simulated failure');
    }
    return bundleToReturn!.current;
  }
}

WeatherBundle _sampleBundle() {
  final current = WeatherModel(
    cityName: 'Hà Nội',
    country: 'VN',
    lat: 21.0285,
    lon: 105.8542,
    temperature: 30.0,
    feelsLike: 33.0,
    tempMin: 26.0,
    tempMax: 32.0,
    mainCondition: 'Clear',
    description: 'trời quang',
    iconCode: '01d',
    humidity: 68,
    windSpeed: 3.4,
    windDeg: 135,
    pressure: 1010,
    visibility: 10000,
    clouds: 10,
    timestampUtc: DateTime.utc(2026, 1, 10, 5, 0),
    timezoneOffsetSeconds: 25200,
    sunriseUtc: DateTime.utc(2026, 1, 9, 23, 30),
    sunsetUtc: DateTime.utc(2026, 1, 10, 10, 30),
  );

  final tomorrowPoints = [
    current.copyWith(
      timestampUtc: DateTime.utc(2026, 1, 11, 0, 0),
      temperature: 22.0,
      tempMin: 22.0,
      tempMax: 22.0,
    ),
    current.copyWith(
      timestampUtc: DateTime.utc(2026, 1, 11, 6, 0),
      temperature: 29.0,
      tempMin: 29.0,
      tempMax: 29.0,
    ),
    current.copyWith(
      timestampUtc: DateTime.utc(2026, 1, 11, 12, 0),
      temperature: 24.0,
      tempMin: 24.0,
      tempMax: 24.0,
    ),
  ];

  return ForecastProcessor.buildBundle(
    current: current,
    rawForecast: tomorrowPoints,
    airQuality: AirQualityModel(
      aqi: 2,
      pm25: 11.5,
      pm10: 19.2,
      o3: 54.0,
      no2: 12.1,
      co: 210.0,
      so2: 3.4,
      timestampUtc: DateTime.utc(2026, 1, 10, 5, 0),
    ),
    fetchedAtUtc: DateTime.utc(2026, 1, 10, 5, 0),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('HomeScreen renders weather, metrics, AQI and toggles Dual-View', (tester) async {
    final fakeService = _FakeWeatherService(bundleToReturn: _sampleBundle());
    final storage = StorageService();
    final settingsController = SettingsController(storageService: storage);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          weatherService: fakeService,
          storageService: storage,
          settingsController: settingsController,
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Hà Nội'), findsOneWidget);
    expect(find.text('30°'), findsWidgets);
    expect(find.text('Chất lượng không khí (AQI)'), findsOneWidget);
    expect(find.text('Xem báo cáo nhiều ngày'), findsOneWidget);

    // Switch to Multi-Day List View
    await tester.ensureVisible(find.text('Xem báo cáo nhiều ngày'));
    await tester.tap(find.text('Xem báo cáo nhiều ngày'));
    await tester.pumpAndSettle();

    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Quay lại'), findsOneWidget);

    // Tap Back to return to Swipe View
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết khí tượng'), findsOneWidget);
  });

  testWidgets('HomeScreen shows actionable ErrorView for deniedForever without hiding header', (tester) async {
    final fakeService = _FakeWeatherService(
      errorToThrow: WeatherErrorType.permissionDeniedForever,
    );
    final storage = StorageService();
    final settingsController = SettingsController(storageService: storage);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          weatherService: fakeService,
          storageService: storage,
          settingsController: settingsController,
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Quyền vị trí bị từ chối vĩnh viễn'), findsOneWidget);
    expect(find.text('Mở Cài đặt quyền'), findsOneWidget);
    expect(find.text('Chọn trên bản đồ'), findsOneWidget);
    // Header buttons remain accessible
    expect(find.byIcon(Icons.map_outlined), findsWidgets);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
  });

  testWidgets('LocationListScreen dismissible delete removes item cleanly without crashing', (tester) async {
    final storage = StorageService();
    await storage.addLocation(
      SavedLocation(name: 'Hà Nội', country: 'VN', lat: 21.0285, lon: 105.8542),
    );

    final fakeService = _FakeWeatherService(bundleToReturn: _sampleBundle());

    await tester.pumpWidget(
      MaterialApp(
        home: LocationListScreen(
          weatherService: fakeService,
          storageService: storage,
          settings: const AppSettings(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Hà Nội, VN'), findsOneWidget);

    // Swipe right-to-left to dismiss
    await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
    await tester.pumpAndSettle();

    // Must not crash, item removed, Undo SnackBar visible, and empty view appears
    expect(find.text('Hà Nội, VN'), findsNothing);
    expect(find.text('Hoàn tác'), findsOneWidget);
    expect(find.textContaining('Chưa có địa điểm nào'), findsOneWidget);
  });

  testWidgets('SettingsScreen switches language between Vietnamese and English live', (tester) async {
    final storage = StorageService();
    final controller = SettingsController(storageService: storage);

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          settingsController: controller,
          storageService: storage,
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Cài đặt'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(controller.settings.languageCode, 'en');
  });
}
