@echo off
REM Build ban chay cho Windows vao thu muc release\windows (tuong duong build_release.sh tren Mac).
REM Chay tren may Windows da cai Flutter + Visual Studio (Desktop development with C++):
REM   build_windows.bat
cd /d "%~dp0"
call flutter pub get || exit /b 1
call flutter build windows --release || exit /b 1
if exist release\windows rmdir /s /q release\windows
mkdir release\windows
xcopy /e /i /y build\windows\x64\runner\Release release\windows >nul
echo Xong: mo "release\windows\Task Merge.exe"
