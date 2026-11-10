# App Privacy (nhãn quyền riêng tư) – cách trả lời trong App Store Connect

## Bản 1.0: "Data Not Collected"

App Store Connect → App → **App Privacy** → Get Started →
**"Do you or your third-party partners collect data from this app?" → No**.

Lý do trả lời No:
- App **không có tài khoản, không có máy chủ riêng**, không gửi dữ liệu người dùng đi đâu.
- Tiến độ đọc/nghe, mục yêu thích, danh sách video đã tải… chỉ lưu **trên máy** (SharedPreferences, file trong thư mục app).
  Theo Apple, dữ liệu chỉ xử lý trên thiết bị không tính là "collect".
- **Quảng cáo AdMob đang tắt ở bản phát hành** (`kAdsEnabled` trong `app/lib/ads.dart` chỉ bật khi đã điền
  ID quảng cáo thật). SDK có trong app nhưng không được khởi tạo, không gửi dữ liệu.
- Các yêu cầu mạng của app chỉ để **tải nội dung** (trang nghetruyenma.net, file MP3 trên archive.org,
  RSS/YouTube Data API để lấy danh sách video, ảnh bìa) – không kèm định danh người dùng.
- Video phát bằng **trình phát YouTube nhúng chính thức**; YouTube/Google áp dụng chính sách riêng của họ
  khi phát video (đã ghi trong `privacy_policy.html`).

Không cần hộp thoại App Tracking Transparency (ATT).

---

## Khi BẬT quảng cáo AdMob (bản sau)

Điền ID thật vào `AdIds._bannerReal` (`app/lib/ads.dart`) và App ID iOS vào `GADApplicationIdentifier`
(`app/ios/Runner/Info.plist`), rồi khai lại **trước** khi nộp:

**"Do you or your third-party partners collect data from this app?" → Yes**

| Loại dữ liệu | Mục đích | Linked to user? | Tracking? |
|---|---|---|---|
| Location → Coarse Location | Third-Party Advertising | No | theo lựa chọn ATT |
| Identifiers → Device ID | Third-Party Advertising, Analytics | No | theo lựa chọn ATT |
| Usage Data → Product Interaction | Third-Party Advertising, Analytics | No | theo lựa chọn ATT |
| Usage Data → Advertising Data | Third-Party Advertising, Analytics | No | theo lựa chọn ATT |
| Diagnostics → Crash / Performance / Other | Analytics | No | No |

Chọn 1 trong 2:
- **A – Quảng cáo cá nhân hoá:** thêm hộp thoại ATT + `NSUserTrackingUsageDescription` + `SKAdNetworkItems`
  của Google; khai Tracking = Yes.
- **B – Chỉ quảng cáo không cá nhân hoá:** gửi `npa=1`, không cần ATT; khai Tracking = No.

Tham khảo: https://developers.google.com/admob/ios/privacy/data-disclosure
