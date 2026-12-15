import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/air_quality_model.dart';
import '../models/app_settings.dart';
import '../models/weather_model.dart';
import '../utils/app_strings.dart';
import '../utils/asset_helper.dart';
import '../utils/weather_formatter.dart';

class WeatherMetricsGrid extends StatelessWidget {
  final WeatherModel weather;
  final AirQualityModel? airQuality;
  final AppSettings settings;
  final bool showAirQuality;

  const WeatherMetricsGrid({
    super.key,
    required this.weather,
    this.airQuality,
    required this.settings,
    this.showAirQuality = true,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(settings.languageCode);
    final windDir = AssetHelper.getWindDirection(
      weather.windDeg,
      isVi: settings.isVietnamese,
    );
    final sunriseStr = weather.sunriseCityLocal != null
        ? WeatherFormatter.formatHourMinute(weather.sunriseCityLocal!)
        : '--:--';
    final sunsetStr = weather.sunsetCityLocal != null
        ? WeatherFormatter.formatHourMinute(weather.sunsetCityLocal!)
        : '--:--';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.weatherDetails,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            _MetricCard(
              icon: Icons.thermostat_outlined,
              label: strings.feelsLike,
              value: WeatherFormatter.formatTemp(
                weather.feelsLike,
                settings.temperatureUnit,
                showUnitLetter: true,
              ),
              subtitle:
                  '${WeatherFormatter.formatTemp(weather.tempMin, settings.temperatureUnit)} / ${WeatherFormatter.formatTemp(weather.tempMax, settings.temperatureUnit)}',
            ),
            _MetricCard(
              icon: Icons.water_drop_outlined,
              iconColor: Colors.lightBlueAccent,
              label: strings.humidity,
              value: '${weather.humidity}%',
              subtitle: '${strings.clouds}: ${weather.clouds}%',
            ),
            _MetricCard(
              icon: Icons.air,
              label: strings.wind,
              value: WeatherFormatter.formatWind(
                weather.windSpeed,
                settings.windSpeedUnit,
              ),
              subtitleWidget: Row(
                children: [
                  Transform.rotate(
                    angle: (weather.windDeg * math.pi) / 180.0,
                    child: const Icon(
                      Icons.navigation,
                      size: 13,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      windDir,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _MetricCard(
              icon: Icons.speed_outlined,
              label: strings.pressure,
              value: weather.pressure > 0 ? '${weather.pressure} hPa' : '--',
              subtitle:
                  '${strings.visibility}: ${WeatherFormatter.formatVisibility(weather.visibility, isVi: settings.isVietnamese)}',
            ),
            _MetricCard(
              icon: Icons.wb_twilight,
              iconColor: Colors.amberAccent,
              label: strings.sunrise,
              value: sunriseStr,
            ),
            _MetricCard(
              icon: Icons.nights_stay_outlined,
              iconColor: Colors.orangeAccent,
              label: strings.sunset,
              value: sunsetStr,
            ),
          ],
        ),
        if (showAirQuality && airQuality != null) ...[
          const SizedBox(height: 12),
          _AqiCard(aqi: airQuality!, strings: strings),
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String? subtitle;
  final Widget? subtitleWidget;

  const _MetricCard({
    required this.icon,
    this.iconColor = Colors.white70,
    required this.label,
    required this.value,
    this.subtitle,
    this.subtitleWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (subtitleWidget != null) ...[
            const SizedBox(height: 2),
            subtitleWidget!,
          ] else if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}

class _AqiCard extends StatelessWidget {
  final AirQualityModel aqi;
  final AppStrings strings;

  const _AqiCard({
    required this.aqi,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = AssetHelper.getAqiColor(aqi.aqi);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.eco_outlined, color: Colors.white70, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    strings.airQuality,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: badgeColor),
                ),
                child: Text(
                  '${aqi.aqi}/5 • ${strings.aqiLabel(aqi.aqi)}',
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _PollutantChip(label: 'PM2.5', value: aqi.pm25),
              _PollutantChip(label: 'PM10', value: aqi.pm10),
              _PollutantChip(label: 'O₃', value: aqi.o3),
              _PollutantChip(label: 'NO₂', value: aqi.no2),
            ],
          ),
        ],
      ),
    );
  }
}

class _PollutantChip extends StatelessWidget {
  final String label;
  final double value;

  const _PollutantChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          value.toStringAsFixed(1),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
