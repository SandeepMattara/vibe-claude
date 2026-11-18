#!/bin/bash
# Build file .ipa Ad Hoc (team Khoa Tran) để cài qua Diawi, không cần Chế độ nhà phát triển.
# Cần: 2 profile Ad Hoc "Viec Cua Toi AdHoc" + "Viec Cua Toi Widget AdHoc" đã cài
# (mở đúp file .mobileprovision), chứng chỉ "Apple Distribution: Tran Anh Khoa" trong keychain.
# Kết quả: build/ios/adhoc/*.ipa -> tải lên diawi.com
set -euo pipefail
export LANG=en_US.UTF-8
cd "$(dirname "$0")/.."

flutter build ios --release --no-codesign
cd ios
ARCHIVE=../build/ios/archive/AdHoc.xcarchive
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Release \
  -archivePath "$ARCHIVE" -destination 'generic/platform=iOS' archive \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=49XU2YLN59 CODE_SIGN_IDENTITY="Apple Distribution" \
  VCT_APP_PROFILE="Viec Cua Toi AdHoc" VCT_WIDGET_PROFILE="Viec Cua Toi Widget AdHoc"
xcodebuild -exportArchive -archivePath "$ARCHIVE" \
  -exportOptionsPlist ExportOptions-AdHoc.plist -exportPath ../build/ios/adhoc
ls -lh ../build/ios/adhoc/*.ipa
