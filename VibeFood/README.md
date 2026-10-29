# Quán Ngon Quanh Đây (VibeFood)

App Android cá nhân tìm quán ăn/uống ngon quanh vị trí hiện tại. Ưu tiên offline: quán lấy từ Google Places API được lưu vào Room, mất mạng vẫn tìm được. Có thể tự thêm quán mà Google không hiển thị.

Kotlin · Jetpack Compose · Room · DataStore · OkHttp · Play services Location. Package `com.hung.vibefood`.

## Chạy thử

1. Mở thư mục `VibeFood` bằng Android Studio.
2. Thêm key vào `local.properties` (file này không được commit):
   ```
   MAPS_API_KEY=AIza...
   ```
3. Cắm vivo X300 Pro và bấm Run, hoặc dùng `./gradlew installDebug`.
   Nếu vivo chặn cài qua USB: bật *Cài đặt qua USB* trong Tùy chọn nhà phát triển rồi bấm "Cài đặt" trên màn hình điện thoại.

## Tạo API key và đặt quota

1. Vào https://console.cloud.google.com, tạo project (ví dụ `vibefood`) và gắn tài khoản thanh toán (bắt buộc kể cả khi chỉ dùng hạn mức miễn phí).
2. Vào **APIs & Services → Library** và bật **Places API (New)** cùng **Geocoding API**.
3. Vào **APIs & Services → Credentials → Create credentials → API key**.
4. Giới hạn key:
   - *Application restrictions* → **Android apps** → Add: package `com.hung.vibefood`, SHA-1 `91:81:E7:48:FF:9C:F0:F8:AF:13:1F:D0:F3:CE:B1:58:40:72:AE:BD` (debug keystore của máy này; lấy lại bằng `keytool -list -v -keystore ~/.android/debug.keystore -storepass android`).
   - *API restrictions* → **Restrict key** → chỉ chọn Places API (New) và Geocoding API.
   - App gọi REST nên tự gửi header `X-Android-Package` và `X-Android-Cert` (SHA-1 đọc từ chữ ký APK lúc chạy) để kiểu giới hạn này có tác dụng.
5. Đặt quota: **APIs & Services → Places API (New) → Quotas & System Limits**, sửa *SearchNearbyRequest per day* và *SearchTextRequest per day* thành khoảng 15–30 mỗi loại. Geocoding thì sửa *Requests per day* thành khoảng 100. Khi muốn quét sẵn một khu vực lớn, nâng tạm quota rồi hạ lại sau.
6. Nên đặt thêm **Billing → Budgets & alerts** khoảng 1 USD để được báo khi có phí.

App cũng tự giới hạn 30 lượt/ngày (đổi được trong Cài đặt), không tự thử lại khi lỗi, và bỏ qua khi bấm quét liên tục.

## Cấu trúc theo từng bước

| Bước | Nội dung | File |
|---|---|---|
| 1. Khung project, quyền, vị trí | Manifest, xin quyền vị trí (bị từ chối thì chỉ hiện quán tự thêm, có nút "Cấp quyền"), dùng Fused Location | `AndroidManifest.xml`, `MainActivity.kt`, `location/LocationHelper.kt` |
| 2. Gọi API và lưu Room | Nearby Search cho loại chung, Text Search có `locationBias` cho món cụ thể rồi tự loại quán ngoài bán kính. Field mask tối thiểu, mỗi request 20 quán. Upsert theo `place_id`, không ghi đè yêu thích/ghi chú/điểm và loại đã sửa tay | `net/GoogleApi.kt`, `data/Repository.kt`, `data/Daos.kt`, `data/Entities.kt` |
| 3. Ngưỡng quét lại | Cùng bộ lọc mà cách điểm quét gần nhất dưới 300 m (`scan_log`) thì không gọi API. Kết quả mới gộp vào DB, bỏ trùng theo `place_id` | `Repository.scannedNear` |
| 4. Offline và lọc | Danh sách luôn đọc từ DB. Mất mạng, quá 8 giây (`callTimeout`) hoặc lỗi thì hiện banner "Dữ liệu offline". Lọc thô bằng bounding box rồi tính khoảng cách haversine, lọc theo ngưỡng rating/số đánh giá, sắp xếp theo điểm Bayes | `Repository.search`, `util/Geo.kt` |
| 5. Giao diện danh sách | Theo mockup: font Be Vietnam Pro (đóng gói sẵn), chip lọc, thẻ quán, nhãn Google/Tự thêm/Mới, "cập nhật X ngày trước" | `ui/NearbyScreen.kt`, `ui/Components.kt`, `ui/Theme.kt` |
| 6. Chỉ đường | Bấm thẻ mở `google.navigation:q=lat,lng` (quán chưa có tọa độ thì dùng chuỗi địa chỉ). Nhấn giữ để mở chi tiết, gồm "Xem trên Google Maps" và nút gọi | `util/Intents.kt`, `ui/Dialogs.kt` |
| 7. Quán nhập tay và Geocoding | Dùng Google Geocoding, dự phòng Android Geocoder. Hiện địa chỉ chuẩn hóa để xác nhận, cho sửa và thử lại. Không ra tọa độ thì vẫn lưu được, sau đó dùng "Dùng vị trí hiện tại" để bổ sung | `ManualPlaceDialog` |
| 8. Quán yêu thích | Đánh sao, ghi chú, điểm riêng, sửa loại (lần quét sau không ghi đè) | `PlaceDetailSheet` |
| 9. Quét sẵn khu vực | Chỉ chạy khi có Wi‑Fi. Quét theo lưới 500 m, hiện số request ước tính, hỏi xác nhận trước khi chạy, cho dừng giữa chừng | `SettingsScreen.PrescanDialog`, `MainViewModel.startPrescan` |
| 10. Thông báo gần quán | Mặc định tắt. Dùng Geofencing 200 m cho tối đa 100 quán tự thêm gần nhất. Cần quyền vị trí "Luôn cho phép" và quyền thông báo. Bấm thông báo mở chỉ đường. Tự đăng ký lại sau khi khởi động máy | `geofence/Geofences.kt` |

### Quy tắc gán loại cho quán Google
Thứ tự ưu tiên: (1) từ khóa món đã dùng khi quét, (2) tên món có trong tên quán (so khớp không dấu), (3) loại chính của Google. Khi đã sửa tay thì `category_edited = true` và lần quét sau giữ nguyên.

### Điểm sắp xếp
`(v/(v+100))·rating + (100/(v+100))·4.0`, trong đó v là số đánh giá. Cách tính này giúp quán 4.6 với 2.000 đánh giá đứng trên quán 5.0 với 3 đánh giá. Quán tự thêm dùng điểm của tôi (mặc định 3).

## Lưu ý
- Lưu dữ liệu Places lâu dài là trái điều khoản của Google. Đây là app dùng cá nhân, không đăng lên store, và người dùng đã chấp nhận rủi ro này.
- Nếu đổi máy build hoặc keystore, phải thêm SHA-1 mới vào key.
