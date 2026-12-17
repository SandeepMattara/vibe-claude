-- Xoá Screenshot Harness
-- Quét mọi file hình ảnh (mọi cấp thư mục con) trong các thư mục dưới đây, Clear = chuyển vào Thùng rác.
-- Hai thư mục /private/tmp/claude-501/... là thư mục dự án của Claude Code (ảnh dán, ảnh tạm trong scratchpad).
set claudeTmp to "/private/tmp/claude-501/"
set sources to {¬
	"/Users/hungdaica/Desktop/Terralogic/blazeup-harness/work/mobile-shots", ¬
	claudeTmp & "-Users-hungdaica-Desktop-Terralogic-blazeup-harness", ¬
	claudeTmp & "-Users-hungdaica-Desktop-Vibe-Claude"}

on listCmd(base)
	set exts to {"png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "bmp", "tif", "tiff", "svg", "ico", "icns"}
	set expr to ""
	repeat with e in exts
		if expr is not "" then set expr to expr & " -o "
		set expr to expr & "-iname '*." & e & "'"
	end repeat
	return "find " & quoted form of base & " -type f \\( " & expr & " \\) 2>/dev/null; true"
end listCmd

set allFiles to {}
set summary to ""
repeat with base in sources
	set outText to do shell script listCmd(contents of base)
	if outText is "" then
		set found to {}
	else
		set found to paragraphs of outText
	end if
	set allFiles to allFiles & found
	set summary to summary & (contents of base) & return & "      " & (count of found) & " ảnh" & return & return
end repeat
set n to count of allFiles

set myIcon to path to resource "applet.icns"
set r to display dialog ("Thư mục ảnh chụp màn hình:" & return & return & summary & "Tổng cộng " & n & " ảnh.") with title "Xoá Screenshot Harness" buttons {"Đóng", "Mở thư mục", "Clear"} default button "Mở thư mục" cancel button "Đóng" with icon myIcon
set b to button returned of r

if b is "Mở thư mục" then
	repeat with base in sources
		do shell script "[ -d " & quoted form of (contents of base) & " ] && open " & quoted form of (contents of base) & "; true"
	end repeat
else if b is "Clear" then
	if n is 0 then
		display notification "Không có ảnh nào để xoá" with title "Xoá Screenshot Harness"
		return
	end if
	set toTrash to {}
	repeat with f in allFiles
		try
			set end of toTrash to (POSIX file (contents of f) as alias)
		end try
	end repeat
	tell application "Finder" to delete toTrash
	display notification ("Đã chuyển " & (count of toTrash) & " ảnh vào Thùng rác") with title "Xoá Screenshot Harness"
end if
