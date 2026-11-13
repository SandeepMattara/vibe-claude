#!/bin/bash
# Chụp ảnh gốc App Store vào appstore/raw/ trên simulator iPhone 17 (6,3").
# Bài test in "SHOT:<tên>" ở mỗi màn; script chụp màn simulator ngay lúc đó.
set -e
SIM=${SIM:-556AE380-7436-4297-B754-4944E1233D78}
DIR="$(cd "$(dirname "$0")" && pwd)"
LOG="$(mktemp)"
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
xcrun simctl ui "$SIM" appearance light
xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl location "$SIM" set 10.7769,106.7009
mkdir -p "$DIR/raw"
cd "$DIR/../Flutter"
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/screenshots_test.dart \
  --dart-define=SCREENSHOT=true -d "$SIM" > "$LOG" 2>&1 &
DRIVE=$!
tail -n +1 -F "$LOG" 2>/dev/null | while read -r line; do
  case "$line" in
    *SHOT:*) name="${line##*SHOT:}"; xcrun simctl io "$SIM" screenshot "$DIR/raw/$name.png" >/dev/null 2>&1 && echo "chụp $name" ;;
    *"All tests passed"*|*"Some tests failed"*) break ;;
  esac
done
wait $DRIVE
tail -3 "$LOG"
