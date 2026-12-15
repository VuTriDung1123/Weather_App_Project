import 'package:flutter/material.dart';
import '../services/weather_service.dart';
import '../utils/app_strings.dart';

class WeatherErrorView extends StatelessWidget {
  final WeatherErrorType errorType;
  final AppStrings strings;
  final VoidCallback onRetry;
  final VoidCallback onPickOnMap;
  final VoidCallback? onOpenLocationSettings;
  final VoidCallback? onOpenAppSettings;

  const WeatherErrorView({
    super.key,
    required this.errorType,
    required this.strings,
    required this.onRetry,
    required this.onPickOnMap,
    this.onOpenLocationSettings,
    this.onOpenAppSettings,
  });

  IconData _iconFor(WeatherErrorType type) {
    switch (type) {
      case WeatherErrorType.locationServiceDisabled:
        return Icons.location_off_outlined;
      case WeatherErrorType.permissionDenied:
      case WeatherErrorType.permissionDeniedForever:
        return Icons.gpp_maybe_outlined;
      case WeatherErrorType.noInternet:
        return Icons.wifi_off_rounded;
      case WeatherErrorType.timeout:
        return Icons.hourglass_disabled_rounded;
      case WeatherErrorType.missingApiConfig:
      case WeatherErrorType.invalidApiKey:
        return Icons.vpn_key_off_outlined;
      case WeatherErrorType.rateLimited:
        return Icons.speed_rounded;
      case WeatherErrorType.invalidCoordinates:
      case WeatherErrorType.serverError:
      case WeatherErrorType.unknown:
        return Icons.cloud_off_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_iconFor(errorType), size: 64, color: Colors.white),
              const SizedBox(height: 16),
              Text(
                strings.errorTitle(errorType),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                strings.errorDescription(errorType),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: onRetry,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1E5F8A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    icon: const Icon(Icons.refresh),
                    label: Text(strings.retry),
                  ),
                  if (errorType == WeatherErrorType.locationServiceDisabled &&
                      onOpenLocationSettings != null)
                    OutlinedButton.icon(
                      onPressed: onOpenLocationSettings,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white70),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      icon: const Icon(Icons.gps_fixed),
                      label: Text(strings.openLocationSettings),
                    ),
                  if (errorType == WeatherErrorType.permissionDeniedForever &&
                      onOpenAppSettings != null)
                    OutlinedButton.icon(
                      onPressed: onOpenAppSettings,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white70),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      icon: const Icon(Icons.settings),
                      label: Text(strings.openAppSettings),
                    ),
                  OutlinedButton.icon(
                    onPressed: onPickOnMap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    icon: const Icon(Icons.map_outlined),
                    label: Text(strings.pickOnMap),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
