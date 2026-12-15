import 'dart:math' as math;
import '../models/air_quality_model.dart';
import '../models/weather_bundle.dart';
import '../models/weather_model.dart';

/// Pure, timezone-aware weather forecast processor.
///
/// Fixes all UTC vs. device-local mismatches by converting every timestamp into
/// the target city's local wall-clock time via `timezoneOffsetSeconds`.
class ForecastProcessor {
  ForecastProcessor._();

  /// Converts a UTC DateTime into the city's wall-clock time (stored as UTC so
  /// formatting never applies the device's local timezone offset).
  static DateTime toCityLocal(DateTime utcTime, int timezoneOffsetSeconds) {
    return utcTime.toUtc().add(Duration(seconds: timezoneOffsetSeconds));
  }

  /// Formats `YYYY-MM-DD` from a wall-clock DateTime.
  static String formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Builds a complete [WeatherBundle] from raw current weather, 3-hourly
  /// forecast entries, and optional air quality data.
  static WeatherBundle buildBundle({
    required WeatherModel current,
    required List<WeatherModel> rawForecast,
    AirQualityModel? airQuality,
    DateTime? fetchedAtUtc,
    bool isFromCache = false,
  }) {
    final tzOffset = current.timezoneOffsetSeconds;
    final nowUtc = (fetchedAtUtc ?? current.timestampUtc).toUtc();

    // Ensure every forecast point carries the city's consistent timezone offset & name
    final normalizedForecast = rawForecast
        .map(
          (item) => item.copyWith(
            cityName: item.cityName.isEmpty ? current.cityName : item.cityName,
            country: item.country.isEmpty ? current.country : item.country,
            timezoneOffsetSeconds: tzOffset,
            sunriseUtc: item.sunriseUtc ?? current.sunriseUtc,
            sunsetUtc: item.sunsetUtc ?? current.sunsetUtc,
          ),
        )
        .toList()
      ..sort((a, b) => a.timestampUtc.compareTo(b.timestampUtc));

    // Anchor current snapshot at actual UTC fetch time (or API dt if more recent)
    final anchorUtc =
        current.timestampUtc.isAfter(nowUtc) ? current.timestampUtc : nowUtc;
    final currentAnchored = current.copyWith(timestampUtc: anchorUtc);
    final todayKey = formatDateKey(toCityLocal(anchorUtc, tzOffset));

    // 1) Build continuous 24-hour forecast forward from `anchorUtc` aligned to whole hours
    final hourly24h = buildContinuousHourly24h(
      current: currentAnchored,
      forecast: normalizedForecast,
    );

    // 2) Group raw points by city local date key
    final Map<String, List<WeatherModel>> grouped = {};
    grouped[todayKey] = [currentAnchored];

    for (final item in normalizedForecast) {
      final key = formatDateKey(toCityLocal(item.timestampUtc, tzOffset));
      // Ignore stale forecast entries belonging to yesterday in the city's local timezone
      if (key.compareTo(todayKey) < 0) continue;
      grouped.putIfAbsent(key, () => []).add(item);
    }

    final sortedKeys = grouped.keys.toList()..sort();
    final List<DailyForecast> dailyList = [];

    for (final key in sortedKeys) {
      final rawDayPoints = grouped[key]!
        ..sort((a, b) => a.timestampUtc.compareTo(b.timestampUtc));

      // Skip trailing incomplete last day with only 1–2 early-morning slots
      if (key != todayKey && rawDayPoints.length < 3) continue;

      final hourlyForDay = key == todayKey
          ? hourly24h
          : interpolateWholeHours(rawDayPoints);

      // Compute accurate daily Min / Max / Max POP / Avg Humidity across all points of the day
      double minT = rawDayPoints.first.tempMin;
      double maxT = rawDayPoints.first.tempMax;
      double maxPop = 0.0;
      int humiditySum = 0;

      for (final p in rawDayPoints) {
        minT = math.min(minT, math.min(p.temperature, p.tempMin));
        maxT = math.max(maxT, math.max(p.temperature, p.tempMax));
        maxPop = math.max(maxPop, p.pop);
        humiditySum += p.humidity;
      }
      final avgHumidity = (humiditySum / rawDayPoints.length).round().clamp(0, 100);

      // Representative weather: Today uses live current weather; future days pick slot closest to 12:00 CITY LOCAL time
      final WeatherModel rep;
      if (key == todayKey) {
        rep = currentAnchored.copyWith(
          tempMin: minT,
          tempMax: maxT,
          pop: maxPop,
        );
      } else {
        rep = _pickClosestToLocalNoon(rawDayPoints, tzOffset).copyWith(
          tempMin: minT,
          tempMax: maxT,
          pop: maxPop,
        );
      }

      dailyList.add(
        DailyForecast(
          dateKey: key,
          representative: rep,
          tempMin: minT,
          tempMax: maxT,
          maxPop: maxPop,
          avgHumidity: avgHumidity,
          hourly: hourlyForDay,
        ),
      );
    }

    return WeatherBundle(
      current: currentAnchored,
      rawForecast: normalizedForecast,
      dailyForecasts: dailyList,
      hourly24h: hourly24h,
      airQuality: airQuality,
      fetchedAtUtc: nowUtc,
      isFromCache: isFromCache,
    );
  }

  /// Builds a clean 24-hour sequence starting with [current], followed by
  /// whole-hour (`:00`) interpolated points over the next 24 hours.
  static List<WeatherModel> buildContinuousHourly24h({
    required WeatherModel current,
    required List<WeatherModel> forecast,
  }) {
    final anchorUtc = current.timestampUtc.toUtc();
    final futurePoints = forecast
        .where((e) => e.timestampUtc.isAfter(anchorUtc))
        .toList()
      ..sort((a, b) => a.timestampUtc.compareTo(b.timestampUtc));

    if (futurePoints.isEmpty) return [current];

    // Timeline knots: [current, ...futurePoints]
    final knots = <WeatherModel>[current, ...futurePoints];

    // Next whole UTC hour strictly after anchorUtc (in UTC, whole hours also
    // align with whole local hours for standard integer-hour timezones, and we
    // align explicitly in city local time for half-hour offsets like India UTC+5:30).
    final offset = Duration(seconds: current.timezoneOffsetSeconds);
    final localAnchor = anchorUtc.add(offset);
    final nextLocalWholeHour = DateTime.utc(
      localAnchor.year,
      localAnchor.month,
      localAnchor.day,
      localAnchor.hour,
    ).add(const Duration(hours: 1));

    final result = <WeatherModel>[current];
    for (int h = 0; h < 24; h++) {
      final targetLocal = nextLocalWholeHour.add(Duration(hours: h));
      final targetUtc = targetLocal.subtract(offset);

      // Stop if target exceeds the last available forecast knot
      if (targetUtc.isAfter(knots.last.timestampUtc)) break;

      final interpolated = _sampleAtUtc(knots, targetUtc);
      if (interpolated != null) {
        result.add(interpolated);
      }
    }

    return result;
  }

  /// Interpolates a day's forecast points onto clean whole hours (`:00`).
  static List<WeatherModel> interpolateWholeHours(List<WeatherModel> input) {
    if (input.isEmpty) return [];
    if (input.length == 1) return [input.first];

    final sorted = List<WeatherModel>.from(input)
      ..sort((a, b) => a.timestampUtc.compareTo(b.timestampUtc));

    final offset = Duration(seconds: sorted.first.timezoneOffsetSeconds);
    final startLocal = sorted.first.timestampUtc.toUtc().add(offset);
    final endLocal = sorted.last.timestampUtc.toUtc().add(offset);

    var cursorLocal = DateTime.utc(
      startLocal.year,
      startLocal.month,
      startLocal.day,
      startLocal.hour,
    );
    if (cursorLocal.isBefore(startLocal)) {
      cursorLocal = cursorLocal.add(const Duration(hours: 1));
    }

    final result = <WeatherModel>[];
    while (!cursorLocal.isAfter(endLocal)) {
      final targetUtc = cursorLocal.subtract(offset);
      final sampled = _sampleAtUtc(sorted, targetUtc);
      if (sampled != null) {
        result.add(sampled);
      }
      cursorLocal = cursorLocal.add(const Duration(hours: 1));
    }

    return result.isNotEmpty ? result : sorted;
  }

  static WeatherModel? _sampleAtUtc(
    List<WeatherModel> knots,
    DateTime targetUtc,
  ) {
    for (int i = 0; i < knots.length; i++) {
      if (knots[i].timestampUtc == targetUtc) {
        return knots[i];
      }
      if (i < knots.length - 1) {
        final a = knots[i];
        final b = knots[i + 1];
        if (!targetUtc.isBefore(a.timestampUtc) &&
            !targetUtc.isAfter(b.timestampUtc)) {
          final totalMs =
              b.timestampUtc.difference(a.timestampUtc).inMilliseconds;
          if (totalMs <= 0) return a;
          final fraction =
              targetUtc.difference(a.timestampUtc).inMilliseconds / totalMs;
          final nearest = fraction < 0.5 ? a : b;

          return a.copyWith(
            temperature: a.temperature + (b.temperature - a.temperature) * fraction,
            feelsLike: a.feelsLike + (b.feelsLike - a.feelsLike) * fraction,
            humidity:
                (a.humidity + (b.humidity - a.humidity) * fraction).round().clamp(0, 100),
            windSpeed: a.windSpeed + (b.windSpeed - a.windSpeed) * fraction,
            windDeg: _interpolateAngle(a.windDeg, b.windDeg, fraction),
            pressure: (a.pressure + (b.pressure - a.pressure) * fraction).round(),
            pop: (a.pop + (b.pop - a.pop) * fraction).clamp(0.0, 1.0),
            mainCondition: nearest.mainCondition,
            description: nearest.description,
            iconCode: nearest.iconCode,
            timestampUtc: targetUtc,
          );
        }
      }
    }
    return null;
  }

  /// Shortest-arc circular interpolation between two compass bearings (0..359).
  static int _interpolateAngle(int startDeg, int endDeg, double t) {
    final diff = ((endDeg - startDeg + 540) % 360) - 180;
    final result = (startDeg + diff * t).round();
    return ((result % 360) + 360) % 360;
  }

  /// Selects the forecast point closest to 12:00 (noon) in the city's local time.
  static WeatherModel _pickClosestToLocalNoon(
    List<WeatherModel> dayPoints,
    int timezoneOffsetSeconds,
  ) {
    WeatherModel best = dayPoints.first;
    int bestDiffMinutes = 1 << 30;

    for (final p in dayPoints) {
      final local = toCityLocal(p.timestampUtc, timezoneOffsetSeconds);
      final minutesFromMidnight = local.hour * 60 + local.minute;
      final diff = (minutesFromMidnight - 12 * 60).abs();
      if (diff < bestDiffMinutes) {
        bestDiffMinutes = diff;
        best = p;
      }
    }
    return best;
  }
}
