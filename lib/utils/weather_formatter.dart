import 'package:intl/intl.dart';
import '../models/app_settings.dart';

class WeatherFormatter {
  WeatherFormatter._();

  static double convertTemp(double celsius, TemperatureUnit unit) {
    if (unit == TemperatureUnit.fahrenheit) {
      return celsius * 9.0 / 5.0 + 32.0;
    }
    return celsius;
  }

  static String formatTemp(
    double celsius,
    TemperatureUnit unit, {
    bool showUnitLetter = false,
  }) {
    final value = convertTemp(celsius, unit).round();
    if (!showUnitLetter) return '$value°';
    return unit == TemperatureUnit.fahrenheit ? '$value°F' : '$value°C';
  }

  static String formatWind(double metersPerSecond, WindSpeedUnit unit) {
    if (unit == WindSpeedUnit.kilometersPerHour) {
      final kmh = metersPerSecond * 3.6;
      return '${kmh.toStringAsFixed(1)} km/h';
    }
    return '${metersPerSecond.toStringAsFixed(1)} m/s';
  }

  static String formatWindCompact(double metersPerSecond, WindSpeedUnit unit) {
    if (unit == WindSpeedUnit.kilometersPerHour) {
      return '${(metersPerSecond * 3.6).round()} km/h';
    }
    return '${metersPerSecond.round()} m/s';
  }

  static String formatVisibility(int meters, {required bool isVi}) {
    if (meters <= 0) return '--';
    if (meters >= 1000) {
      final km = meters / 1000.0;
      return km == km.roundToDouble()
          ? '${km.round()} km'
          : '${km.toStringAsFixed(1)} km';
    }
    return '$meters m';
  }

  static String formatHourMinute(DateTime wallClock) {
    return DateFormat('HH:mm').format(wallClock);
  }

  static String formatShortDate(DateTime wallClock) {
    return DateFormat('dd/MM').format(wallClock);
  }

  static String formatUtcOffset(int offsetSeconds) {
    final sign = offsetSeconds >= 0 ? '+' : '-';
    final absSec = offsetSeconds.abs();
    final hours = absSec ~/ 3600;
    final mins = (absSec % 3600) ~/ 60;
    if (mins == 0) return 'UTC$sign$hours';
    return 'UTC$sign$hours:${mins.toString().padLeft(2, '0')}';
  }

  static String formatWeekday(DateTime wallClock, {required bool isVi}) {
    if (!isVi) {
      const enDays = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];
      return enDays[wallClock.weekday - 1];
    }
    const viDays = [
      'Thứ Hai',
      'Thứ Ba',
      'Thứ Tư',
      'Thứ Năm',
      'Thứ Sáu',
      'Thứ Bảy',
      'Chủ Nhật',
    ];
    return viDays[wallClock.weekday - 1];
  }

  static String formatFullDate(DateTime wallClock, {required bool isVi}) {
    final weekday = formatWeekday(wallClock, isVi: isVi);
    if (isVi) {
      return '$weekday, ${wallClock.day} Tháng ${wallClock.month}';
    }
    const enMonths = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '$weekday, ${wallClock.day} ${enMonths[wallClock.month - 1]}';
  }

  static String capitalizeFirst(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }
}
