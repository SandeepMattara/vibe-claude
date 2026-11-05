# Hồ sơ đưa "Giờ Thánh Lễ" lên App Store

## Có gì trong thư mục này

| File / thư mục | Dùng cho |
|---|---|
| `metadata_vi.md` | Tên, phụ đề, mô tả, từ khoá, What's New, danh mục, xếp hạng tuổi, ghi chú cho người duyệt (tiếng Việt – ngôn ngữ chính) |
| `metadata_en.md` | Bản tiếng Anh (không bắt buộc, giúp người tìm bằng tiếng Anh) |
| `app_privacy.md` | Cách trả lời mục **App Privacy** (nhãn quyền riêng tư) |
| `privacy_policy.html` | Trang Chính sách quyền riêng tư – cần đưa lên web để lấy **Privacy Policy URL** |
| `support.html` | Trang Hỗ trợ – lấy **Support URL** |
| `icon/AppIcon-1024.png` | Icon 1024×1024, không trong suốt (App Store Connect tự lấy từ bản build, file này để dự phòng) |
| `screenshots/iphone-6.9/` | 6 ảnh 1320×2868 cho iPhone 6,9" – kéo thả thẳng vào App Store Connect |
| `screenshots/ipad-13/` | 6 ảnh 2064×2752 cho iPad 13" (bắt buộc vì app hỗ trợ iPad) |
| `raw/`, `raw-ipad/` | Ảnh chụp gốc từ simulator (chưa dàn trang) |
| `make_screenshots.py` | Script dàn trang ảnh từ `raw/` |

## Việc còn phải làm trước khi nộp (quan trọng)

1. **Tài khoản Apple Developer trả phí** (99 USD/năm). Team "Nhoc Con" (QA96HFGN59) đang dùng để ký –
   cần kiểm tra đó là tài khoản trả phí; tài khoản miễn phí **không** nộp App Store được.
2. **Quảng cáo đang TẮT** (`kAdsEnabled = false` trong `Flutter/lib/ads.dart`) → App Privacy khai "Data Not Collected", không cần ATT. Khi bật lại: đổi thành `true`, thêm ATT, khai lại App Privacy (xem `app_privacy.md`).
3. **AdMob App ID riêng cho iOS** – chỉ cần khi bật lại quảng cáo.
4. **Đưa 2 trang `privacy_policy.html` và `support.html` lên web** (GitHub Pages, Netlify, Google Sites…)
   và thay `EMAIL_HO_TRO` trong 2 file bằng email hỗ trợ thật.
5. **iPad:** app hỗ trợ cả iPad, đã có ảnh iPad 13" trong `screenshots/ipad-13/`.
6. **Quyền dùng nội dung (Guideline 5.2.2):** giờ lễ, Lời Chúa, Lịch lấy từ tgpsaigon.net và
   netdepconggiao.com. Apple có thể hỏi giấy phép dùng nội dung bên thứ ba. Nên email xin phép 2 trang
   này (banbientap@tgpsaigon.net và trang Liên hệ của netdepconggiao.com) và giữ thư đồng ý để trả lời
   khi bị hỏi. App đã ghi nguồn trong mô tả và trong bài đọc.
7. Điền **Copyright**, thông tin liên hệ cho người duyệt trong `metadata_vi.md`.

## Các bước nộp

1. App Store Connect → Apps → **+ New App**: Platform iOS, Name `Giờ Thánh Lễ`, Primary language
   Vietnamese, Bundle ID `com.hdc.thanhle` (đăng ký Bundle ID ở developer.apple.com trước nếu
   chưa có), SKU `giothanhle-ios-001`.
2. Điền nội dung từ `metadata_vi.md` (+ `metadata_en.md` nếu thêm tiếng Anh), kéo ảnh từ
   `screenshots/iphone-6.9/`.
3. App Privacy: theo `app_privacy.md`. Pricing: Free. Age rating: theo `metadata_vi.md`.
4. Build & upload:
   ```
   cd Flutter
   flutter build ipa --release
   ```
   Rồi mở `build/ios/archive/Runner.xcarchive` bằng Xcode → Distribute App → App Store Connect,
   hoặc kéo file `.ipa` trong `build/ios/ipa/` vào app **Transporter**.
5. Chọn build vừa upload trong trang phiên bản → **Add for Review** → Submit.

## Chụp lại ảnh khi giao diện thay đổi

```
# simulator iPhone 17 Pro Max (6,9") đã tạo: "AppStore 6.9"
SIM=181E5853-59E7-4B91-BE48-2F9C3683AC4E
xcrun simctl boot $SIM; xcrun simctl ui $SIM appearance light
xcrun simctl status_bar $SIM override --time 9:41 --batteryState charged --batteryLevel 100
cd Flutter
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart --dart-define=SCREENSHOT=true -d $SIM
cd ../appstore && python3 make_screenshots.py

# iPad 13" (simulator "AppStore iPad 13")
cd ../Flutter
SHOT_DIR=-ipad flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart --dart-define=SCREENSHOT=true \
  -d 3352DCD5-367A-4C09-AFF5-3D5B1AC766CE
cd ../appstore && python3 make_screenshots.py ipad
```
Chế độ `SCREENSHOT=true` ẩn quảng cáo và cố định vị trí ở Nhà thờ Đức Bà Sài Gòn.
