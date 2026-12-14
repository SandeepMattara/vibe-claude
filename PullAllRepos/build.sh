#!/bin/zsh
# Build Pull All Repos.app ra Desktop.
set -e
cd "$(dirname "$0")"
APP="$HOME/Desktop/Pull All Repos.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
swiftc -O -parse-as-library PullAllRepos.swift -o "$APP/Contents/MacOS/PullAllRepos"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>PullAllRepos</string>
<key>CFBundleIdentifier</key><string>local.pullallrepos</string>
<key>CFBundleName</key><string>Pull All Repos</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force -s - "$APP"
echo "Built: $APP"
