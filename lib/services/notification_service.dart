import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:workmanager/workmanager.dart';
import '../config/app_config.dart';
import '../models/app_settings.dart';
import '../models/weather_model.dart';
import '../utils/home_widget_utils.dart';
import '../utils/weather_formatter.dart';
import 'storage_service.dart';
import 'weather_service.dart';

const String kWeatherCheckTaskKey = 'weatherAlertPeriodicTask';
const String kWeatherCheckUniqueName = 'weather_alert_periodic_v2';

class WeatherAlertPayload {
  final String signature;
  final String title;
  final String body;

  const WeatherAlertPayload({
    required this.signature,
    required this.title,
    required this.body,
  });
}

/// Top-level entry point executed by Android WorkManager in a separate background isolate.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (!AppConfig.isConfigured) {
        return true;
      }

      final storage = StorageService();
      final settings = await storage.loadSettings();

      // Determine target location: primary saved location (index 0) or last cached location
      double? lat;
      double? lon;
      String? savedName;

      final savedLocations = await storage.getSavedLocations();
      if (savedLocations.isNotEmpty) {
        lat = savedLocations.first.lat;
        lon = savedLocations.first.lon;
        savedName = savedLocations.first.displayName;
      } else {
        final lastCached = await storage.loadWeatherCache();
        if (lastCached != null) {
          lat = lastCached.current.lat;
          lon = lastCached.current.lon;
          savedName = lastCached.current.displayCityName;
        }
      }

      if (lat == null || lon == null) {
        return true;
      }

      final weatherService = WeatherService();
      final weather = await weatherService.getWeather(
        lat: lat,
        lon: lon,
        lang: settings.languageCode,
      );

      // Keep Android Home Screen Widget up-to-date even in the background
      final displayWeather = (savedName != null &&
              savedName.isNotEmpty &&
              weather.cityName.isEmpty)
          ? weather.copyWith(cityName: savedName)
          : weather;
      await HomeWidgetUtils.updateWidget(displayWeather, settings: settings);

      if (!settings.notificationsEnabled) {
        return true;
      }

      final alert = NotificationService.evaluateWeatherAlert(
        weather: displayWeather,
        settings: settings,
      );
      if (alert == null) {
        return true;
      }

      // Cooldown check: do not repeat the same alert within 3 hours
      final nowUtc = DateTime.now().toUtc();
      final lastMeta = await storage.getLastAlertMeta();
      if (lastMeta.timestampUtc != null &&
          lastMeta.signature == alert.signature &&
          nowUtc.difference(lastMeta.timestampUtc!) < const Duration(hours: 3)) {
        return true;
      }

      // CRITICAL FIX (BUG-01): Initialize plugin INSIDE background isolate and AWAIT show()
      await NotificationService.ensurePluginInitialized();
      await NotificationService.showNotification(
        alert.title,
        alert.body,
        id: NotificationService.alertNotificationId,
      );
      await storage.saveLastAlertMeta(nowUtc, alert.signature);
    } catch (e) {
      AppConfig.safeLog('Background weather task failed', e);
    }

    return true;
  });
}

class NotificationService {
  NotificationService._();

  static const int alertNotificationId = 1001;
  static const int testNotificationId = 1002;
  static const String _channelId = 'weather_alerts_channel';
  static const String _channelName = 'Weather Alerts';

  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static bool _pluginInitialized = false;

  static bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Pure alert evaluation logic (unit-testable).
  /// Returns `null` when weather is normal so users are NEVER spammed.
  static WeatherAlertPayload? evaluateWeatherAlert({
    required WeatherModel weather,
    required AppSettings settings,
  }) {
    if (!settings.notificationsEnabled) return null;

    final isVi = settings.isVietnamese;
    final city = weather.displayCityName;
    final tempStr = WeatherFormatter.formatTemp(
      weather.temperature,
      settings.temperatureUnit,
      showUnitLetter: true,
    );
    final condition = weather.description.isNotEmpty
        ? WeatherFormatter.capitalizeFirst(weather.description)
        : weather.mainCondition;
    final lowerMain = weather.mainCondition.toLowerCase();
    final isStorm = weather.iconCode.startsWith('11') ||
        lowerMain.contains('thunderstorm') ||
        lowerMain.contains('squall');
    final isRain = weather.iconCode.startsWith('09') ||
        weather.iconCode.startsWith('10') ||
        lowerMain.contains('rain') ||
        lowerMain.contains('drizzle');

    if (settings.rainAlertEnabled && isStorm) {
      return WeatherAlertPayload(
        signature: 'storm_${weather.localDateKey}',
        title: isVi ? '⛈️ Cảnh báo dông bão tại $city' : '⛈️ Storm Alert in $city',
        body: isVi
            ? '$tempStr • $condition. Hạn chế di chuyển ngoài trời!'
            : '$tempStr • $condition. Stay indoors and stay safe!',
      );
    }

    if (weather.temperature >= settings.hotAlertThresholdC) {
      return WeatherAlertPayload(
        signature: 'heat_${weather.localDateKey}',
        title: isVi ? '🥵 Cảnh báo nắng nóng tại $city' : '🥵 Heat Alert in $city',
        body: isVi
            ? 'Nhiệt độ hiện tại $tempStr ($condition). Nhớ uống đủ nước và che chắn nắng!'
            : 'Current temperature is $tempStr ($condition). Stay hydrated and avoid direct sun!',
      );
    }

    if (weather.temperature <= settings.coldAlertThresholdC) {
      return WeatherAlertPayload(
        signature: 'cold_${weather.localDateKey}',
        title: isVi ? '🥶 Cảnh báo trời lạnh tại $city' : '🥶 Cold Alert in $city',
        body: isVi
            ? 'Nhiệt độ hiện tại $tempStr ($condition). Nhớ mặc ấm khi ra ngoài!'
            : 'Current temperature is $tempStr ($condition). Dress warmly before heading out!',
      );
    }

    if (settings.rainAlertEnabled && isRain) {
      return WeatherAlertPayload(
        signature: 'rain_${weather.localDateKey}',
        title: isVi ? '🌧️ Cảnh báo mưa tại $city' : '🌧️ Rain Alert in $city',
        body: isVi
            ? '$tempStr • $condition. Nhớ mang theo áo mưa hoặc ô!'
            : '$tempStr • $condition. Don\'t forget your umbrella!',
      );
    }

    return null;
  }

  /// Ensures the local notifications plugin is initialized in the current isolate.
  static Future<void> ensurePluginInitialized() async {
    if (!_isMobilePlatform || _pluginInitialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _notifications.initialize(initSettings);
    _pluginInitialized = true;
  }

  /// Initializes notification plugin and WorkManager on startup (main isolate).
  static Future<void> initialize() async {
    if (!_isMobilePlatform) return;

    await ensurePluginInitialized();
    await Workmanager().initialize(callbackDispatcher);
  }

  /// Requests Android 13+ (API 33+) / iOS notification runtime permission.
  static Future<bool> requestNotificationPermission() async {
    if (!_isMobilePlatform) return false;
    try {
      final status = await Permission.notification.status;
      if (status.isGranted) return true;
      final result = await Permission.notification.request();
      return result.isGranted;
    } catch (e) {
      AppConfig.safeLog('Notification permission check failed', e);
      return false;
    }
  }

  /// Registers or cancels the periodic background weather check based on user settings.
  static Future<void> scheduleWeatherCheck({AppSettings? settings}) async {
    if (!_isMobilePlatform) return;
    final effectiveSettings = settings ?? await StorageService().loadSettings();

    if (!effectiveSettings.notificationsEnabled) {
      await Workmanager().cancelByUniqueName(kWeatherCheckUniqueName);
      return;
    }

    final intervalHours = effectiveSettings.alertIntervalHours.clamp(1, 24);
    await Workmanager().registerPeriodicTask(
      kWeatherCheckUniqueName,
      kWeatherCheckTaskKey,
      frequency: Duration(hours: intervalHours),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );
  }

  /// Displays a notification using an idempotent channel & ID.
  static Future<void> showNotification(
    String title,
    String body, {
    int id = alertNotificationId,
  }) async {
    if (!_isMobilePlatform) return;
    await ensurePluginInitialized();

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Cảnh báo thời tiết khắc nghiệt định kỳ',
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails();
    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );

    await _notifications.show(id, title, body, details);
  }
}
