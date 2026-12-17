# LocMail

Google Apps Script gom mail vào nhãn riêng trong Gmail và bỏ khỏi Inbox:
- người gửi `*github.com` → nhãn **GitHub**
- người gửi **Blazeup Notification** → nhãn **Blazeup**

Thêm/bớt quy tắc: sửa `RULES` trong `Code.gs`. Chạy hàm `setup` trên script.google.com (dán `Code.gs` + `appsscript.json`). Chạy lại không sao.

`./build.sh` build `build/Lọc Mail.app` và tạo alias **Lọc Mail** ra Desktop.
- **Mở mail GitHub / Mở mail Blazeup**: mở nhãn tương ứng trên Gmail (`u/0`).
- **Cài đặt lần đầu**: chép `Code.gs` rồi `appsscript.json` vào clipboard, mở script.google.com.
