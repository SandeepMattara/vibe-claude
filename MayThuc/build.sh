#!/bin/zsh
# Build "Máy Thức.app" và tạo alias ra Desktop.
set -e
cd "$(dirname "$0")"
APP_NAME="Máy Thức"
BUILD="build"
APP="$BUILD/$APP_NAME.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "▶ Compile..."
swiftc -O -parse-as-library -target arm64-apple-macos13.0 Sources/main.swift -o "$BUILD/MayThuc-arm64"
swiftc -O -parse-as-library -target x86_64-apple-macos13.0 Sources/main.swift -o "$BUILD/MayThuc-x86_64"
lipo -create "$BUILD/MayThuc-arm64" "$BUILD/MayThuc-x86_64" -output "$APP/Contents/MacOS/MayThuc"
rm "$BUILD/MayThuc-arm64" "$BUILD/MayThuc-x86_64"

echo "▶ Icon..."
rm -rf "$BUILD/AppIcon.iconset"
swift make_icon.swift "$BUILD/AppIcon.iconset"
iconutil -c icns "$BUILD/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$BUILD/AppIcon.iconset"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>com.vibeclaude.maythuc</string>
  <key>CFBundleExecutable</key><string>MayThuc</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Cần quyền admin để giữ máy chạy khi gập nắp.</string>
</dict></plist>
PLIST

echo "▶ Sign..."
codesign --force --deep --sign - "$APP"

echo "▶ Alias ra Desktop..."
ALIAS="$HOME/Desktop/$APP_NAME"
rm -f "$ALIAS"
osascript -e "tell application \"Finder\" to make alias file to (POSIX file \"$PWD/$APP\") at (path to desktop folder)" \
          -e "tell application \"Finder\" to set name of result to \"$APP_NAME\"" >/dev/null
touch "$APP"
echo "✅ Xong: $PWD/$APP"
