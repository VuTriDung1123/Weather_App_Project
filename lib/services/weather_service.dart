import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/air_quality_model.dart';
import '../models/weather_bundle.dart';
import '../models/weather_model.dart';
import '../utils/forecast_processor.dart';

enum WeatherErrorType {
  missingApiConfig,
  locationServiceDisabled,
  permissionDenied,
  permissionDeniedForever,
  invalidCoordinates,
  noInternet,
  timeout,
  invalidApiKey,
  rateLimited,
  serverError,
  unknown,
}

class WeatherException implements Exception {
  final WeatherErrorType type;
  final String technicalMessage;

  WeatherException(this.type, [String message = ''])
      : technicalMessage = AppConfig.sanitizeSensitiveData(message);

  @override
  String toString() => 'WeatherException($type: $technicalMessage)';
}

class GeocodingResult {
  final String name;
  final String? localNameVi;
  final String state;
  final String country;
  final double lat;
  final double lon;

  const GeocodingResult({
    required this.name,
    this.localNameVi,
    this.state = '',
    this.country = '',
    required this.lat,
    required this.lon,
  });

  String displayName({bool preferVietnamese = true}) {
    final primary =
        (preferVietnamese && localNameVi != null && localNameVi!.isNotEmpty)
            ? localNameVi!
            : name;
    final parts = <String>[
      primary,
      if (state.isNotEmpty && state.toLowerCase() != primary.toLowerCase())
        state,
      if (country.isNotEmpty) country,
    ];
    return parts.join(', ');
  }

  factory GeocodingResult.fromJson(Map<String, dynamic> json) {
    final localNames = json['local_names'] is Map
        ? Map<String, dynamic>.from(json['local_names'] as Map)
        : const <String, dynamic>{};

    return GeocodingResult(
      name: (json['name'] ?? '').toString().trim(),
      localNameVi: localNames['vi']?.toString().trim(),
      state: (json['state'] ?? '').toString().trim(),
      country: (json['country'] ?? '').toString().trim(),
      lat: (json['lat'] as num).toDouble(),
      lon: (json['lon'] as num).toDouble(),
    );
  }
}

class WeatherService {
  static const Duration _httpTimeout = Duration(seconds: 12);
  static const Duration _gpsTimeout = Duration(seconds: 12);

  final http.Client _client;
  final String? _overrideApiKey;
  final String? _overrideProxyUrl;
  final String? _overrideProxyToken;

  WeatherService({
    http.Client? client,
    String? apiKey,
    String? proxyUrl,
    String? proxyToken,
  })  : _client = client ?? http.Client(),
        _overrideApiKey = apiKey,
        _overrideProxyUrl = proxyUrl,
        _overrideProxyToken = proxyToken;

  String get _apiKey => (_overrideApiKey ?? AppConfig.apiKey).trim();

  String get _proxyUrl {
    final url = (_overrideProxyUrl ?? AppConfig.proxyBaseUrl).trim();
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  String get _proxyToken => (_overrideProxyToken ?? AppConfig.proxyToken).trim();

  bool get _useProxy =>
      _proxyUrl.isNotEmpty && _proxyUrl.startsWith('https://');

  void _ensureConfigured() {
    if (!_useProxy && _apiKey.isEmpty) {
      throw WeatherException(
        WeatherErrorType.missingApiConfig,
        'Missing WEATHER_API_KEY and WEATHER_PROXY_URL',
      );
    }
  }

  void _validateCoordinates(double lat, double lon) {
    if (!lat.isFinite || !lon.isFinite || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      throw WeatherException(
        WeatherErrorType.invalidCoordinates,
        'Coordinates out of bounds: ($lat, $lon)',
      );
    }
  }

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (_useProxy && _proxyToken.isNotEmpty) {
      headers['X-Proxy-Token'] = _proxyToken;
    }
    return headers;
  }

  Uri _buildWeatherUri(String endpoint, Map<String, String> params) {
    if (_useProxy) {
      final base = Uri.parse('$_proxyUrl/$endpoint');
      return base.replace(queryParameters: params);
    }
    final allParams = <String, String>{
      ...params,
      'appid': _apiKey,
    };
    final path = endpoint == 'geo'
        ? '/geo/1.0/direct'
        : '/data/2.5/$endpoint';
    return Uri.https('api.openweathermap.org', path, allParams);
  }

  Future<dynamic> _getJson(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: _buildHeaders())
          .timeout(_httpTimeout);

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw WeatherException(
          WeatherErrorType.invalidApiKey,
          'HTTP ${response.statusCode}',
        );
      }
      if (response.statusCode == 429) {
        throw WeatherException(
          WeatherErrorType.rateLimited,
          'HTTP 429 Too Many Requests',
        );
      }
      throw WeatherException(
        WeatherErrorType.serverError,
        'HTTP ${response.statusCode}',
      );
    } on WeatherException {
      rethrow;
    } on TimeoutException catch (e) {
      throw WeatherException(WeatherErrorType.timeout, e.toString());
    } on SocketException catch (e) {
      throw WeatherException(WeatherErrorType.noInternet, e.message);
    } on http.ClientException catch (e) {
      throw WeatherException(
        WeatherErrorType.noInternet,
        AppConfig.sanitizeSensitiveData(e.message),
      );
    } on FormatException catch (e) {
      throw WeatherException(WeatherErrorType.serverError, e.message);
    } catch (e) {
      throw WeatherException(
        WeatherErrorType.unknown,
        AppConfig.sanitizeSensitiveData(e),
      );
    }
  }

  /// Resolves either explicit coordinates or obtains the user's current GPS position once.
  Future<({double lat, double lon})> resolveCoordinates({
    double? lat,
    double? lon,
  }) async {
    if (lat != null && lon != null) {
      _validateCoordinates(lat, lon);
      return (lat: lat, lon: lon);
    }
    final position = await determinePosition();
    _validateCoordinates(position.latitude, position.longitude);
    return (lat: position.latitude, lon: position.longitude);
  }

  /// Fetches current weather, 5-day/3-hour forecast, and optional Air Quality
  /// in parallel after resolving GPS only ONCE.
  Future<WeatherBundle> fetchWeatherBundle({
    double? lat,
    double? lon,
    String lang = 'vi',
  }) async {
    _ensureConfigured();
    final coords = await resolveCoordinates(lat: lat, lon: lon);
    final normalizedLang = (lang == 'en' || lang == 'vi') ? lang : 'vi';

    final currentFuture = getWeather(
      lat: coords.lat,
      lon: coords.lon,
      lang: normalizedLang,
    );
    final forecastFuture = getForecast(
      lat: coords.lat,
      lon: coords.lon,
      lang: normalizedLang,
    );
    // Air quality is non-critical: never fail main weather view if AQI endpoint errors
    final aqiFuture = getAirQuality(
      lat: coords.lat,
      lon: coords.lon,
    ).catchError((Object e) {
      AppConfig.safeLog('Optional AQI fetch failed', e);
      return null;
    });

    final results = await Future.wait<Object?>([
      currentFuture,
      forecastFuture,
      aqiFuture,
    ]);

    final current = results[0]! as WeatherModel;
    final rawForecast = results[1]! as List<WeatherModel>;
    final aqi = results[2] as AirQualityModel?;

    return ForecastProcessor.buildBundle(
      current: current,
      rawForecast: rawForecast,
      airQuality: aqi,
      fetchedAtUtc: DateTime.now().toUtc(),
      isFromCache: false,
    );
  }

  /// Fetches current weather for explicit coordinates or current GPS position.
  Future<WeatherModel> getWeather({
    double? lat,
    double? lon,
    String lang = 'vi',
  }) async {
    _ensureConfigured();
    final coords = await resolveCoordinates(lat: lat, lon: lon);
    final normalizedLang = (lang == 'en' || lang == 'vi') ? lang : 'vi';

    final uri = _buildWeatherUri('weather', {
      'lat': coords.lat.toString(),
      'lon': coords.lon.toString(),
      'units': 'metric',
      'lang': normalizedLang,
    });

    final data = await _getJson(uri);
    if (data is! Map<String, dynamic>) {
      throw WeatherException(WeatherErrorType.serverError, 'Invalid JSON object');
    }

    return WeatherModel.fromJson(
      data,
      fallbackLat: coords.lat,
      fallbackLon: coords.lon,
    );
  }

  /// Fetches 5-day / 3-hour forecast entries with full timezone & city metadata.
  Future<List<WeatherModel>> getForecast({
    double? lat,
    double? lon,
    String lang = 'vi',
  }) async {
    _ensureConfigured();
    final coords = await resolveCoordinates(lat: lat, lon: lon);
    final normalizedLang = (lang == 'en' || lang == 'vi') ? lang : 'vi';

    final uri = _buildWeatherUri('forecast', {
      'lat': coords.lat.toString(),
      'lon': coords.lon.toString(),
      'units': 'metric',
      'lang': normalizedLang,
    });

    final data = await _getJson(uri);
    if (data is! Map<String, dynamic>) {
      throw WeatherException(WeatherErrorType.serverError, 'Invalid forecast JSON');
    }

    final city = data['city'] is Map
        ? Map<String, dynamic>.from(data['city'] as Map)
        : const <String, dynamic>{};
    final cityName = (city['name'] ?? '').toString().trim();
    final country = (city['country'] ?? '').toString().trim();
    final timezoneOffset = (city['timezone'] as num?)?.round() ?? 0;
    final sunriseSec = (city['sunrise'] as num?)?.round() ?? -1;
    final sunsetSec = (city['sunset'] as num?)?.round() ?? -1;
    final sunriseUtc = sunriseSec > 0
        ? DateTime.fromMillisecondsSinceEpoch(sunriseSec * 1000, isUtc: true)
        : null;
    final sunsetUtc = sunsetSec > 0
        ? DateTime.fromMillisecondsSinceEpoch(sunsetSec * 1000, isUtc: true)
        : null;

    final rawList = data['list'];
    if (rawList is! List) return const [];

    return rawList
        .whereType<Map>()
        .map(
          (item) => WeatherModel.fromForecastItemJson(
            Map<String, dynamic>.from(item),
            cityName: cityName,
            country: country,
            lat: coords.lat,
            lon: coords.lon,
            timezoneOffsetSeconds: timezoneOffset,
            sunriseUtc: sunriseUtc,
            sunsetUtc: sunsetUtc,
          ),
        )
        .toList();
  }

  /// Fetches OpenWeatherMap Air Pollution Index (free tier).
  Future<AirQualityModel?> getAirQuality({
    required double lat,
    required double lon,
  }) async {
    _ensureConfigured();
    _validateCoordinates(lat, lon);

    final uri = _buildWeatherUri('air_pollution', {
      'lat': lat.toString(),
      'lon': lon.toString(),
    });

    final data = await _getJson(uri);
    if (data is! Map<String, dynamic>) return null;
    return AirQualityModel.fromApiJson(data);
  }

  /// Searches global cities by name via OpenWeatherMap Direct Geocoding API.
  Future<List<GeocodingResult>> searchCities(
    String query, {
    int limit = 5,
  }) async {
    _ensureConfigured();
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];

    final uri = _buildWeatherUri('geo', {
      'q': trimmed,
      'limit': limit.clamp(1, 10).toString(),
    });

    final data = await _getJson(uri);
    if (data is! List) return const [];

    return data
        .whereType<Map>()
        .map((e) => GeocodingResult.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.name.isNotEmpty)
        .toList();
  }

  /// Checks location services & runtime permissions and fetches current GPS coordinates
  /// with timeout + last-known-position fallback.
  Future<Position> determinePosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw WeatherException(
        WeatherErrorType.locationServiceDisabled,
        'Location services are disabled',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw WeatherException(
          WeatherErrorType.permissionDenied,
          'Location permission denied',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw WeatherException(
        WeatherErrorType.permissionDeniedForever,
        'Location permission permanently denied',
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: _gpsTimeout,
        ),
      ).timeout(_gpsTimeout);
    } on TimeoutException {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) return lastKnown;
      throw WeatherException(
        WeatherErrorType.timeout,
        'GPS position fix timed out',
      );
    } catch (e) {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) return lastKnown;
      throw WeatherException(
        WeatherErrorType.unknown,
        AppConfig.sanitizeSensitiveData(e),
      );
    }
  }
}
