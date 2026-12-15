enum TemperatureUnit { celsius, fahrenheit }

enum WindSpeedUnit { metersPerSecond, kilometersPerHour }

class AppSettings {
  final TemperatureUnit temperatureUnit;
  final WindSpeedUnit windSpeedUnit;
  final String languageCode; // 'vi' (default) or 'en'
  final bool notificationsEnabled;
  final double hotAlertThresholdC;
  final double coldAlertThresholdC;
  final bool rainAlertEnabled;
  final int alertIntervalHours; // 1, 3, or 6

  const AppSettings({
    this.temperatureUnit = TemperatureUnit.celsius,
    this.windSpeedUnit = WindSpeedUnit.metersPerSecond,
    this.languageCode = 'vi',
    this.notificationsEnabled = true,
    this.hotAlertThresholdC = 35.0,
    this.coldAlertThresholdC = 18.0,
    this.rainAlertEnabled = true,
    this.alertIntervalHours = 1,
  });

  bool get isVietnamese => languageCode == 'vi';

  AppSettings copyWith({
    TemperatureUnit? temperatureUnit,
    WindSpeedUnit? windSpeedUnit,
    String? languageCode,
    bool? notificationsEnabled,
    double? hotAlertThresholdC,
    double? coldAlertThresholdC,
    bool? rainAlertEnabled,
    int? alertIntervalHours,
  }) {
    return AppSettings(
      temperatureUnit: temperatureUnit ?? this.temperatureUnit,
      windSpeedUnit: windSpeedUnit ?? this.windSpeedUnit,
      languageCode: languageCode ?? this.languageCode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      hotAlertThresholdC: hotAlertThresholdC ?? this.hotAlertThresholdC,
      coldAlertThresholdC: coldAlertThresholdC ?? this.coldAlertThresholdC,
      rainAlertEnabled: rainAlertEnabled ?? this.rainAlertEnabled,
      alertIntervalHours: alertIntervalHours ?? this.alertIntervalHours,
    );
  }

  Map<String, dynamic> toJson() => {
        'temperatureUnit': temperatureUnit.name,
        'windSpeedUnit': windSpeedUnit.name,
        'languageCode': languageCode,
        'notificationsEnabled': notificationsEnabled,
        'hotAlertThresholdC': hotAlertThresholdC,
        'coldAlertThresholdC': coldAlertThresholdC,
        'rainAlertEnabled': rainAlertEnabled,
        'alertIntervalHours': alertIntervalHours,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final tempUnitName = json['temperatureUnit']?.toString();
    final windUnitName = json['windSpeedUnit']?.toString();
    final lang = json['languageCode']?.toString();
    final hot = (json['hotAlertThresholdC'] as num?)?.toDouble() ?? 35.0;
    final cold = (json['coldAlertThresholdC'] as num?)?.toDouble() ?? 18.0;
    final interval = (json['alertIntervalHours'] as num?)?.round() ?? 1;

    return AppSettings(
      temperatureUnit: tempUnitName == TemperatureUnit.fahrenheit.name
          ? TemperatureUnit.fahrenheit
          : TemperatureUnit.celsius,
      windSpeedUnit: windUnitName == WindSpeedUnit.kilometersPerHour.name
          ? WindSpeedUnit.kilometersPerHour
          : WindSpeedUnit.metersPerSecond,
      languageCode: (lang == 'en' || lang == 'vi') ? lang! : 'vi',
      notificationsEnabled: json['notificationsEnabled'] is bool
          ? json['notificationsEnabled'] as bool
          : true,
      hotAlertThresholdC: hot.clamp(28.0, 48.0),
      coldAlertThresholdC: cold.clamp(-10.0, 25.0),
      rainAlertEnabled: json['rainAlertEnabled'] is bool
          ? json['rainAlertEnabled'] as bool
          : true,
      alertIntervalHours: const [1, 3, 6].contains(interval) ? interval : 1,
    );
  }
}
