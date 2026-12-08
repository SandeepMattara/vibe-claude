-- Chuyen tablet giua "man hinh thu 3 cua Mac" va "Android".
-- App nay goi switcher/chuyen-che-do.sh nam canh no.
on run
	set appFolder to do shell script "dirname " & quoted form of POSIX path of (path to me)
	set script_ to appFolder & "/switcher/chuyen-che-do.sh"
	try
		do shell script "test -x " & quoted form of script_
	on error
		display alert "Khong tim thay switcher/chuyen-che-do.sh" message "App phai nam cung thu muc voi thu muc switcher." as critical
		return
	end try

	set current to do shell script quoted form of script_ & " status"
	if current is "mac" then
		set msg to "Hien tai: tablet dang la MAN HINH THU 3 cua Mac."
		set defaultBtn to "📱 Android"
	else if current is "android" then
		set msg to "Hien tai: tablet dang chay ANDROID (dung chuot/ban phim Mac)."
		set defaultBtn to "🖥 Man hinh thu 3"
	else
		set msg to "Tablet chua ket noi che do nao."
		set defaultBtn to "📱 Android"
	end if

	set choice to button returned of (display dialog msg & return & return & "Chon che do muon dung:" with title "Chuyen man hinh tablet" buttons {"Huy", "🖥 Man hinh thu 3", "📱 Android"} default button defaultBtn cancel button "Huy")
	if choice is "🖥 Man hinh thu 3" then
		set modeArg to "mac"
	else
		set modeArg to "android"
	end if

	display notification "Dang chuyen, vui long doi khoang 10 giay..." with title "Chuyen man hinh tablet"
	try
		set out to do shell script quoted form of script_ & " " & modeArg & " 2>&1"
	on error errText
		set out to errText
	end try

	set resultLine to last paragraph of out
	if resultLine starts with "RESULT|ok|" then
		display notification (text 11 thru -1 of resultLine) with title "Chuyen man hinh tablet" sound name "Glass"
	else
		if resultLine starts with "RESULT|fail|" then
			set reason to text 13 thru -1 of resultLine
		else
			set reason to out
		end if
		display alert "Chuyen che do that bai" message reason as warning
	end if
end run
