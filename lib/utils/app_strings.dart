import '../services/weather_service.dart';

/// Bilingual UI strings (Vietnamese default `'vi'`, English `'en'`).
class AppStrings {
  final bool isVi;

  const AppStrings._(this.isVi);

  factory AppStrings.of(String languageCode) =>
      AppStrings._(languageCode != 'en');

  // Common & Header
  String get appTitle => isVi ? 'Dự báo Thời tiết' : 'Weather Forecast';
  String get locationLabel => isVi ? 'Vị trí' : 'Location';
  String get loading => isVi ? 'Đang tải...' : 'Loading...';
  String get retry => isVi ? 'Thử lại' : 'Retry';
  String get undo => isVi ? 'Hoàn tác' : 'Undo';
  String get cancel => isVi ? 'Hủy' : 'Cancel';
  String get save => isVi ? 'Lưu' : 'Save';
  String get now => isVi ? 'Bây giờ' : 'Now';
  String get today => isVi ? 'Hôm nay' : 'Today';
  String get back => isVi ? 'Quay lại' : 'Back';

  // Tooltips
  String get tooltipMap => isVi ? 'Chọn trên bản đồ' : 'Pick on map';
  String get tooltipSavedLocations =>
      isVi ? 'Danh sách địa điểm đã lưu' : 'Saved locations';
  String get tooltipMyLocation => isVi ? 'Vị trí của tôi' : 'My location';
  String get tooltipSettings => isVi ? 'Cài đặt' : 'Settings';

  // HomeScreen Dual-View & Metrics
  String get feelsLike => isVi ? 'Cảm giác như' : 'Feels like';
  String get humidity => isVi ? 'Độ ẩm' : 'Humidity';
  String get wind => isVi ? 'Gió' : 'Wind';
  String get pressure => isVi ? 'Áp suất' : 'Pressure';
  String get visibility => isVi ? 'Tầm nhìn' : 'Visibility';
  String get sunrise => isVi ? 'Bình minh' : 'Sunrise';
  String get sunset => isVi ? 'Hoàng hôn' : 'Sunset';
  String get clouds => isVi ? 'Độ che phủ mây' : 'Cloudiness';
  String get rainChance => isVi ? 'Khả năng mưa' : 'Rain chance';
  String get hourlyForecast24h =>
      isVi ? 'Dự báo theo giờ (24h)' : 'Hourly Forecast (24h)';
  String get hourlyForecastDay =>
      isVi ? 'Chi tiết theo giờ' : 'Hourly Breakdown';
  String get weatherDetails => isVi ? 'Chi tiết khí tượng' : 'Weather Details';
  String get forecastReport =>
      isVi ? 'Xem báo cáo nhiều ngày' : 'Forecast report';
  String nextDaysTitle(int count) =>
      isVi ? 'Dự báo $count ngày tới' : 'Next $count Days';
  String get airQuality => isVi ? 'Chất lượng không khí (AQI)' : 'Air Quality (AQI)';
  String offlineBanner(String timeStr) => isVi
      ? 'Đang xem dữ liệu ngoại tuyến (cập nhật lúc $timeStr)'
      : 'Viewing cached offline data (updated at $timeStr)';

  String aqiLabel(int aqi) {
    switch (aqi) {
      case 1:
        return isVi ? 'Tốt' : 'Good';
      case 2:
        return isVi ? 'Khá' : 'Fair';
      case 3:
        return isVi ? 'Trung bình' : 'Moderate';
      case 4:
        return isVi ? 'Kém' : 'Poor';
      case 5:
        return isVi ? 'Rất kém' : 'Very Poor';
      default:
        return isVi ? 'Không rõ' : 'Unknown';
    }
  }

  // Error Messages & Actions
  String errorTitle(WeatherErrorType type) {
    switch (type) {
      case WeatherErrorType.missingApiConfig:
        return isVi ? 'Thiếu cấu hình API Key' : 'Missing API Configuration';
      case WeatherErrorType.locationServiceDisabled:
        return isVi ? 'Dịch vụ GPS đang tắt' : 'Location Services Disabled';
      case WeatherErrorType.permissionDenied:
        return isVi ? 'Chưa cấp quyền vị trí' : 'Location Permission Denied';
      case WeatherErrorType.permissionDeniedForever:
        return isVi
            ? 'Quyền vị trí bị từ chối vĩnh viễn'
            : 'Location Permission Permanently Denied';
      case WeatherErrorType.noInternet:
        return isVi ? 'Không có kết nối mạng' : 'No Internet Connection';
      case WeatherErrorType.timeout:
        return isVi ? 'Hết thời gian phản hồi' : 'Request Timed Out';
      case WeatherErrorType.invalidApiKey:
        return isVi ? 'API Key không hợp lệ' : 'Invalid API Key';
      case WeatherErrorType.rateLimited:
        return isVi ? 'Quá giới hạn yêu cầu' : 'Rate Limit Reached';
      case WeatherErrorType.invalidCoordinates:
        return isVi ? 'Tọa độ không hợp lệ' : 'Invalid Coordinates';
      case WeatherErrorType.serverError:
      case WeatherErrorType.unknown:
        return isVi ? 'Không thể tải dữ liệu thời tiết' : 'Unable to Load Weather';
    }
  }

  String errorDescription(WeatherErrorType type) {
    switch (type) {
      case WeatherErrorType.missingApiConfig:
        return isVi
            ? 'Vui lòng chạy ứng dụng kèm --dart-define-from-file=.env chứa WEATHER_API_KEY hoặc WEATHER_PROXY_URL.'
            : 'Please run the app with --dart-define-from-file=.env providing WEATHER_API_KEY or WEATHER_PROXY_URL.';
      case WeatherErrorType.locationServiceDisabled:
        return isVi
            ? 'Hãy bật định vị (GPS) trên thiết bị hoặc chọn một địa điểm bất kỳ trên bản đồ thế giới.'
            : 'Please turn on device Location Services or pick any location on the world map.';
      case WeatherErrorType.permissionDenied:
        return isVi
            ? 'Ứng dụng cần quyền vị trí để xem thời tiết nơi bạn đứng. Bạn có thể cấp quyền lại hoặc chọn trên bản đồ.'
            : 'Location permission is needed for local weather. You can grant it or choose a place on the map.';
      case WeatherErrorType.permissionDeniedForever:
        return isVi
            ? 'Bạn đã tắt quyền vị trí vĩnh viễn. Mở Cài đặt ứng dụng để cấp lại quyền, hoặc chọn vị trí trên bản đồ.'
            : 'Location permission is permanently denied. Open App Settings to enable it, or pick a spot on the map.';
      case WeatherErrorType.noInternet:
        return isVi
            ? 'Vui lòng kiểm tra Wi-Fi / 4G của bạn rồi thử lại.'
            : 'Please check your internet connection and try again.';
      case WeatherErrorType.timeout:
        return isVi
            ? 'Máy chủ hoặc GPS phản hồi quá chậm. Vui lòng thử lại sau giây lát.'
            : 'The server or GPS took too long to respond. Please try again.';
      case WeatherErrorType.invalidApiKey:
        return isVi
            ? 'Khóa OpenWeatherMap API hoặc token proxy không đúng hoặc chưa kích hoạt.'
            : 'The OpenWeatherMap API key or proxy token is invalid or inactive.';
      case WeatherErrorType.rateLimited:
        return isVi
            ? 'Bạn đã gửi quá nhiều yêu cầu trong 1 phút. Vui lòng đợi một lát.'
            : 'Too many requests sent in a short time. Please wait a moment.';
      case WeatherErrorType.invalidCoordinates:
        return isVi
            ? 'Tọa độ kinh độ/vĩ độ nằm ngoài phạm vi hợp lệ.'
            : 'Latitude or longitude coordinates are out of valid bounds.';
      case WeatherErrorType.serverError:
      case WeatherErrorType.unknown:
        return isVi
            ? 'Đã xảy ra lỗi không mong muốn khi kết nối dịch vụ thời tiết.'
            : 'An unexpected error occurred while contacting the weather service.';
    }
  }

  String get openLocationSettings =>
      isVi ? 'Bật dịch vụ GPS' : 'Open GPS Settings';
  String get openAppSettings =>
      isVi ? 'Mở Cài đặt quyền' : 'Open App Settings';
  String get pickOnMap => isVi ? 'Chọn trên bản đồ' : 'Pick on Map';

  // MapScreen
  String get mapTitle => isVi ? 'Chọn vị trí trên bản đồ' : 'Pick Location';
  String get searchCityHint =>
      isVi ? 'Tìm thành phố (VD: Hà Nội, Tokyo)...' : 'Search city (e.g. Hanoi, Tokyo)...';
  String get searching => isVi ? 'Đang tìm...' : 'Searching...';
  String get noSearchResults =>
      isVi ? 'Không tìm thấy địa điểm phù hợp' : 'No matching places found';
  String get selectedCoordinates =>
      isVi ? 'Tọa độ đang chọn' : 'Selected Coordinates';
  String get viewWeatherHere => isVi ? 'Xem thời tiết' : 'View Weather';
  String get saveAndView => isVi ? 'Lưu & Xem' : 'Save & View';
  String get tapMapHint => isVi
      ? 'Chạm vào bản đồ để đặt ghim'
      : 'Tap anywhere on the map to drop pin';

  // LocationListScreen
  String get savedLocationsTitle =>
      isVi ? 'Địa điểm đã lưu' : 'Saved Locations';
  String get noSavedLocations => isVi
      ? 'Chưa có địa điểm nào được lưu.\nTìm thành phố hoặc chạm bản đồ để thêm.'
      : 'No saved locations yet.\nSearch a city or pick one from the map.';
  String get addFromMap => isVi ? 'Thêm từ bản đồ' : 'Add from map';
  String get addBySearch => isVi ? 'Tìm theo tên' : 'Search city';
  String get locationAdded =>
      isVi ? 'Đã thêm địa điểm vào danh sách' : 'Location saved';
  String get locationExists =>
      isVi ? 'Địa điểm này đã có trong danh sách' : 'Location already saved';
  String locationRemoved(String name) =>
      isVi ? 'Đã xóa $name' : 'Removed $name';
  String get failedFetchLocation => isVi
      ? 'Không thể lấy thông tin địa điểm này'
      : 'Could not fetch weather for this location';
  String get tapToRetry => isVi ? 'Lỗi tải • Chạm để thử lại' : 'Error • Tap to retry';

  // SettingsScreen
  String get settingsTitle => isVi ? 'Cài đặt' : 'Settings';
  String get sectionDisplay => isVi ? 'Hiển thị & Đơn vị' : 'Display & Units';
  String get languageLabel => isVi ? 'Ngôn ngữ' : 'Language';
  String get tempUnitLabel => isVi ? 'Đơn vị nhiệt độ' : 'Temperature Unit';
  String get windUnitLabel => isVi ? 'Đơn vị tốc độ gió' : 'Wind Speed Unit';
  String get sectionAlerts =>
      isVi ? 'Cảnh báo thời tiết ngầm' : 'Background Weather Alerts';
  String get enableAlerts => isVi ? 'Bật thông báo cảnh báo' : 'Enable Alerts';
  String get enableAlertsSubtitle => isVi
      ? 'Chỉ thông báo khi trời cực nóng, lạnh hoặc có mưa/dông (tối đa 1 lần / 3 giờ)'
      : 'Notify only for extreme heat, cold, or rain/storm (max once per 3 hours)';
  String get hotThreshold => isVi ? 'Ngưỡng cảnh báo nắng nóng' : 'Heat Alert Threshold';
  String get coldThreshold => isVi ? 'Ngưỡng cảnh báo trời lạnh' : 'Cold Alert Threshold';
  String get rainAlertLabel => isVi ? 'Cảnh báo mưa & dông' : 'Rain & Storm Alerts';
  String get checkInterval => isVi ? 'Tần suất kiểm tra nền' : 'Background Check Interval';
  String everyHours(int hours) =>
      isVi ? 'Mỗi $hours giờ' : 'Every $hours hour${hours > 1 ? 's' : ''}';
  String get testNotification =>
      isVi ? 'Gửi thông báo thử nghiệm' : 'Send Test Notification';
  String get testNotificationSent =>
      isVi ? 'Đã gửi thông báo thử nghiệm' : 'Test notification sent';
  String get notificationPermissionDenied => isVi
      ? 'Chưa có quyền thông báo. Vui lòng bật trong Cài đặt hệ thống.'
      : 'Notification permission denied. Please enable it in System Settings.';
  String get sectionData => isVi ? 'Dữ liệu & Bộ nhớ đệm' : 'Data & Cache';
  String get clearCache => isVi ? 'Xóa dữ liệu ngoại tuyến (Cache)' : 'Clear Offline Cache';
  String get cacheCleared =>
      isVi ? 'Đã xóa toàn bộ dữ liệu bộ nhớ đệm' : 'Offline cache cleared';
  String get securityMode => isVi ? 'Chế độ kết nối API' : 'API Security Mode';
  String get proxyModeActive =>
      isVi ? 'Backend Proxy (Ẩn API Key phía server)' : 'Backend Proxy (Server-side Key)';
  String get directModeActive =>
      isVi ? 'Trực tiếp (--dart-define compile-time)' : 'Direct (--dart-define compile-time)';
}
