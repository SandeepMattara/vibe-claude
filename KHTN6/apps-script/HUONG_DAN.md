# Hướng dẫn triển khai Apps Script (nhận bài nộp vào Google Drive)

Làm 1 lần, khoảng 10 phút, bằng tài khoản Google của giáo viên.

## 1. Tạo project
1. Mở https://script.google.com → **Dự án mới** (New project).
2. Đặt tên dự án: `KHTN6 Nop Bai`.
3. Xoá hết nội dung file `Code.gs` có sẵn, dán toàn bộ nội dung file `apps-script/Code.gs` trong thư mục app vào. Bấm **Lưu** (Ctrl/Cmd + S).

## 2. Triển khai thành web app
1. Góc trên phải bấm **Triển khai** (Deploy) → **Tùy chọn triển khai mới** (New deployment).
2. Bánh răng cạnh "Chọn loại" → chọn **Ứng dụng web** (Web app).
3. Điền:
   - **Thực thi dưới dạng** (Execute as): **Tôi** (tài khoản giáo viên)
   - **Người có quyền truy cập** (Who has access): **Bất kỳ ai** (Anyone)
4. Bấm **Triển khai** → **Cấp quyền truy cập** → chọn tài khoản → nếu hiện "Google chưa xác minh ứng dụng này" bấm **Nâng cao** → **Đi tới KHTN6 Nop Bai (không an toàn)** → **Cho phép**. (Đây là script của chính bạn, chỉ truy cập Drive của bạn.)
5. Sao chép **URL ứng dụng web** (dạng `https://script.google.com/macros/s/.../exec`).

## 3. Gắn URL vào app
Gửi URL đó cho người làm app (hoặc mở file `api.js`, dán vào dòng `const API_URL = '';` giữa hai dấu nháy) rồi đưa bản mới lên.
Kiểm tra: mở URL trong trình duyệt phải thấy `{"ok":true,"service":"khtn6"}`.

## Dữ liệu nằm ở đâu
- Bài nộp nằm trong thư mục **AppDayHoc** trên Drive của giáo viên (cùng chỗ với thư mục Danh Sach Lop). Đổi thư mục: thêm Script Property `BAINOP_FOLDER_ID` = ID thư mục mới. Nên để thư mục ở chế độ riêng tư.
  - `_packages/` — các gói đề đã phát (không có đáp án).
  - `6a1_ly_b40-b45_20261223/` — mỗi bộ đề một thư mục, đúng cú pháp lớp_môn_từ bài-đến bài_ngày.
    - `6a1_ly_0901234567.json` — bài của từng học sinh (lớp_môn_sđt). Có `receivedAt` là giờ máy chủ Google nhận bài.
- Mỗi mã học sinh chỉ nộp được 1 lần; bài nộp sau bị từ chối, giữ bài đầu tiên.
- Đáp án (key) **không** gửi lên Drive: chỉ lưu ở máy giáo viên đã tạo đề (và file `key.json` tải về).

## Khi sửa Code.gs
Sau khi sửa phải **Triển khai → Quản lý các bản triển khai → bút chì → Phiên bản: Phiên bản mới → Triển khai**. URL giữ nguyên.

## Danh sách lớp từ Drive

- Bỏ file Excel danh sách lớp (.xlsx, .xls, .csv hoặc Google Sheets) vào thư mục **Danh Sach Lop** trên Drive.
- Mặc định script dùng thư mục có ID `1g84rE-mby3j6A7nBxp58GfQWkIoMkziX`. Muốn đổi thư mục: thêm Script Property `CLASS_FOLDER_ID` = ID thư mục mới (phần cuối của link thư mục).
- Lần đầu chạy, Google sẽ hỏi lại quyền truy cập Drive: bấm Cho phép.
- Trong app: Giáo viên → 👥 Danh sách lớp → ☁️ Chọn từ Drive → Nhập lớp này. Chỉ giáo viên (có mã giáo viên) mới lấy được file.
