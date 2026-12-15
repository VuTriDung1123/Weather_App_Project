class WeatherModel {
  final String cityName;
  final String country;
  final double lat;
  final double lon;
  final double temperature;
  final double feelsLike;
  final double tempMin;
  final double tempMax;
  final String mainCondition;
  final String description;
  final String iconCode;
  final int humidity;
  final double windSpeed; // m/s
  final int windDeg; // 0..359
  final int pressure; // hPa
  final int visibility; // meters
  final int clouds; // %
  final double pop; // Probability of precipitation 0.0..1.0
  final DateTime timestampUtc;
  final int timezoneOffsetSeconds;
  final DateTime? sunriseUtc;
  final DateTime? sunsetUtc;

  const WeatherModel({
    required this.cityName,
    this.country = '',
    this.lat = 0.0,
    this.lon = 0.0,
    required this.temperature,
    required this.feelsLike,
    required this.tempMin,
    required this.tempMax,
    required this.mainCondition,
    this.description = '',
    required this.iconCode,
    required this.humidity,
    required this.windSpeed,
    required this.windDeg,
    this.pressure = 0,
    this.visibility = 0,
    this.clouds = 0,
    this.pop = 0.0,
    required this.timestampUtc,
    this.timezoneOffsetSeconds = 0,
    this.sunriseUtc,
    this.sunsetUtc,
  });

  /// Wall-clock time in the target city's timezone (represented as UTC DateTime
  /// so formatting never adds the device's local timezone offset).
  DateTime get cityLocalTime =>
      timestampUtc.toUtc().add(Duration(seconds: timezoneOffsetSeconds));

  /// Local sunrise wall-clock time in the target city's timezone.
  DateTime? get sunriseCityLocal =>
      sunriseUtc?.toUtc().add(Duration(seconds: timezoneOffsetSeconds));

  /// Local sunset wall-clock time in the target city's timezone.
  DateTime? get sunsetCityLocal =>
      sunsetUtc?.toUtc().add(Duration(seconds: timezoneOffsetSeconds));

  /// `YYYY-MM-DD` date key in the target city's local timezone.
  String get localDateKey {
    final dt = cityLocalTime;
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Convenience display name that falls back to coordinates when OpenWeatherMap
  /// returns an empty city name (e.g., open ocean or remote areas).
  String get displayCityName {
    final trimmed = cityName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final latDir = lat >= 0 ? 'N' : 'S';
    final lonDir = lon >= 0 ? 'E' : 'W';
    return '${lat.abs().toStringAsFixed(2)}°$latDir, ${lon.abs().toStringAsFixed(2)}°$lonDir';
  }

  /// Legacy ISO-like city local time string for compatibility.
  String? get time => cityLocalTime.toIso8601String();

  static double _toDouble(dynamic value, [double fallback = 0.0]) {
    if (value is num && value.isFinite) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return fallback;
  }

  static int _toInt(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num && value.isFinite) return value.round();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static DateTime _parseUnixSeconds(dynamic value, DateTime fallback) {
    final sec = _toInt(value, -1);
    if (sec <= 0) return fallback;
    return DateTime.fromMillisecondsSinceEpoch(sec * 1000, isUtc: true);
  }

  static Map<String, dynamic> _firstWeatherEntry(Map<String, dynamic> json) {
    final weatherList = json['weather'];
    if (weatherList is List && weatherList.isNotEmpty) {
      final first = weatherList.first;
      if (first is Map<String, dynamic>) return first;
      if (first is Map) return Map<String, dynamic>.from(first);
    }
    return const {};
  }

  /// Parses OpenWeatherMap `/data/2.5/weather` response safely.
  factory WeatherModel.fromJson(
    Map<String, dynamic> json, {
    double? fallbackLat,
    double? fallbackLon,
  }) {
    final main = json['main'] is Map
        ? Map<String, dynamic>.from(json['main'] as Map)
        : const <String, dynamic>{};
    final wind = json['wind'] is Map
        ? Map<String, dynamic>.from(json['wind'] as Map)
        : const <String, dynamic>{};
    final coord = json['coord'] is Map
        ? Map<String, dynamic>.from(json['coord'] as Map)
        : const <String, dynamic>{};
    final sys = json['sys'] is Map
        ? Map<String, dynamic>.from(json['sys'] as Map)
        : const <String, dynamic>{};
    final clouds = json['clouds'] is Map
        ? Map<String, dynamic>.from(json['clouds'] as Map)
        : const <String, dynamic>{};
    final weather = _firstWeatherEntry(json);

    final temp = _toDouble(main['temp']);
    final nowUtc = DateTime.now().toUtc();
    final sunriseSec = _toInt(sys['sunrise'], -1);
    final sunsetSec = _toInt(sys['sunset'], -1);

    return WeatherModel(
      cityName: (json['name'] ?? '').toString().trim(),
      country: (sys['country'] ?? '').toString().trim(),
      lat: _toDouble(coord['lat'], fallbackLat ?? 0.0),
      lon: _toDouble(coord['lon'], fallbackLon ?? 0.0),
      temperature: temp,
      feelsLike: _toDouble(main['feels_like'], temp),
      tempMin: _toDouble(main['temp_min'], temp),
      tempMax: _toDouble(main['temp_max'], temp),
      mainCondition: (weather['main'] ?? 'Unknown').toString(),
      description: (weather['description'] ?? '').toString(),
      iconCode: (weather['icon'] ?? '01d').toString(),
      humidity: _toInt(main['humidity']).clamp(0, 100),
      windSpeed: _toDouble(wind['speed']),
      windDeg: ((_toInt(wind['deg']) % 360) + 360) % 360,
      pressure: _toInt(main['pressure']),
      visibility: _toInt(json['visibility']),
      clouds: _toInt(clouds['all']).clamp(0, 100),
      pop: _toDouble(json['pop']).clamp(0.0, 1.0),
      timestampUtc: _parseUnixSeconds(json['dt'], nowUtc),
      timezoneOffsetSeconds: _toInt(json['timezone']),
      sunriseUtc: sunriseSec > 0
          ? DateTime.fromMillisecondsSinceEpoch(sunriseSec * 1000, isUtc: true)
          : null,
      sunsetUtc: sunsetSec > 0
          ? DateTime.fromMillisecondsSinceEpoch(sunsetSec * 1000, isUtc: true)
          : null,
    );
  }

  /// Parses an entry inside OpenWeatherMap `/data/2.5/forecast` (`list[]`).
  factory WeatherModel.fromForecastItemJson(
    Map<String, dynamic> item, {
    required String cityName,
    required String country,
    required double lat,
    required double lon,
    required int timezoneOffsetSeconds,
    DateTime? sunriseUtc,
    DateTime? sunsetUtc,
  }) {
    final main = item['main'] is Map
        ? Map<String, dynamic>.from(item['main'] as Map)
        : const <String, dynamic>{};
    final wind = item['wind'] is Map
        ? Map<String, dynamic>.from(item['wind'] as Map)
        : const <String, dynamic>{};
    final clouds = item['clouds'] is Map
        ? Map<String, dynamic>.from(item['clouds'] as Map)
        : const <String, dynamic>{};
    final weather = _firstWeatherEntry(item);

    final temp = _toDouble(main['temp']);
    DateTime parsedUtc = _parseUnixSeconds(item['dt'], DateTime.now().toUtc());
    if (item['dt'] == null && item['dt_txt'] is String) {
      final dtTxt = (item['dt_txt'] as String).replaceFirst(' ', 'T');
      parsedUtc = DateTime.tryParse('${dtTxt}Z')?.toUtc() ?? parsedUtc;
    }

    return WeatherModel(
      cityName: cityName,
      country: country,
      lat: lat,
      lon: lon,
      temperature: temp,
      feelsLike: _toDouble(main['feels_like'], temp),
      tempMin: _toDouble(main['temp_min'], temp),
      tempMax: _toDouble(main['temp_max'], temp),
      mainCondition: (weather['main'] ?? 'Unknown').toString(),
      description: (weather['description'] ?? '').toString(),
      iconCode: (weather['icon'] ?? '01d').toString(),
      humidity: _toInt(main['humidity']).clamp(0, 100),
      windSpeed: _toDouble(wind['speed']),
      windDeg: ((_toInt(wind['deg']) % 360) + 360) % 360,
      pressure: _toInt(main['pressure']),
      visibility: _toInt(item['visibility']),
      clouds: _toInt(clouds['all']).clamp(0, 100),
      pop: _toDouble(item['pop']).clamp(0.0, 1.0),
      timestampUtc: parsedUtc,
      timezoneOffsetSeconds: timezoneOffsetSeconds,
      sunriseUtc: sunriseUtc,
      sunsetUtc: sunsetUtc,
    );
  }

  /// Serializes cleanly for offline cache storage.
  Map<String, dynamic> toCacheJson() => {
        'cityName': cityName,
        'country': country,
        'lat': lat,
        'lon': lon,
        'temperature': temperature,
        'feelsLike': feelsLike,
        'tempMin': tempMin,
        'tempMax': tempMax,
        'mainCondition': mainCondition,
        'description': description,
        'iconCode': iconCode,
        'humidity': humidity,
        'windSpeed': windSpeed,
        'windDeg': windDeg,
        'pressure': pressure,
        'visibility': visibility,
        'clouds': clouds,
        'pop': pop,
        'timestampUtcMs': timestampUtc.toUtc().millisecondsSinceEpoch,
        'timezoneOffsetSeconds': timezoneOffsetSeconds,
        'sunriseUtcMs': sunriseUtc?.toUtc().millisecondsSinceEpoch,
        'sunsetUtcMs': sunsetUtc?.toUtc().millisecondsSinceEpoch,
      };

  /// Restores from offline cache JSON.
  factory WeatherModel.fromCacheJson(Map<String, dynamic> json) {
    final tsMs = _toInt(json['timestampUtcMs'], DateTime.now().toUtc().millisecondsSinceEpoch);
    final sunriseMs = json['sunriseUtcMs'] != null ? _toInt(json['sunriseUtcMs'], -1) : -1;
    final sunsetMs = json['sunsetUtcMs'] != null ? _toInt(json['sunsetUtcMs'], -1) : -1;

    return WeatherModel(
      cityName: (json['cityName'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      lat: _toDouble(json['lat']),
      lon: _toDouble(json['lon']),
      temperature: _toDouble(json['temperature']),
      feelsLike: _toDouble(json['feelsLike']),
      tempMin: _toDouble(json['tempMin']),
      tempMax: _toDouble(json['tempMax']),
      mainCondition: (json['mainCondition'] ?? 'Unknown').toString(),
      description: (json['description'] ?? '').toString(),
      iconCode: (json['iconCode'] ?? '01d').toString(),
      humidity: _toInt(json['humidity']),
      windSpeed: _toDouble(json['windSpeed']),
      windDeg: ((_toInt(json['windDeg']) % 360) + 360) % 360,
      pressure: _toInt(json['pressure']),
      visibility: _toInt(json['visibility']),
      clouds: _toInt(json['clouds']),
      pop: _toDouble(json['pop']),
      timestampUtc: DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true),
      timezoneOffsetSeconds: _toInt(json['timezoneOffsetSeconds']),
      sunriseUtc: sunriseMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(sunriseMs, isUtc: true)
          : null,
      sunsetUtc: sunsetMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(sunsetMs, isUtc: true)
          : null,
    );
  }

  WeatherModel copyWith({
    String? cityName,
    String? country,
    double? lat,
    double? lon,
    double? temperature,
    double? feelsLike,
    double? tempMin,
    double? tempMax,
    String? mainCondition,
    String? description,
    String? iconCode,
    int? humidity,
    double? windSpeed,
    int? windDeg,
    int? pressure,
    int? visibility,
    int? clouds,
    double? pop,
    DateTime? timestampUtc,
    int? timezoneOffsetSeconds,
    DateTime? sunriseUtc,
    DateTime? sunsetUtc,
  }) {
    return WeatherModel(
      cityName: cityName ?? this.cityName,
      country: country ?? this.country,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      temperature: temperature ?? this.temperature,
      feelsLike: feelsLike ?? this.feelsLike,
      tempMin: tempMin ?? this.tempMin,
      tempMax: tempMax ?? this.tempMax,
      mainCondition: mainCondition ?? this.mainCondition,
      description: description ?? this.description,
      iconCode: iconCode ?? this.iconCode,
      humidity: humidity ?? this.humidity,
      windSpeed: windSpeed ?? this.windSpeed,
      windDeg: windDeg ?? this.windDeg,
      pressure: pressure ?? this.pressure,
      visibility: visibility ?? this.visibility,
      clouds: clouds ?? this.clouds,
      pop: pop ?? this.pop,
      timestampUtc: timestampUtc ?? this.timestampUtc,
      timezoneOffsetSeconds: timezoneOffsetSeconds ?? this.timezoneOffsetSeconds,
      sunriseUtc: sunriseUtc ?? this.sunriseUtc,
      sunsetUtc: sunsetUtc ?? this.sunsetUtc,
    );
  }
}
