#!/bin/bash
# Build ViecDaLam dưới bundle của Sắp Tết (com.hdc.saptet, team Khoa Tran) để đưa lên TestFlight.
# Tạm đổi bundle id + app group sang của Sắp Tết, build xong tự khôi phục (không commit thay đổi).
# Cần: profile "Sap Tet Dist" + "Sap Tet Widget Dist" đã cài, chứng chỉ "Apple Distribution: Tran Anh Khoa".
# Version phải lớn hơn bản Sắp Tết đã lên store. Mỗi lần upload tăng BUILD_NUMBER.
#   VERSION=1.0.1 BUILD_NUMBER=1 ios/build_testflight.sh
# Upload: đặt ASC_KEY_ID + ASC_ISSUER_ID (key .p8 trong ~/.appstoreconnect/private_keys/),
# nếu không thì kéo file .ipa vào app Transporter.
# CẢNH BÁO: KHÔNG bấm "Submit for Review" với build này -> sẽ thay app Sắp Tết trên store.
set -euo pipefail
export LANG=en_US.UTF-8
cd "$(dirname "$0")/.."

VERSION="${VERSION:-1.0.1}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

FILES=(
  ios/Runner.xcodeproj/project.pbxproj
  ios/Runner/Runner.entitlements
  ios/ViecWidget/ViecWidget.entitlements
  ios/ViecWidget/WidgetStore.swift
  lib/app_config.dart
)
BACKUP=$(mktemp -d)
for f in "${FILES[@]}"; do mkdir -p "$BACKUP/$(dirname "$f")"; cp "$f" "$BACKUP/$f"; done
restore() { for f in "${FILES[@]}"; do cp "$BACKUP/$f" "$f"; done; rm -rf "$BACKUP"; echo "Đã khôi phục bundle id ViecDaLam."; }
trap restore EXIT

sed -i '' -e 's/com\.hdc\.vieccuatoi\.ViecWidget/com.hdc.saptet.widget/g' \
          -e 's/com\.hdc\.vieccuatoi/com.hdc.saptet/g' ios/Runner.xcodeproj/project.pbxproj
sed -i '' 's/group\.com\.hdc\.vieccuatoi/group.com.hdc.saptet/g' \
  ios/Runner/Runner.entitlements ios/ViecWidget/ViecWidget.entitlements \
  ios/ViecWidget/WidgetStore.swift lib/app_config.dart

flutter build ios --release --no-codesign --build-name "$VERSION" --build-number "$BUILD_NUMBER"
cd ios
ARCHIVE=../build/ios/archive/AppStore.xcarchive
rm -rf "$ARCHIVE" ../build/ios/appstore
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Release \
  -archivePath "$ARCHIVE" -destination 'generic/platform=iOS' archive \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=49XU2YLN59 CODE_SIGN_IDENTITY="Apple Distribution" \
  VCT_APP_PROFILE="Sap Tet Dist" VCT_WIDGET_PROFILE="Sap Tet Widget Dist"
xcodebuild -exportArchive -archivePath "$ARCHIVE" \
  -exportOptionsPlist ExportOptions-AppStore.plist -exportPath ../build/ios/appstore
IPA=$(ls ../build/ios/appstore/*.ipa)
ls -lh "$IPA"

if [[ -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]]; then
  xcrun altool --upload-app -t ios -f "$IPA" --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID"
else
  echo "Chưa có ASC_KEY_ID/ASC_ISSUER_ID -> upload $(cd "$(dirname "$IPA")" && pwd)/$(basename "$IPA") bằng app Transporter."
fi
