# Hồ sơ đưa "Sắp Tết" lên App Store

## Có gì trong thư mục này

| File / thư mục | Dùng cho |
|---|---|
| `metadata_vi.md` | Tên, phụ đề, mô tả, từ khoá, danh mục, xếp hạng tuổi, ghi chú cho người duyệt (tiếng Việt – ngôn ngữ chính) |
| `metadata_en.md` | Bản tiếng Anh (không bắt buộc) |
| `app_privacy.md` | Cách trả lời mục **App Privacy** → "Data Not Collected" |
| `privacy_policy.html` | Trang Chính sách quyền riêng tư – đưa lên web để lấy **Privacy Policy URL** |
| `support.html` | Trang Hỗ trợ – lấy **Support URL** |
| `screenshots/iphone-6.3/` | 7 ảnh 1206×2622 cho iPhone 6,3" – kéo thả vào App Store Connect |
| `screenshots/ipad-13/` | 7 ảnh 2064×2752 cho iPad 13" (bắt buộc vì app hỗ trợ iPad) – phóng từ ảnh iPhone |
| `raw/` | Ảnh chụp gốc từ simulator iPhone 17 (chưa dàn trang) |
| `make_screenshots.py` | Script dàn trang ảnh từ `raw/` ra cả 2 cỡ |

Icon: App Store Connect tự lấy từ bản build (`Flutter/ios/Runner/Assets.xcassets/AppIcon.appiconset`).

## Việc còn phải làm trước khi nộp

1. **Đưa `privacy_policy.html` và `support.html` lên web** (có thể đặt trên locdaunam.com, GitHub Pages…)
   và thay `EMAIL_HO_TRO` trong 2 file bằng email hỗ trợ thật.
2. Điền **Copyright** và thông tin liên hệ cho người duyệt trong `metadata_vi.md`.
3. **Xếp hạng tuổi:** khai *Simulated Gambling = Infrequent/Mild* vì có bầu cua (xu ảo) – xem `metadata_vi.md`.
4. **Rủi ro Guideline 4.3(b):** Apple coi bói toán/tử vi là nhóm "bão hoà" và hay từ chối app chỉ có
   bói toán. Sắp Tết mạnh ở lịch âm, đếm ngược, widget, nên mô tả và ảnh đặt các phần này lên đầu.
   Nếu bị hỏi, trả lời nhấn mạnh app là tiện ích lịch & Tết, tử vi chỉ là một phần.
5. **Màn khởi động** vẫn là hình mặc định của Flutter (Apple chỉ cảnh báo, không chặn) – nên thay
   bằng nền màu theme + logo.

## Các bước nộp

1. App Store Connect → Apps → **Sắp Tết** (đã tạo, Bundle ID `com.hdc.saptet`, team Tran Anh Khoa).
2. Điền nội dung từ `metadata_vi.md` (+ `metadata_en.md` nếu thêm tiếng Anh), kéo ảnh từ
   `screenshots/iphone-6.3/` vào mục iPhone 6,3" và `screenshots/ipad-13/` vào mục iPad 13".
3. App Privacy: theo `app_privacy.md`. Pricing: Free. Age rating: theo `metadata_vi.md`.
4. Build & upload (tăng số build mỗi lần, trong `Flutter/pubspec.yaml`):
   ```
   security unlock-keychain -p gtlbuild ~/Library/Keychains/gtl-build.keychain-db
   cd Flutter
   flutter build ipa --release --export-options-plist=ios/ExportOptions-AppStore.plist
   xcodebuild -exportArchive -archivePath build/ios/archive/Runner.xcarchive \
     -exportOptionsPlist ios/ExportOptions-Upload.plist -exportPath build/ios/upload -allowProvisioningUpdates
   ```
   Lỗi "Failed to Use Accounts" → đăng nhập lại tài khoản trong Xcode → Settings → Accounts.
5. Chọn build trong trang phiên bản → **Add for Review** → Submit.

## Chụp lại ảnh khi giao diện thay đổi

```
cd appstore
./shoot.sh                  # simulator iPhone 17 (6,3"), chụp ảnh gốc vào raw/
python3 make_screenshots.py # dàn ra screenshots/iphone-6.3/ và screenshots/ipad-13/
```
`shoot.sh` khởi động simulator, đặt giờ 9:41, vị trí TP.HCM rồi chạy bài test với `SCREENSHOT=true`
(app không bật hộp hỏi quyền). Mỗi màn bài test in `SHOT:<tên>`, script chụp bằng `xcrun simctl io screenshot`
nên ảnh có emoji thời tiết và thanh trạng thái thật.

Nếu ảnh ra trắng trơn: một hộp hỏi quyền cũ đang kẹt trên simulator → `xcrun simctl shutdown <SIM>` rồi chạy lại.
