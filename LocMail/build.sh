#!/bin/zsh
# Build "Lọc Mail.app" vào build/ và tạo alias ra Desktop.
set -e
cd "$(dirname "$0")"
APP_NAME="Lọc Mail"
BUILD="build"
APP="$BUILD/$APP_NAME.app"

rm -rf "$APP"
mkdir -p "$BUILD"

echo "▶ Compile..."
osacompile -o "$APP" main.applescript
cp Code.gs appsscript.json "$APP/Contents/Resources/"

echo "▶ Icon..."
rm -rf "$BUILD/AppIcon.iconset"
swift make_icon.swift "$BUILD/AppIcon.iconset"
iconutil -c icns "$BUILD/AppIcon.iconset" -o "$APP/Contents/Resources/applet.icns"
rm -rf "$BUILD/AppIcon.iconset"
# osacompile gắn icon mặc định qua Assets.car; gỡ đi để macOS dùng applet.icns
plutil -remove CFBundleIconName "$APP/Contents/Info.plist" 2>/dev/null || true
rm -f "$APP/Contents/Resources/Assets.car"

echo "▶ Sign..."
codesign --force --deep --sign - "$APP"

echo "▶ Alias ra Desktop..."
rm -f "$HOME/Desktop/$APP_NAME"
osascript -e "tell application \"Finder\" to make alias file to (POSIX file \"$PWD/$APP\") at (path to desktop folder)" \
          -e "tell application \"Finder\" to set name of result to \"$APP_NAME\"" >/dev/null
touch "$APP"
echo "✅ Xong: $PWD/$APP"
