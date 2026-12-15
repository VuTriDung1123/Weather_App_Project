import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Tên task để định danh
const String taskKey = "weatherTask";

// --- HÀM CHẠY NGẦM (Phải để static hoặc top-level) ---
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    // 1. Lấy cấu hình compile-time (không cần đọc file .env từ asset)
    final apiKey = AppConfig.apiKey;
    if (apiKey.isEmpty && !AppConfig.useProxy) return Future.value(false);

    // 3. Lấy vị trí đã lưu (Nếu chưa lưu thì lấy mặc định HCM)
    final prefs = await SharedPreferences.getInstance();
    // Lấy list location từ storage_service (nhưng ta đọc raw json cho nhanh)
    String? jsonString = prefs.getString('saved_locations');

    double lat = 10.8231; // Mặc định HCM
    double lon = 106.6297;
    String cityName = "Ho Chi Minh City";

    if (jsonString != null) {
      // Lấy địa điểm đầu tiên trong danh sách đã lưu
      List<dynamic> list = jsonDecode(jsonString);
      if (list.isNotEmpty) {
        lat = list[0]['lat'];
        lon = list[0]['lon'];
        cityName = list[0]['name'];
      }
    }

    // 4. Gọi API lấy thời tiết
    try {
      final url = 'https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$apiKey&units=metric';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        double temp = (data['main']['temp'] as num).toDouble();
        String condition = data['weather'][0]['main']; // Rain, Clear...

        // 5. Logic Thông báo
        String title = "Thời tiết tại $cityName";
        String body = "Nhiệt độ: ${temp.round()}°C - $condition.";

        // Logic "Khôn ngoan": Chỉ báo khi cần thiết (Ví dụ mẫu)
        if (temp > 38) {
          body += " 🥵 Trời cực nóng, hạn chế ra đường!";
        } else if (condition.toLowerCase().contains("rain")) {
          body += " 🌧️ Nhớ mang dù nhé!";
        } else {
          body += " Chúc bạn một ngày tốt lành!";
        }

        // Bắn thông báo
        NotificationService.showNotification(title, body);
      }
    } catch (e) {
      AppConfig.safeLog('Background weather check failed', e);
    }

    return Future.value(true);
  });
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();

  // Khởi tạo (Gọi ở main)
  static Future<void> initialize() async {
    // Cài đặt cho Android
    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings settings = InitializationSettings(android: androidSettings);

    await _notifications.initialize(settings);

    // Khởi tạo WorkManager (không bật debug mode ở production)
    await Workmanager().initialize(callbackDispatcher);
  }

  // Hàm lên lịch chạy (Gọi ở main)
  static Future<void> scheduleWeatherCheck() async {
    await Workmanager().registerPeriodicTask(
      "1",
      taskKey,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );
  }

  // Hàm hiện thông báo
  static Future<void> showNotification(String title, String body) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'weather_channel_id',
      'Weather Alerts',
      channelDescription: 'Thông báo thời tiết định kỳ',
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails details = NotificationDetails(android: androidDetails);

    await _notifications.show(
      DateTime.now().millisecond, // ID thông báo (random để không đè)
      title,
      body,
      details,
    );
  }
}