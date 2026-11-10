#!/bin/bash
# Upload Giờ Thánh Lễ (.ipa đã ký) lên App Store Connect / TestFlight.
# Cần "app-specific password": appleid.apple.com → Sign-In and Security → App-Specific Passwords.
IPA="$(dirname "$0")/Flutter/build/ios/ipa/gio_thanh_le.ipa"
APPLE_ID="vuthienhung@ymail.com"
echo "Upload: $IPA"
echo "Apple ID: $APPLE_ID"
read -r -s -p "Dán app-specific password (xxxx-xxxx-xxxx-xxxx) rồi Enter: " PW; echo
xcrun altool --upload-app -t ios -f "$IPA" -u "$APPLE_ID" -p "$PW" --show-progress
unset PW
echo; read -r -p "Xong. Bấm Enter để đóng cửa sổ." _
