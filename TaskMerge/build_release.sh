#!/bin/bash
# Build bản chạy cho Android (.apk) và macOS (.app) vào thư mục release/.
# Chạy trên máy Mac:  ./build_release.sh
set -e
cd "$(dirname "$0")"
flutter pub get
flutter build apk --release
flutter build macos --release
mkdir -p release/android release/macos
cp build/app/outputs/flutter-apk/app-release.apk "release/android/Task Merge.apk"
rm -rf "release/macos/Task Merge.app"
cp -R "build/macos/Build/Products/Release/Task Merge.app" release/macos/
echo "Xong: $(pwd)/release"
