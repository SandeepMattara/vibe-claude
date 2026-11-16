# Hồ sơ đưa "Ma Có Thật" lên App Store

## Có gì trong thư mục này

| File / thư mục | Dùng cho |
|---|---|
| `metadata_vi.md` | Tên, phụ đề, mô tả, từ khoá, danh mục, xếp hạng tuổi, ghi chú cho người duyệt (tiếng Việt – ngôn ngữ chính) |
| `metadata_en.md` | Bản tiếng Anh (không bắt buộc) |
| `app_privacy.md` | Cách trả lời mục **App Privacy** (bản 1.0: Data Not Collected) |
| `privacy_policy.html` | Trang Chính sách quyền riêng tư – đưa lên web để lấy **Privacy Policy URL** |
| `support.html` | Trang Hỗ trợ – lấy **Support URL** |
| `icon/AppIcon-1024.png` | Icon 1024×1024, không trong suốt (App Store Connect tự lấy từ build, file này dự phòng) |
| `screenshots/iphone-6.9/` | 6 ảnh 1320×2868 cho iPhone 6,9" – kéo thả vào App Store Connect |
| `raw/` | Ảnh chụp gốc từ simulator |
| `make_screenshots.py` | Script dàn trang ảnh từ `raw/` (chạy bằng `/usr/bin/python3`, có Pillow) |

## Đã làm

- Bundle ID `com.hdc.chuyenmane` (iOS + Android), team Tran Anh Khoa `49XU2YLN59`, profile **ChuyenMa**.
- Build **1.0.0 (1)** đã archive và **upload lên App Store Connect / TestFlight** ngày 10/11/2026.
- App chỉ chạy trên iPhone, khoá dọc, đã khai `ITSAppUsesNonExemptEncryption = NO`.
- Quảng cáo **tắt** ở bản phát hành (chưa có ID AdMob thật).

## Việc còn phải làm trước khi nộp duyệt

1. **Tạo app trong App Store Connect** (nếu chưa): Apps → + New App → iOS, Name theo `metadata_vi.md`,
   Primary language Vietnamese, Bundle ID `com.hdc.chuyenmane`, SKU `macothat-ios-001`.
2. **Đưa `privacy_policy.html` và `support.html` lên web** (GitHub Pages, Netlify, Google Sites…) và thay
   `EMAIL_HO_TRO` bằng email hỗ trợ thật.
3. **Quyền dùng nội dung – rủi ro lớn nhất khi duyệt (Guideline 5.2.1 / 5.2.2 / 5.2.3):**
   truyện chữ lấy từ Wattpad, truyenmacothat.net; truyện MP3 từ nghetruyenma.net (file trên archive.org);
   video YouTube. Apple thường yêu cầu **giấy phép/thư đồng ý** của chủ nội dung khi app phân phối nội dung
   của bên thứ ba. Nên email xin phép các trang nguồn (và tác giả bộ "Truyện Ma Có Thật" trên Wattpad) và giữ
   thư trả lời để đính kèm khi Apple hỏi. Video YouTube dùng trình phát nhúng chính thức – được phép.
4. **YouTube API key:** vào Google Cloud → Credentials → key → *Application restrictions* nên đặt
   **iOS apps** với bundle `com.hdc.chuyenmane` (và **Android apps** `com.hdc.chuyenmane` + SHA-1).
   Lưu ý: app iOS hiện chưa gửi header `X-Ios-Bundle-Identifier` – nếu giới hạn iOS thì cần bổ sung trước.
5. **Deployment target:** đang là iOS 13. Apple cảnh báo từ 04/2027 phải ≥ iOS 15 – nên nâng ở bản sau.
6. Điền **Contact Information** cho người duyệt và chọn build 1.0.0 (1) trong trang phiên bản → Add for Review.

## Build & upload bản mới (không ra .ipa)

```
cd app
# tăng build number trong pubspec.yaml (vd 1.0.0+2) trước mỗi lần upload
security unlock-keychain -p gtlbuild ~/Library/Keychains/gtl-build.keychain-db
flutter build ios --release --config-only --dart-define=YT_KEY=$(cat ../.youtube_key)
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/ios/archive/Runner.xcarchive archive
# ExportOptions + destination=upload -> đẩy thẳng lên App Store Connect
sed 's#<key>uploadSymbols</key><true/>#&<key>destination</key><string>upload</string>#' \
  ios/ExportOptions.plist > /tmp/ExportUpload.plist
xcodebuild -exportArchive -archivePath build/ios/archive/Runner.xcarchive \
  -exportOptionsPlist /tmp/ExportUpload.plist -exportPath /tmp/export -allowProvisioningUpdates
```

## Chụp lại ảnh khi giao diện thay đổi

```
SIM=181E5853-59E7-4B91-BE48-2F9C3683AC4E   # simulator "AppStore 6.9"
xcrun simctl boot $SIM; xcrun simctl ui $SIM appearance light
xcrun simctl status_bar $SIM override --time 9:41 --batteryState charged --batteryLevel 100
cd app
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart --dart-define=SCREENSHOT=true -d $SIM
cd ../appstore && /usr/bin/python3 make_screenshots.py
```
Chế độ `SCREENSHOT=true` ẩn quảng cáo.

## Lần duyệt 1 (13/11/2026) bị từ chối – cách đã xử lý

| Lỗi | Nguyên nhân | Sửa (không cần build mới) |
|---|---|---|
| 5.1.2(i) – tracking không có ATT | Nhãn App Privacy khai Advertising Data / Device ID / Coarse Location dùng để tracking, trong khi bản 1.0 không có quảng cáo | App Privacy → khai lại **Data Not Collected** (xem `app_privacy.md`) |
| 2.1 – China mainland | Có nội dung sách/truyện, cần giấy phép xuất bản Trung Quốc | Pricing and Availability → **bỏ chọn China mainland** |
| 2.3.6 – Age Rating | Chọn mức kinh dị thấp hơn thực tế | Age Rating → **Horror/Fear Themes = Frequent** |
