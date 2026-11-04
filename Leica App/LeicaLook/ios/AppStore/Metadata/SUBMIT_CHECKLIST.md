# Gửi duyệt App Store – cần điền gì

| Lỗi App Store báo | Điền gì |
|---|---|
| Privacy Policy URL | Đưa `PrivacyPolicy.html` lên một địa chỉ web công khai (GitHub Pages / Google Sites / Notion public), dán URL vào App Privacy |
| Support URL (English) | Một trang liên hệ; có thể dùng chính URL chính sách quyền riêng tư |
| Keywords (English) | `photo filter,photo editor,film look,preset,black and white,grain,retro,cinematic,LUT,HSL,color grade` (100 ký tự) |
| Copyright | `2026 Tran Anh Khoa` (hoặc tên của bạn) |
| First name / Last name | Thông tin liên hệ của App Review (tên người liên hệ, số điện thoại, email) |
| Screenshot iPad 13" | Thư mục `Screenshots/iPad-13in/` (2064×2752) |
| App Privacy (do Admin điền) | Xem bảng dưới |

## App Privacy – trả lời gợi ý (vì dùng AdMob + hộp thoại theo dõi)
- **Do you or your third-party partners collect data?** Yes.
- **Data types** (cho quảng cáo của bên thứ ba, AdMob):
  - Identifiers → Device ID: *Used for third-party advertising*; linked to user: No; used to track: **Yes**.
  - Usage Data → Product Interaction / Advertising Data: *Third-party advertising*; track: **Yes**.
  - Location → Coarse Location: *Third-party advertising*; track: **Yes** (AdMob suy ra từ IP).
  - Diagnostics → Crash/Performance data: *App functionality / analytics*; track: No.
- **Tracking**: Yes (vì app có `NSUserTrackingUsageDescription` và hiện hộp thoại ATT).
- Ảnh không được thu thập (xử lý trên máy) → không khai Photos.

Nếu muốn khai "không theo dõi": bỏ hộp thoại ATT và `NSUserTrackingUsageDescription`, chỉ phát quảng cáo không cá nhân hoá (cần build mới).
