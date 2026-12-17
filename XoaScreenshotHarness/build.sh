#!/bin/bash
# Biên dịch main.applescript ra app ngoài Desktop.
# - Chưa có app: tạo mới bằng osacompile, gắn icon, ký ad-hoc.
# - Đã có app: chỉ thay script (giữ bundle, icon và quyền Finder đã cấp) rồi ký lại.
set -e
cd "$(dirname "$0")"
APP="$HOME/Desktop/Xoá Screenshot Harness.app"

if [ -d "$APP" ]; then
  TMP="$(mktemp -d)"
  osacompile -o "$TMP/main.scpt" main.applescript
  cp "$TMP/main.scpt" "$APP/Contents/Resources/Scripts/main.scpt"
  rm -rf "$TMP"
else
  osacompile -o "$APP" main.applescript
fi
cp applet.icns "$APP/Contents/Resources/applet.icns"
# osacompile gắn icon mặc định qua Assets.car; gỡ đi để macOS dùng applet.icns của mình
plutil -remove CFBundleIconName "$APP/Contents/Info.plist" 2>/dev/null || true
rm -f "$APP/Contents/Resources/Assets.car"
codesign --force --deep -s - "$APP"
touch "$APP"
echo "✓ Đã cập nhật: $APP"
