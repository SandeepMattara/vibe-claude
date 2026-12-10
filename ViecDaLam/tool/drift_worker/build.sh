#!/bin/bash
# Build web/drift_worker.js + tải sqlite3.wasm đúng phiên bản sqlite3 trong pubspec.lock của worker.
# sqlite3 >= 3.6 sửa lỗi IndexedDB mất dữ liệu ghi cuối (sqlite3.dart #408, #424) nhưng cần
# Flutter mới hơn, nên worker build riêng bằng Dart thuần.
set -euo pipefail
cd "$(dirname "$0")"
dart pub get
dart compile js -O4 -o ../../web/drift_worker.js web/worker.dart
rm -f ../../web/drift_worker.js.deps ../../web/drift_worker.js.map
V=$(grep -A8 '^  sqlite3:' pubspec.lock | grep 'version:' | sed 's/.*"\(.*\)"/\1/')
gh release download "sqlite3-$V" -R simolus3/sqlite3.dart -p sqlite3.wasm -D ../../web --clobber
echo "drift_worker.js + sqlite3.wasm (sqlite3 $V)"
