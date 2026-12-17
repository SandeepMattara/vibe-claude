set shotDir to "/Users/hungdaica/Desktop/Terralogic/blazeup-harness/work/mobile-shots"
set cntCmd to "find " & quoted form of shotDir & " -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \\) | wc -l | tr -d ' '"
set n to (do shell script cntCmd) as integer
set myIcon to path to resource "applet.icns"
set r to display dialog ("Thư mục ảnh chụp màn hình của harness:" & return & return & shotDir & return & return & "Hiện có " & n & " ảnh.") with title "Xoá Screenshot Harness" buttons {"Đóng", "Mở thư mục", "Clear"} default button "Mở thư mục" cancel button "Đóng" with icon myIcon
set b to button returned of r
if b is "Mở thư mục" then
	do shell script "open " & quoted form of shotDir
else if b is "Clear" then
	if n is 0 then
		display notification "Không có ảnh nào để xoá" with title "Xoá Screenshot Harness"
		return
	end if
	tell application "Finder"
		delete (every file of folder (POSIX file shotDir as alias) whose name extension is in {"png", "jpg", "jpeg", "PNG", "JPG", "JPEG"})
	end tell
	display notification ("Đã chuyển " & n & " ảnh vào Thùng rác") with title "Xoá Screenshot Harness"
end if

