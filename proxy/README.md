# Weather App Backend Proxy (Cloudflare Worker — Bảo mật Mức 2)

Proxy nhẹ giúp ẩn hoàn toàn `WEATHER_API_KEY` phía máy chủ (không lưu API key trên APK/IPA), hỗ trợ cache trên Cloudflare Edge (giảm gọi lặp OpenWeatherMap) và xác thực bằng `X-Proxy-Token`.

## Triển khai nhanh (miễn phí 100.000 requests/ngày trên Cloudflare Workers)

```bash
cd proxy
npm install

# 1. Lưu OpenWeatherMap API Key ở dạng Cloudflare Secret
npx wrangler secret put WEATHER_API_KEY

# 2. (Tùy chọn) Đặt token bảo vệ proxy
npx wrangler secret put WEATHER_PROXY_TOKEN

# 3. Deploy lên Cloudflare Edge
npm run deploy
```

Sau khi deploy, cập nhật file `.env` ở thư mục gốc của ứng dụng Flutter:

```env
WEATHER_API_KEY=
WEATHER_PROXY_URL=https://weather-app-proxy.<your-subdomain>.workers.dev
WEATHER_PROXY_TOKEN=your_secret_proxy_token
```

Và chạy app:

```bash
flutter run --dart-define-from-file=.env
```
