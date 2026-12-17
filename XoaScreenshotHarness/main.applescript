-- Xoá Screenshot Harness
-- Mỗi nguồn: {thư mục gốc, kiểu quét}
--   "flat"   = ảnh nằm trực tiếp trong thư mục
--   "claude" = thư mục dự án Claude Code trong /private/tmp/claude-501, ảnh dán nằm ở <phiên>/images/
set claudeTmp to "/private/tmp/claude-501/"
set sources to {¬
	{"/Users/hungdaica/Desktop/Terralogic/blazeup-harness/work/mobile-shots", "flat"}, ¬
	{claudeTmp & "-Users-hungdaica-Desktop-Terralogic-blazeup-harness", "claude"}, ¬
	{claudeTmp & "-Users-hungdaica-Desktop-Vibe-Claude", "claude"}}

on listCmd(base, scanMode)
	set ext to "\\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \\)"
	if scanMode is "flat" then
		return "find " & quoted form of base & " -maxdepth 1 -type f " & ext & " 2>/dev/null; true"
	else
		return "find " & quoted form of base & " -mindepth 3 -maxdepth 3 -type f -path '*/images/*' " & ext & " 2>/dev/null; true"
	end if
end listCmd

set allFiles to {}
set summary to ""
repeat with s in sources
	set base to item 1 of s
	set scanMode to item 2 of s
	set outText to do shell script listCmd(base, scanMode)
	if outText is "" then
		set found to {}
	else
		set found to paragraphs of outText
	end if
	set allFiles to allFiles & found
	set summary to summary & base & return & "      " & (count of found) & " ảnh" & return & return
end repeat
set n to count of allFiles

set myIcon to path to resource "applet.icns"
set r to display dialog ("Thư mục ảnh chụp màn hình:" & return & return & summary & "Tổng cộng " & n & " ảnh.") with title "Xoá Screenshot Harness" buttons {"Đóng", "Mở thư mục", "Clear"} default button "Mở thư mục" cancel button "Đóng" with icon myIcon
set b to button returned of r

if b is "Mở thư mục" then
	repeat with s in sources
		do shell script "[ -d " & quoted form of (item 1 of s) & " ] && open " & quoted form of (item 1 of s) & "; true"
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
