import 'package:home_widget/home_widget.dart';
import '../models/weather_model.dart';

class HomeWidgetUtils {
  static Future<void> updateWidget(WeatherModel weather) async {
    // Chỉ gửi 3 thông tin này thôi
    await HomeWidget.saveWidgetData<String>('city', weather.cityName);
    await HomeWidget.saveWidgetData<String>('temp', '${weather.temperature.round()}°');
    await HomeWidget.saveWidgetData<String>('status', weather.mainCondition);

    await HomeWidget.updateWidget(
      name: 'WeatherWidgetProvider',
      androidName: 'WeatherWidgetProvider',
    );
  }
}