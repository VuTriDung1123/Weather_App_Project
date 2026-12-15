import 'package:flutter/material.dart';

class AssetHelper {
  AssetHelper._();

  static String getLocalIconPath(String iconCode) {
    switch (iconCode) {
      case '01d': // Trời quang (Ban ngày)
        return 'assets/icons/sun.png';
      case '01n': // Trời quang (Ban đêm)
        return 'assets/icons/crescent-moon.png';
      case '02d':
      case '02n': // Ít mây
        return 'assets/icons/cloudy.png';
      case '03d':
      case '03n': // Mây rải rác
      case '04d':
      case '04n': // Nhiều mây
      case '50d':
      case '50n': // Sương mù
        return 'assets/icons/overcast.png';
      case '09d':
      case '09n': // Mưa rào
        return 'assets/icons/rainy-day.png';
      case '10d':
      case '10n': // Mưa vừa / Mưa kèm mây
        return 'assets/icons/cloudy_and_rain.png';
      case '11d':
      case '11n': // Dông, sấm sét
        return 'assets/icons/storm.png';
      case '13d':
      case '13n': // Tuyết rơi
        return 'assets/icons/snow.png';
      default:
        return 'assets/icons/sun.png';
    }
  }

  static String? getThermometerIcon(
    double temperatureC, {
    double hotThresholdC = 35.0,
    double coldThresholdC = 18.0,
  }) {
    if (temperatureC >= hotThresholdC) {
      return 'assets/icons/hot.png';
    }
    if (temperatureC <= coldThresholdC) {
      return 'assets/icons/cold.png';
    }
    return null;
  }

  static bool isNightIcon(String iconCode) => iconCode.endsWith('n');

  static LinearGradient getBackgroundGradient(String iconCode) {
    if (isNightIcon(iconCode)) {
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
      );
    }
    if (iconCode.startsWith('09') ||
        iconCode.startsWith('10') ||
        iconCode.startsWith('11')) {
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF4B79A1), Color(0xFF283E51)],
      );
    }
    return const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF2980B9), Color(0xFF6DD5FA)],
    );
  }

  /// Converts a compass degree (any integer, including negative or >= 360)
  /// safely into an 8-point direction label.
  static String getWindDirection(int deg, {bool isVi = true}) {
    const viDirs = [
      'Bắc (N)',
      'Đông Bắc (NE)',
      'Đông (E)',
      'Đông Nam (SE)',
      'Nam (S)',
      'Tây Nam (SW)',
      'Tây (W)',
      'Tây Bắc (NW)',
    ];
    const enDirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];

    final normalized = ((deg % 360) + 360) % 360;
    final index = (((normalized + 22.5) % 360) ~/ 45) % 8;
    return isVi ? viDirs[index] : enDirs[index];
  }

  static Color getAqiColor(int aqi) {
    switch (aqi) {
      case 1:
        return const Color(0xFF66BB6A);
      case 2:
        return const Color(0xFFAED581);
      case 3:
        return const Color(0xFFFFCA28);
      case 4:
        return const Color(0xFFFF7043);
      case 5:
        return const Color(0xFFEF5350);
      default:
        return Colors.white70;
    }
  }
}
