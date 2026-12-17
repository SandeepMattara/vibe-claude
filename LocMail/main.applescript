-- Lọc Mail: gom mail GitHub và Blazeup Notification vào 2 nhãn riêng trên Gmail.
-- "Mở mail …": mở nhãn tương ứng trên Gmail.
-- "Cài đặt lần đầu": chép code vào clipboard, mở script.google.com để dán rồi Run setup.
set appTitle to "Lọc Mail"
set myIcon to path to resource "applet.icns"
set gmail to "https://mail.google.com/mail/u/0/#label/"

set picked to choose from list {"Mở mail GitHub", "Mở mail Blazeup", "Cài đặt lần đầu"} with title appTitle with prompt "Mail GitHub và Blazeup Notification được gom vào nhãn riêng trên Gmail." default items {"Mở mail GitHub"} OK button name "Mở" cancel button name "Đóng"
if picked is false then return
set b to item 1 of picked

if b is "Mở mail GitHub" then
	open location gmail & "GitHub"
else if b is "Mở mail Blazeup" then
	open location gmail & "Blazeup"
else if b is "Cài đặt lần đầu" then
	set the clipboard to (read (path to resource "Code.gs") as «class utf8»)
	open location "https://script.google.com/create"
	display dialog "Bước 1/2 — Đã chép Code.gs vào clipboard." & return & return & "Trên trang Apps Script vừa mở: xoá code mẫu trong Code.gs, dán (⌘V) vào." & return & return & "Xong thì bấm Tiếp." with title appTitle buttons {"Huỷ", "Tiếp"} default button "Tiếp" cancel button "Huỷ" with icon myIcon
	set the clipboard to (read (path to resource "appsscript.json") as «class utf8»)
	display dialog "Bước 2/2 — Đã chép appsscript.json vào clipboard." & return & return & "1. Project Settings (bánh răng) → bật \"Show appsscript.json manifest file in editor\"." & return & "2. Mở file appsscript.json, xoá hết, dán (⌘V)." & return & "3. Quay lại Code.gs, chọn hàm setup → Run → cấp quyền." & return & return & "Chạy 1 lần là xong, mail mới sẽ tự vào nhãn GitHub / Blazeup." with title appTitle buttons {"Xong"} default button "Xong" with icon myIcon
end if
