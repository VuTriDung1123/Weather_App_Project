import 'package:flutter/foundation.dart';

/// Application security & runtime configuration sourced from compile-time
/// `--dart-define` / `--dart-define-from-file=.env` values.
///
/// Using compile-time defines ensures `.env` is NEVER bundled as a plaintext
/// asset inside the compiled APK/AAB/IPA.
class AppConfig {
  AppConfig._();

  static const String appId = 'com.vutridung.weather_app';
  static const String osmUserAgent = 'com.vutridung.weather_app/1.0';

  /// OpenWeatherMap API key for direct client-side usage (Level 1).
  static const String _rawApiKey = String.fromEnvironment(
    'WEATHER_API_KEY',
    defaultValue: '',
  );

  /// Optional Backend Proxy base URL (Level 2 - Production recommended).
  /// Example: `https://weather-proxy.example.workers.dev`
  static const String _rawProxyBaseUrl = String.fromEnvironment(
    'WEATHER_PROXY_URL',
    defaultValue: '',
  );

  /// Optional shared token sent in `X-Proxy-Token` header when calling proxy.
  static const String _rawProxyToken = String.fromEnvironment(
    'WEATHER_PROXY_TOKEN',
    defaultValue: '',
  );

  static String get apiKey => _rawApiKey.trim();

  static String get proxyBaseUrl {
    final trimmed = _rawProxyBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static String get proxyToken => _rawProxyToken.trim();

  /// True when requests should route through the server-side proxy.
  static bool get useProxy =>
      proxyBaseUrl.isNotEmpty && proxyBaseUrl.startsWith('https://');

  /// True when either a valid HTTPS proxy URL or an API key is provided.
  static bool get isConfigured => useProxy || apiKey.isNotEmpty;

  /// Redacts API keys and tokens from any string before logging.
  static String sanitizeSensitiveData(Object? input) {
    var text = input?.toString() ?? '';
    if (text.isEmpty) return text;

    text = text.replaceAllMapped(
      RegExp(r'(appid=)[^&\s]+', caseSensitive: false),
      (m) => '${m.group(1)}***REDACTED***',
    );
    text = text.replaceAllMapped(
      RegExp(r'(token=)[^&\s]+', caseSensitive: false),
      (m) => '${m.group(1)}***REDACTED***',
    );
    if (apiKey.isNotEmpty) {
      text = text.replaceAll(apiKey, '***REDACTED***');
    }
    if (proxyToken.isNotEmpty) {
      text = text.replaceAll(proxyToken, '***REDACTED***');
    }
    return text;
  }

  /// Logs sanitized diagnostic messages only in debug builds.
  static void safeLog(String message, [Object? error]) {
    if (!kDebugMode) return;
    final cleanMessage = sanitizeSensitiveData(message);
    if (error != null) {
      debugPrint('[WeatherApp] $cleanMessage: ${sanitizeSensitiveData(error)}');
    } else {
      debugPrint('[WeatherApp] $cleanMessage');
    }
  }
}
