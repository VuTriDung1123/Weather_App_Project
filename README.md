# 🌤️ Weather Forecast App (Ứng dụng Dự báo Thời tiết)

Ứng dụng di động đa nền tảng xây dựng bằng **Flutter (Dart)**, tập trung tối ưu cho **Android**, cung cấp thời tiết thời gian thực, dự báo 24 giờ liên tục, dự báo nhiều ngày theo đúng múi giờ địa phương, chất lượng không khí (AQI), bản đồ tương tác toàn cầu (OpenStreetMap), lưu danh sách thành phố + cache ngoại tuyến, Android Home Screen Widget và cảnh báo thời tiết khắc nghiệt chạy nền thông minh.

---

## ✨ Tính năng nổi bật

- **Định vị GPS & Xử lý quyền thông minh**: Xin quyền runtime đầy đủ, timeout + fallback `getLastKnownPosition`, phân loại rõ lỗi (`GPS tắt`, `Từ chối quyền`, `Từ chối vĩnh viễn`, `Mất mạng`, `API Key`) kèm nút **Thử lại / Mở Cài đặt / Chọn trên Bản đồ**.
- **Múi giờ địa phương chính xác**: Đồng hồ số `LiveCityClock` chạy theo đúng múi giờ (`timezone` UTC offset) của thành phố đang xem mà không rebuild toàn màn hình; dữ liệu dự báo ngày/giờ được quy đổi hoàn toàn theo giờ địa phương (không lệch UTC).
- **Dual-View UX & Chỉ số khí tượng đầy đủ**:
  - Vuốt ngang xem từng ngày (`PageController` quản lý vòng đời chuẩn, hỗ trợ Pull-to-Refresh) và chuyển đổi nhanh sang danh sách tổng quan nhiều ngày (có nhiệt độ **Min / Max** & xác suất mưa).
  - Dự báo **24 giờ liên tục** nội suy tròn giờ (`:00`), kèm nhiệt độ cảm nhận (`feels_like`), độ ẩm, tốc độ & hướng gió (la bàn xoay), áp suất (`hPa`), tầm nhìn (`km`), bình minh/hoàng hôn và **Chỉ số chất lượng không khí (AQI + PM2.5/PM10/O₃/NO₂)**.
- **Bản đồ thế giới OpenStreetMap & Tìm kiếm thành phố**: Chạm để chọn bất kỳ tọa độ nào trên thế giới, tìm nhanh thành phố qua OpenWeatherMap Geocoding API, xem ngay hoặc lưu vào danh sách yêu thích, tuân thủ ghi công `© OpenStreetMap contributors`.
- **Quản lý Địa điểm Yêu thích & Chế độ Ngoại tuyến (Offline Cache)**: Vuốt để xóa kèm nút **Hoàn tác (Undo)**, kéo thả sắp xếp thứ tự ưu tiên, lưu cache thời tiết gần nhất để xem ngay cả khi mất mạng.
- **Android Home Screen Widget & Cảnh báo ngầm thông minh**:
  - Widget màn hình chính bo góc gradient hiển thị thành phố, nhiệt độ, trạng thái, ẩm/gió, giờ cập nhật và chạm mở thẳng ứng dụng.
  - WorkManager chạy nền có khởi tạo isolate chuẩn, xin quyền `POST_NOTIFICATIONS` (Android 13+), **chỉ cảnh báo khi có thời tiết khắc nghiệt** (nắng nóng, lạnh, mưa/dông) với thời gian chờ tối thiểu 3 giờ (không spam) và tự động đồng bộ lại Home Widget.
- **Cài đặt cá nhân hóa & Song ngữ (Mặc định Tiếng Việt ↔ English)**: Chuyển đổi ngay lập tức giữa **Tiếng Việt / English**, **°C / °F**, **m/s / km/h**, tùy chỉnh ngưỡng cảnh báo nóng/lạnh/mưa và xóa bộ nhớ đệm.

---

## 🔒 Kiến trúc Bảo mật API Key (Mức 1 + Mức 2)

File `.env` **không bao giờ** được đóng gói vào `assets` của APK/IPA và bị chặn hoàn toàn bởi `.gitignore`.

### Mức 1 — Compile-time `--dart-define-from-file` (Khuyên dùng cho phát triển / portfolio)
1. Sao chép `.env.example` thành `.env`:
   ```bash
   cp .env.example .env
   ```
2. Điền `WEATHER_API_KEY` lấy miễn phí từ [OpenWeatherMap](https://openweathermap.org/api).
3. Chạy ứng dụng:
   ```bash
   flutter pub get
   flutter run --dart-define-from-file=.env
   ```
   *(Trong VS Code, cấu hình `.vscode/launch.json` đã gắn sẵn `--dart-define-from-file=.env` — chỉ cần nhấn **F5**).*

### Mức 2 — Backend Proxy Cloudflare Worker (Chuẩn Production, ẩn 100% API Key phía Server)
Thư mục [`proxy/`](proxy/) cung cấp sẵn Cloudflare Worker hoàn chỉnh có kiểm tra tọa độ, Edge Caching và `X-Proxy-Token`. Xem hướng dẫn deploy chi tiết tại [`proxy/README.md`](proxy/README.md). Khi điền `WEATHER_PROXY_URL` vào `.env`, app tự động chuyển toàn bộ request qua Proxy mà không cần chứa `WEATHER_API_KEY` trong bản build.

---

## 🏗️ Kiến trúc thư mục

```text
weather_app/
├── android/app/              # Native Android (WidgetProvider, Network Security Config, R8, Desugaring)
├── assets/icons/             # 10 icon thời tiết & nhiệt kế tùy chỉnh (.png)
├── lib/
│   ├── config/               # AppConfig (--dart-define, redact log nhạy cảm)
│   ├── controllers/          # SettingsController (ChangeNotifier)
│   ├── models/               # WeatherModel, AirQualityModel, WeatherBundle, SavedLocation, AppSettings
│   ├── screens/              # HomeScreen, MapScreen, LocationListScreen, SettingsScreen
│   ├── services/             # WeatherService (Parallel + Geocoding + AQI), StorageService, NotificationService
│   ├── utils/                # ForecastProcessor, AssetHelper, WeatherFormatter, AppStrings, HomeWidgetUtils
│   ├── widgets/              # LiveCityClock, HourlyForecastStrip, WeatherMetricsGrid, WeatherErrorView
│   └── main.dart             # Khởi chạy ứng dụng an toàn theo nền tảng
├── proxy/                    # Cloudflare Worker Backend Proxy (Bảo mật Mức 2)
├── test/                     # Bộ Unit Test & Widget Test tự động
├── .env.example              # Mẫu cấu hình biến môi trường
└── pubspec.yaml
```

---

## 🧪 Kiểm thử & Biên dịch Release

```bash
# Phân tích tĩnh mã nguồn (0 errors / 0 warnings)
flutter analyze

# Chạy toàn bộ Unit Test & Widget Test
flutter test

# Build Release APK có làm rối mã (obfuscation) & R8 minify
flutter build apk --release \
  --dart-define-from-file=.env \
  --obfuscate \
  --split-debug-info=build/debug-info
```

*(Để ký phát hành Google Play, tạo file `android/key.properties` chứa `storeFile`, `storePassword`, `keyAlias`, `keyPassword` — file này đã được loại trừ khỏi Git trong `.gitignore`.)*
