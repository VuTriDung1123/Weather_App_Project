import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../controllers/settings_controller.dart';
import '../models/app_settings.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../utils/app_strings.dart';
import '../utils/weather_formatter.dart';

class SettingsScreen extends StatefulWidget {
  final SettingsController settingsController;
  final StorageService storageService;

  const SettingsScreen({
    super.key,
    required this.settingsController,
    required this.storageService,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    widget.settingsController.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.settingsController.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _updateSettings(
    AppSettings updated, {
    bool rescheduleWork = false,
  }) async {
    await widget.settingsController.update(updated);
    if (rescheduleWork) {
      await NotificationService.scheduleWeatherCheck(settings: updated);
    }
  }

  Future<void> _toggleNotifications(bool enable) async {
    final settings = widget.settingsController.settings;
    final strings = AppStrings.of(settings.languageCode);

    if (enable) {
      final granted = await NotificationService.requestNotificationPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.notificationPermissionDenied)),
        );
      }
    }

    await _updateSettings(
      settings.copyWith(notificationsEnabled: enable),
      rescheduleWork: true,
    );
  }

  Future<void> _sendTestNotification() async {
    final settings = widget.settingsController.settings;
    final strings = AppStrings.of(settings.languageCode);

    final granted = await NotificationService.requestNotificationPermission();
    if (!mounted) return;
    if (!granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.notificationPermissionDenied)),
      );
      return;
    }

    await NotificationService.showNotification(
      settings.isVietnamese
          ? '🌤️ Weather Forecast App'
          : '🌤️ Weather Forecast App',
      settings.isVietnamese
          ? 'Thông báo cảnh báo thời tiết đang hoạt động bình thường!'
          : 'Weather alert notifications are working properly!',
      id: NotificationService.testNotificationId,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.testNotificationSent)),
    );
  }

  Future<void> _clearCache() async {
    final strings = AppStrings.of(widget.settingsController.settings.languageCode);
    await widget.storageService.clearWeatherCache();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.cacheCleared)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settingsController.settings;
    final strings = AppStrings.of(settings.languageCode);

    return Scaffold(
      backgroundColor: const Color(0xFF16242C),
      appBar: AppBar(
        title: Text(strings.settingsTitle),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _SectionTitle(title: strings.sectionDisplay),
          _SettingsCard(
            children: [
              _SegmentRow<String>(
                icon: Icons.language,
                label: strings.languageLabel,
                selected: settings.languageCode,
                options: const [
                  ('vi', 'Tiếng Việt'),
                  ('en', 'English'),
                ],
                onSelected: (lang) =>
                    _updateSettings(settings.copyWith(languageCode: lang)),
              ),
              _divider(),
              _SegmentRow<TemperatureUnit>(
                icon: Icons.thermostat,
                label: strings.tempUnitLabel,
                selected: settings.temperatureUnit,
                options: const [
                  (TemperatureUnit.celsius, '°C'),
                  (TemperatureUnit.fahrenheit, '°F'),
                ],
                onSelected: (unit) =>
                    _updateSettings(settings.copyWith(temperatureUnit: unit)),
              ),
              _divider(),
              _SegmentRow<WindSpeedUnit>(
                icon: Icons.air,
                label: strings.windUnitLabel,
                selected: settings.windSpeedUnit,
                options: const [
                  (WindSpeedUnit.metersPerSecond, 'm/s'),
                  (WindSpeedUnit.kilometersPerHour, 'km/h'),
                ],
                onSelected: (unit) =>
                    _updateSettings(settings.copyWith(windSpeedUnit: unit)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SectionTitle(title: strings.sectionAlerts),
          _SettingsCard(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                secondary: const Icon(
                  Icons.notifications_active_outlined,
                  color: Colors.lightBlueAccent,
                ),
                title: Text(
                  strings.enableAlerts,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  strings.enableAlertsSubtitle,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                value: settings.notificationsEnabled,
                activeThumbColor: Colors.lightBlueAccent,
                onChanged: _toggleNotifications,
              ),
              if (settings.notificationsEnabled) ...[
                _divider(),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  secondary: const Icon(Icons.thunderstorm_outlined, color: Colors.white70),
                  title: Text(
                    strings.rainAlertLabel,
                    style: const TextStyle(color: Colors.white),
                  ),
                  value: settings.rainAlertEnabled,
                  activeThumbColor: Colors.lightBlueAccent,
                  onChanged: (v) => _updateSettings(
                    settings.copyWith(rainAlertEnabled: v),
                  ),
                ),
                _divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            strings.hotThreshold,
                            style: const TextStyle(color: Colors.white),
                          ),
                          Text(
                            WeatherFormatter.formatTemp(
                              settings.hotAlertThresholdC,
                              settings.temperatureUnit,
                              showUnitLetter: true,
                            ),
                            style: const TextStyle(
                              color: Colors.orangeAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        min: 28,
                        max: 45,
                        divisions: 17,
                        activeColor: Colors.orangeAccent,
                        value: settings.hotAlertThresholdC.clamp(28, 45),
                        onChanged: (v) {
                          final rounded = v.roundToDouble();
                          final adjustedCold =
                              settings.coldAlertThresholdC >= rounded - 2
                                  ? rounded - 2
                                  : settings.coldAlertThresholdC;
                          _updateSettings(
                            settings.copyWith(
                              hotAlertThresholdC: rounded,
                              coldAlertThresholdC: adjustedCold,
                            ),
                          );
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            strings.coldThreshold,
                            style: const TextStyle(color: Colors.white),
                          ),
                          Text(
                            WeatherFormatter.formatTemp(
                              settings.coldAlertThresholdC,
                              settings.temperatureUnit,
                              showUnitLetter: true,
                            ),
                            style: const TextStyle(
                              color: Colors.lightBlueAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        min: 0,
                        max: 24,
                        divisions: 24,
                        activeColor: Colors.lightBlueAccent,
                        value: settings.coldAlertThresholdC.clamp(0, 24),
                        onChanged: (v) {
                          final rounded = v.roundToDouble();
                          _updateSettings(
                            settings.copyWith(coldAlertThresholdC: rounded),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                _divider(),
                _SegmentRow<int>(
                  icon: Icons.schedule,
                  label: strings.checkInterval,
                  selected: settings.alertIntervalHours,
                  options: [
                    (1, strings.everyHours(1)),
                    (3, strings.everyHours(3)),
                    (6, strings.everyHours(6)),
                  ],
                  onSelected: (hours) => _updateSettings(
                    settings.copyWith(alertIntervalHours: hours),
                    rescheduleWork: true,
                  ),
                ),
                _divider(),
                ListTile(
                  leading: const Icon(Icons.send_outlined, color: Colors.white70),
                  title: Text(
                    strings.testNotification,
                    style: const TextStyle(color: Colors.white),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: Colors.white54),
                  onTap: _sendTestNotification,
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          _SectionTitle(title: strings.sectionData),
          _SettingsCard(
            children: [
              ListTile(
                leading: const Icon(Icons.security_outlined, color: Colors.greenAccent),
                title: Text(
                  strings.securityMode,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  AppConfig.useProxy
                      ? strings.proxyModeActive
                      : strings.directModeActive,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
              _divider(),
              ListTile(
                leading: const Icon(Icons.cleaning_services_outlined, color: Colors.amberAccent),
                title: Text(
                  strings.clearCache,
                  style: const TextStyle(color: Colors.white),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.white54),
                onTap: _clearCache,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider() => Divider(
        height: 1,
        color: Colors.white.withValues(alpha: 0.1),
      );
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Colors.lightBlueAccent,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;

  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(children: children),
    );
  }
}

class _SegmentRow<T> extends StatelessWidget {
  final IconData icon;
  final String label;
  final T selected;
  final List<(T, String)> options;
  final ValueChanged<T> onSelected;

  const _SegmentRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white70, size: 20),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: options.map((entry) {
              final value = entry.$1;
              final title = entry.$2;
              final isSelected = value == selected;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => onSelected(value),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.lightBlueAccent
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected
                              ? const Color(0xFF0E2433)
                              : Colors.white70,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
