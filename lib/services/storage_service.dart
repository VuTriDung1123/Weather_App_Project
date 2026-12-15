import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/air_quality_model.dart';
import '../models/app_settings.dart';
import '../models/saved_location.dart';
import '../models/weather_bundle.dart';
import '../models/weather_model.dart';
import '../utils/forecast_processor.dart';

export '../models/saved_location.dart';

class StorageService {
  static const String _keyLocations = 'saved_locations';
  static const String _keySettings = 'app_settings_v1';
  static const String _keyCachePrefix = 'weather_cache_';
  static const String _keyLastCacheKey = 'weather_last_cache_key';
  static const String _keyLastAlertMs = 'bg_last_alert_ms';
  static const String _keyLastAlertSignature = 'bg_last_alert_sig';

  /// Returns all saved locations, safely migrating legacy records without `id`.
  Future<List<SavedLocation>> getSavedLocations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_keyLocations);
      if (jsonString == null || jsonString.isEmpty) return [];

      final decoded = jsonDecode(jsonString);
      if (decoded is! List) return [];

      final result = <SavedLocation>[];
      final seenIds = <String>{};
      for (final entry in decoded) {
        if (entry is Map) {
          try {
            final loc = SavedLocation.fromJson(Map<String, dynamic>.from(entry));
            if (seenIds.add(loc.id)) {
              result.add(loc);
            }
          } catch (e) {
            AppConfig.safeLog('Skipping corrupted saved location entry', e);
          }
        }
      }
      return result;
    } catch (e) {
      AppConfig.safeLog('Failed to load saved locations', e);
      return [];
    }
  }

  /// Adds a location if its coordinate-based ID is not already present.
  /// Returns `true` if added, `false` if already exists.
  Future<bool> addLocation(SavedLocation location) async {
    final currentList = await getSavedLocations();
    if (currentList.any((e) => e.id == location.id)) return false;

    currentList.add(location);
    await saveLocations(currentList);
    return true;
  }

  /// Removes a location by its unique [id] (falls back to matching legacy [name]).
  Future<void> removeLocationById(String id) async {
    final currentList = await getSavedLocations();
    currentList.removeWhere((e) => e.id == id);
    await saveLocations(currentList);
  }

  /// Legacy compatibility wrapper.
  Future<void> removeLocation(String nameOrId) async {
    final currentList = await getSavedLocations();
    currentList.removeWhere((e) => e.id == nameOrId || e.name == nameOrId);
    await saveLocations(currentList);
  }

  /// Persists the complete ordered list of saved locations.
  Future<void> saveLocations(List<SavedLocation> list) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(list.map((e) => e.toJson()).toList());
    await prefs.setString(_keyLocations, jsonString);
  }

  // -------------------- APP SETTINGS --------------------

  Future<AppSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keySettings);
      if (raw == null || raw.isEmpty) return const AppSettings();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const AppSettings();
      return AppSettings.fromJson(Map<String, dynamic>.from(decoded));
    } catch (e) {
      AppConfig.safeLog('Failed to load app settings', e);
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySettings, jsonEncode(settings.toJson()));
  }

  // -------------------- OFFLINE WEATHER CACHE --------------------

  static String buildCacheKey(double lat, double lon) =>
      '$_keyCachePrefix${lat.toStringAsFixed(2)}_${lon.toStringAsFixed(2)}';

  Future<void> saveWeatherCache(WeatherBundle bundle) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = buildCacheKey(bundle.current.lat, bundle.current.lon);
      final encoded = jsonEncode(bundle.toCacheJson());
      await prefs.setString(key, encoded);
      await prefs.setString(_keyLastCacheKey, key);
    } catch (e) {
      AppConfig.safeLog('Failed to save weather cache', e);
    }
  }

  Future<WeatherBundle?> loadWeatherCache({double? lat, double? lon}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? key;
      if (lat != null && lon != null) {
        key = buildCacheKey(lat, lon);
      } else {
        key = prefs.getString(_keyLastCacheKey);
      }
      if (key == null) return null;

      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return null;

      return _decodeCachedBundle(raw);
    } catch (e) {
      AppConfig.safeLog('Failed to load weather cache', e);
      return null;
    }
  }

  Future<void> clearWeatherCache() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs
        .getKeys()
        .where((k) => k.startsWith(_keyCachePrefix) || k == _keyLastCacheKey)
        .toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
  }

  WeatherBundle? _decodeCachedBundle(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    final map = Map<String, dynamic>.from(decoded);

    final currentMap = map['current'];
    if (currentMap is! Map) return null;
    final current = WeatherModel.fromCacheJson(Map<String, dynamic>.from(currentMap));

    final rawForecastList = <WeatherModel>[];
    if (map['rawForecast'] is List) {
      for (final item in map['rawForecast'] as List) {
        if (item is Map) {
          rawForecastList.add(
            WeatherModel.fromCacheJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    AirQualityModel? aqi;
    if (map['airQuality'] is Map) {
      aqi = AirQualityModel.fromCacheJson(
        Map<String, dynamic>.from(map['airQuality'] as Map),
      );
    }

    final fetchedMs = (map['fetchedAtUtcMs'] as num?)?.round() ??
        DateTime.now().toUtc().millisecondsSinceEpoch;
    final fetchedAtUtc = DateTime.fromMillisecondsSinceEpoch(fetchedMs, isUtc: true);

    return ForecastProcessor.buildBundle(
      current: current,
      rawForecast: rawForecastList,
      airQuality: aqi,
      fetchedAtUtc: fetchedAtUtc,
      isFromCache: true,
    );
  }

  // -------------------- BACKGROUND ALERT COOLDOWN --------------------

  Future<({DateTime? timestampUtc, String? signature})> getLastAlertMeta() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_keyLastAlertMs);
      final sig = prefs.getString(_keyLastAlertSignature);
      return (
        timestampUtc: ms != null
            ? DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)
            : null,
        signature: sig,
      );
    } catch (_) {
      return (timestampUtc: null, signature: null);
    }
  }

  Future<void> saveLastAlertMeta(DateTime timestampUtc, String signature) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyLastAlertMs, timestampUtc.toUtc().millisecondsSinceEpoch);
    await prefs.setString(_keyLastAlertSignature, signature);
  }
}
