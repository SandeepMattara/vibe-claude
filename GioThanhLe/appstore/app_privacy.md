# App Privacy (nhãn quyền riêng tư) – cách trả lời trong App Store Connect

## ĐANG DÙNG: quảng cáo TẮT (`kAdsEnabled = false` trong `Flutter/lib/ads.dart`)

Trả lời **"Do you or your third-party partners collect data from this app?" → No**
→ nhãn hiển thị **"Data Not Collected"**. Không cần hộp thoại ATT.

Khi bật lại quảng cáo, phải khai lại theo phần bên dưới **trước** khi nộp bản có quảng cáo.

---

## Khi BẬT lại quảng cáo AdMob

App Store Connect → App → **App Privacy** → Get Started.

App tự nó **không có server, không có tài khoản, không gửi dữ liệu người dùng đi đâu**.
Dữ liệu duy nhất bị thu thập là do **Google AdMob** (banner quảng cáo). Apple yêu cầu khai cả dữ liệu
mà SDK bên thứ ba thu thập, nên phần dưới đây khai theo hướng dẫn chính thức của Google cho AdMob:
https://developers.google.com/admob/ios/privacy/data-disclosure

## "Do you or your third-party partners collect data from this app?" → **Yes**

Chọn các loại dữ liệu sau:

| Loại dữ liệu | Mục đích (Purposes) | Liên kết danh tính (Linked to user)? | Dùng để theo dõi (Tracking)? |
|---|---|---|---|
| **Location → Coarse Location** | Third-Party Advertising | No | Xem mục ATT bên dưới |
| **Identifiers → Device ID** | Third-Party Advertising, Analytics | No | Xem mục ATT bên dưới |
| **Usage Data → Product Interaction** | Third-Party Advertising, Analytics | No | Xem mục ATT bên dưới |
| **Usage Data → Advertising Data** | Third-Party Advertising, Analytics | No | Xem mục ATT bên dưới |
| **Diagnostics → Crash Data** | Analytics | No | No |
| **Diagnostics → Performance Data** | Analytics | No | No |
| **Diagnostics → Other Diagnostic Data** | Analytics | No | No |

**Không** chọn: Contact Info, Health, Financial, Contacts, User Content, Browsing/Search History,
Precise Location, Sensitive Info, Purchases.

### Vì sao KHÔNG khai "Precise Location"
App xin quyền vị trí chính xác nhưng **chỉ tính khoảng cách trên máy**, không gửi toạ độ đi đâu.
Theo Apple, dữ liệu xử lý hoàn toàn trên thiết bị không tính là "collect".

### Tracking (ATT) – cần chọn 1 trong 2 cách TRƯỚC khi nộp

- **Cách A – Quảng cáo cá nhân hoá (doanh thu cao hơn, khuyên dùng):** thêm hộp thoại App Tracking
  Transparency + `NSUserTrackingUsageDescription` + danh sách `SKAdNetworkItems` của Google vào app.
  Khi đó khai **Tracking = Yes** cho Device ID, Product Interaction, Advertising Data, Coarse Location.
- **Cách B – Chỉ quảng cáo không cá nhân hoá:** không hiện ATT, cấu hình AdMob gửi `npa=1`.
  Khai **Tracking = No**.

Hiện tại app **chưa có** hộp thoại ATT (cách A) và **chưa** bật `npa` (cách B) → cần làm một trong hai
trước khi nộp, nếu không dễ bị từ chối theo Guideline 5.1.2. Xem README.md mục "Việc còn phải làm".
