# Leica Look (iOS) – Hướng dẫn đăng App Store

Mọi tệp liên quan nằm trong thư mục này:

| Thư mục / tệp | Nội dung |
|---|---|
| `Icons/iOS/` | Bộ icon đủ kích thước (20 → 1024 px). **App Store Connect chỉ cần `Icon-App-Store-1024.png`** (không alpha). |
| `Icons/Variants/` | Icon 1024 bản sáng / tối / đơn sắc (đã gắn sẵn trong `Assets.xcassets` cho iOS 18+). |
| `Icons/GooglePlay-512.png` | Icon 512 px nếu sau này đăng Google Play. |
| `Screenshots/iPhone-6.9in/{vi,en}/` | 6 ảnh 1320×2868 có chữ giới thiệu. Thư mục `{vi,en}_raw` là ảnh thô chưa có khung chữ. |
| `Screenshots/iPad-13in/{vi,en}/` | 6 ảnh 2064×2752. |
| `Metadata/AppStore_vi.md`, `AppStore_en.md` | Name, Subtitle, Promotional text, Keywords, Description, What's New (đã kiểm tra giới hạn ký tự). |

## 1. Việc bạn cần làm trước khi nộp
1. **Tài khoản Apple Developer Program** (99 USD/năm) và chọn đúng Team trong Xcode. Máy bạn có 2 chứng chỉ (Paxanimi Inc – `8T242SV563`, BLAZEUP AI INC – `7KZXMB76AK`); hãy dùng tài khoản **của chủ sở hữu ứng dụng**.
2. **Bundle ID**: hiện là `com.hdc.leicalook`. Nếu bị trùng, đổi trong `ios/project.yml` (`PRODUCT_BUNDLE_IDENTIFIER`) rồi chạy `xcodegen generate`.
3. **Privacy Policy URL** (Apple bắt buộc). Có mẫu ở mục 5; bạn cần đặt nó lên một trang web công khai.
4. **Support URL** (có thể là trang liên hệ / email).
5. Trong AdMob: hoàn tất **Privacy & messaging** (form đồng ý UMP + IDFA explainer) cho app iOS này, và thêm `app-ads.txt` lên website nhà phát triển.

## 2. Build và upload
```bash
cd "ios"
xcodegen generate              # tạo lại LeicaLook.xcodeproj từ project.yml
open LeicaLook.xcodeproj
```
Trong Xcode: chọn target **LeicaLook → Signing & Capabilities** → chọn **Team** → thiết bị **Any iOS Device (arm64)** → **Product ▸ Archive** → **Distribute App ▸ App Store Connect ▸ Upload**.
Bản **Release** dùng ID quảng cáo thật; bản **Debug** luôn dùng ID thử nghiệm của Google.

## 3. Quảng cáo AdMob đã gắn
| Loại | Vị trí | Ghi chú |
|---|---|---|
| Banner (thích ứng) | Thanh cố định phía trên thanh tab, mọi màn hình | Ẩn trong 60 phút sau khi xem video thưởng |
| Rewarded (video) | Sau mỗi **5 ảnh xuất ra**, hiện lời mời “Xem video” | Phải do người dùng đồng ý xem (chính sách AdMob không cho ép video thưởng). Muốn video tự bật không cần hỏi, hãy tạo thêm đơn vị **Interstitial** và báo lại |
| Native | Đầu danh sách Bộ lọc và cuối màn Tạo filter | |

Bộ đếm ảnh đã xuất lưu trong máy (`UserDefaults`, khoá `ads.exportCount`). Đổi mốc 5 ảnh hoặc số phút ẩn banner trong `ios/LeicaLook/App/AdConfig.swift`. Tắt hẳn quảng cáo: `adsEnabled = false`.
**Không bao giờ tự bấm vào quảng cáo thật** của chính bạn (có thể bị khoá tài khoản AdMob). Khi test dùng bản Debug.

## 4. App Privacy (bảng “Nutrition label”) – bản nháp
Quảng cáo dùng Google Mobile Ads SDK nên cần khai báo (đối chiếu lại với trang chính thức của Google “Disclosing Google Mobile Ads SDK data for Apple's App Privacy” trước khi nộp):
- **Data Used to Track You** (khi người dùng cho phép ATT): Identifiers → Device ID.
- **Data Not Linked to You**: Usage Data (Product Interaction, Advertising Data), Diagnostics (Crash/Performance Data), Location (Coarse – suy ra từ IP), Identifiers (Device ID).
- Mục đích: Third-Party Advertising, Analytics. **Không** thu thập: ảnh, tên, email, danh bạ… (ảnh chỉ xử lý trên máy).
- Mã hoá xuất khẩu: đã đặt `ITSAppUsesNonExemptEncryption = NO`.

## 5. Mẫu chính sách quyền riêng tư (đăng lên website)
**Tiếng Việt.** Leica Look xử lý ảnh hoàn toàn trên thiết bị của bạn; ảnh và filter không được tải lên máy chủ nào. Ứng dụng dùng quyền Camera (quét QR, chụp bảng thông số) và quyền lưu vào Ảnh theo yêu cầu của bạn. Ứng dụng hiển thị quảng cáo do Google AdMob cung cấp; Google có thể thu thập mã định danh quảng cáo, dữ liệu sử dụng quảng cáo và vị trí gần đúng theo [chính sách của Google](https://policies.google.com/technologies/ads). Bạn có thể từ chối theo dõi trong Cài đặt iOS và thay đổi lựa chọn đồng ý ngay trong ứng dụng (Cài đặt ▸ Quản lý quyền riêng tư quảng cáo). Liên hệ: *(email của bạn)*.

**English.** Leica Look processes photos entirely on your device; photos and filters are never uploaded. The app uses the Camera (to scan QR codes and capture settings panels) and permission to save to Photos at your request. The app shows ads from Google AdMob; Google may collect advertising identifiers, ad interaction data and approximate location per [Google's policy](https://policies.google.com/technologies/ads). You can decline tracking in iOS Settings and change your consent in the app (Settings ▸ Manage ad privacy). Contact: *(your email)*.

## 6. Thông tin khác khi tạo bản phát hành
- **Category**: Photo & Video. **Age Rating**: 4+ (trả lời “None” cho các câu hỏi nội dung; chọn đúng về quảng cáo nếu form hỏi).
- **Ngôn ngữ**: thêm Vietnamese (chính) và English; dùng hai tệp trong `Metadata/`.
- **Review notes (gợi ý)**: “No login required. To test the Lightroom feature: open the *Create filter* tab, tap *Choose photo*, and pick any screenshot containing Lightroom-style numbers (e.g. ‘Exposure +0.35’). The app reads the text on-device. Ads are Google AdMob; a short rewarded video is offered after every 5 exports.”

## 7. Rủi ro cần cân nhắc (nên đọc)
1. **Nhãn hiệu**: tên app “Leica Look”, tên nhóm/filter “Leica”, “Fujifilm”, “Kodak”, “Ricoh”, “vivo” và việc nhắc “Lightroom” có thể bị Apple từ chối theo mục 5.2 (sở hữu trí tuệ) nếu bạn không có quyền sử dụng. Mình đã bỏ các tên đó khỏi *Keywords* và thêm câu miễn trừ “không liên kết với…” vào Description, nhưng **không thể bảo đảm** Apple chấp nhận. Phương án an toàn nhất: đặt tên app trung tính (ví dụ “Film Look”) và đổi tên nhóm filter thành mô tả chung (“Classic”, “Color film”, “Instant film”…).
2. **Ảnh người** trong ảnh chụp màn hình: bộ ảnh đính kèm chỉ dùng ảnh phong cảnh/đồ ăn miễn phí từ Unsplash (giấy phép cho phép dùng thương mại).
3. **SKAdNetwork**: `Info.plist` có danh sách ID phổ biến của Google nhưng có thể chưa đủ; cập nhật theo danh sách mới nhất trên trang AdMob để tối ưu doanh thu.
4. Quảng cáo chỉ phục vụ đầy đủ sau khi app được **liên kết với bản trên App Store** trong AdMob.
