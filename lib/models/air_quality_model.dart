class AirQualityModel {
  /// OpenWeatherMap AQI scale: 1 = Good, 2 = Fair, 3 = Moderate, 4 = Poor, 5 = Very Poor.
  final int aqi;
  final double pm25;
  final double pm10;
  final double o3;
  final double no2;
  final double co;
  final double so2;
  final DateTime timestampUtc;

  const AirQualityModel({
    required this.aqi,
    required this.pm25,
    required this.pm10,
    required this.o3,
    required this.no2,
    required this.co,
    required this.so2,
    required this.timestampUtc,
  });

  static double _toDouble(dynamic value) {
    if (value is num && value.isFinite) return value.toDouble();
    return 0.0;
  }

  static int _toInt(dynamic value, [int fallback = 1]) {
    if (value is int) return value;
    if (value is num && value.isFinite) return value.round();
    return fallback;
  }

  factory AirQualityModel.fromApiJson(Map<String, dynamic> json) {
    final list = json['list'];
    if (list is! List || list.isEmpty || list.first is! Map) {
      throw const FormatException('Empty air pollution response');
    }
    final first = Map<String, dynamic>.from(list.first as Map);
    final main = first['main'] is Map
        ? Map<String, dynamic>.from(first['main'] as Map)
        : const <String, dynamic>{};
    final comp = first['components'] is Map
        ? Map<String, dynamic>.from(first['components'] as Map)
        : const <String, dynamic>{};
    final dtSec = _toInt(first['dt'], -1);

    return AirQualityModel(
      aqi: _toInt(main['aqi'], 1).clamp(1, 5),
      pm25: _toDouble(comp['pm2_5']),
      pm10: _toDouble(comp['pm10']),
      o3: _toDouble(comp['o3']),
      no2: _toDouble(comp['no2']),
      co: _toDouble(comp['co']),
      so2: _toDouble(comp['so2']),
      timestampUtc: dtSec > 0
          ? DateTime.fromMillisecondsSinceEpoch(dtSec * 1000, isUtc: true)
          : DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toCacheJson() => {
        'aqi': aqi,
        'pm25': pm25,
        'pm10': pm10,
        'o3': o3,
        'no2': no2,
        'co': co,
        'so2': so2,
        'timestampUtcMs': timestampUtc.toUtc().millisecondsSinceEpoch,
      };

  factory AirQualityModel.fromCacheJson(Map<String, dynamic> json) {
    final tsMs = _toInt(
      json['timestampUtcMs'],
      DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    return AirQualityModel(
      aqi: _toInt(json['aqi'], 1).clamp(1, 5),
      pm25: _toDouble(json['pm25']),
      pm10: _toDouble(json['pm10']),
      o3: _toDouble(json['o3']),
      no2: _toDouble(json['no2']),
      co: _toDouble(json['co']),
      so2: _toDouble(json['so2']),
      timestampUtc: DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true),
    );
  }
}
