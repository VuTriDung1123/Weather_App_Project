import 'package:flutter/foundation.dart';
import '../models/app_settings.dart';
import '../services/storage_service.dart';

class SettingsController extends ChangeNotifier {
  final StorageService _storageService;
  AppSettings _settings = const AppSettings();

  SettingsController({StorageService? storageService})
      : _storageService = storageService ?? StorageService();

  AppSettings get settings => _settings;

  Future<void> load() async {
    _settings = await _storageService.loadSettings();
    notifyListeners();
  }

  Future<void> update(AppSettings newSettings) async {
    _settings = newSettings;
    notifyListeners();
    await _storageService.saveSettings(newSettings);
  }
}
