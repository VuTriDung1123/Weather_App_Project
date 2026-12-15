import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/weather_model.dart';
import '../utils/app_strings.dart';
import '../utils/asset_helper.dart';
import '../utils/weather_formatter.dart';

class HourlyForecastStrip extends StatelessWidget {
  final List<WeatherModel> hours;
  final AppSettings settings;
  final bool isToday;

  const HourlyForecastStrip({
    super.key,
    required this.hours,
    required this.settings,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(settings.languageCode);

    if (hours.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isToday ? strings.hourlyForecast24h : strings.hourlyForecastDay,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 158,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: hours.length,
            itemBuilder: (context, index) {
              final item = hours[index];
              final isNowSlot = isToday && index == 0;
              final timeLabel = isNowSlot
                  ? strings.now
                  : WeatherFormatter.formatHourMinute(item.cityLocalTime);
              final popPercent = (item.pop * 100).round();

              return Container(
                width: 92,
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: isNowSlot
                      ? Colors.white.withValues(alpha: 0.24)
                      : Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isNowSlot
                        ? Colors.white.withValues(alpha: 0.45)
                        : Colors.white.withValues(alpha: 0.15),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      timeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isNowSlot ? Colors.white : Colors.white70,
                        fontSize: 12,
                        fontWeight:
                            isNowSlot ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    Image.asset(
                      AssetHelper.getLocalIconPath(item.iconCode),
                      width: 36,
                      height: 36,
                    ),
                    Text(
                      WeatherFormatter.formatTemp(
                        item.temperature,
                        settings.temperatureUnit,
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    if (popPercent >= 5)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.water_drop,
                            size: 11,
                            color: Colors.lightBlueAccent,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '$popPercent%',
                            style: const TextStyle(
                              color: Colors.lightBlueAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        WeatherFormatter.formatWindCompact(
                          item.windSpeed,
                          settings.windSpeedUnit,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
