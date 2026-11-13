# App Privacy (nhãn quyền riêng tư) – cách trả lời trong App Store Connect

App Store Connect → Sắp Tết → **App Privacy** → Get Started.

## "Do you or your third-party partners collect data from this app?" → **No**

→ nhãn hiển thị **"Data Not Collected"**. Không cần hộp thoại ATT (không quảng cáo, không theo dõi).

## Vì sao được khai "No"

Theo Apple, "collect" là gửi dữ liệu ra khỏi máy để bạn hoặc đối tác **giữ lại lâu hơn mức cần để trả lời
ngay yêu cầu đó**. Sắp Tết:

| Dữ liệu | App dùng thế nào | Có "collect" không |
|---|---|---|
| Lịch trên máy (sự kiện, lịch họp) | Đọc ngay trên máy để hiện chấm/tiêu đề trong app và widget | Không – không rời máy |
| Việc cần làm, theme, cài đặt | Lưu trên máy (UserDefaults / App Group dùng chung với widget) | Không |
| Vị trí gần đúng | Gửi toạ độ tới Open-Meteo (thời tiết, không khí) và OpenStreetMap Nominatim (tên phường/thành phố) để trả kết quả ngay | Không – dịch vụ trả kết quả theo thời gian thực, app không có máy chủ riêng lưu lại |
| Ngày giờ sinh (Tử Vi, Bát Tự) | Lập lá số ngay trên máy | Không |
| Cẩm nang Tết | Tải bài viết từ locdaunam.com (trang của chính mình), không gửi dữ liệu người dùng | Không |

Không có tài khoản, không quảng cáo, không SDK phân tích (analytics), không theo dõi.

## Nếu sau này thêm quảng cáo / analytics

Phải khai lại **trước** khi nộp bản đó (Coarse Location, Device ID, Usage Data…) và thêm ATT nếu
quảng cáo cá nhân hoá – xem mẫu bên `GioThanhLe/appstore/app_privacy.md`.
