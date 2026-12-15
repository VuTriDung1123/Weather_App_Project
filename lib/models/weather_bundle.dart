import 'air_quality_model.dart';
import 'weather_model.dart';

class DailyForecast {
  final String dateKey; // YYYY-MM-DD in city local timezone
  final WeatherModel representative;
  final double tempMin;
  final double tempMax;
  final double maxPop; // 0.0..1.0
  final int avgHumidity;
  final List<WeatherModel> hourly;

  const DailyForecast({
    required this.dateKey,
    required this.representative,
    required this.tempMin,
    required this.tempMax,
    required this.maxPop,
    required this.avgHumidity,
    required this.hourly,
  });
}

class WeatherBundle {
  final WeatherModel current;
  final List<WeatherModel> rawForecast;
  final List<DailyForecast> dailyForecasts;
  final List<WeatherModel> hourly24h;
  final AirQualityModel? airQuality;
  final DateTime fetchedAtUtc;
  final bool isFromCache;

  const WeatherBundle({
    required this.current,
    required this.rawForecast,
    required this.dailyForecasts,
    required this.hourly24h,
    this.airQuality,
    required this.fetchedAtUtc,
    this.isFromCache = false,
  });

  WeatherBundle copyWith({
    bool? isFromCache,
  }) {
    return WeatherBundle(
      current: current,
      rawForecast: rawForecast,
      dailyForecasts: dailyForecasts,
      hourly24h: hourly24h,
      airQuality: airQuality,
      fetchedAtUtc: fetchedAtUtc,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }

  Map<String, dynamic> toCacheJson() => {
        'current': current.toCacheJson(),
        'rawForecast': rawForecast.map((e) => e.toCacheJson()).toList(),
        'airQuality': airQuality?.toCacheJson(),
        'fetchedAtUtcMs': fetchedAtUtc.toUtc().millisecondsSinceEpoch,
      };
}
