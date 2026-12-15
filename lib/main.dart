import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'config/app_config.dart';
import 'controllers/settings_controller.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storageService = StorageService();
  final settingsController = SettingsController(storageService: storageService);

  try {
    await settingsController.load();
  } catch (e) {
    AppConfig.safeLog('Failed to load initial settings', e);
  }

  // Safe background/notification initialization: never crash startup on unsupported platforms
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    try {
      await NotificationService.initialize();
      await NotificationService.scheduleWeatherCheck(
        settings: settingsController.settings,
      );
    } catch (e) {
      AppConfig.safeLog('Failed to initialize background notifications', e);
    }
  }

  runApp(
    MyApp(
      storageService: storageService,
      settingsController: settingsController,
    ),
  );
}

class MyApp extends StatelessWidget {
  final StorageService? storageService;
  final SettingsController? settingsController;

  const MyApp({
    super.key,
    this.storageService,
    this.settingsController,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Weather Forecast App',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2980B9),
      ),
      home: HomeScreen(
        storageService: storageService,
        settingsController: settingsController,
      ),
    );
  }
}
