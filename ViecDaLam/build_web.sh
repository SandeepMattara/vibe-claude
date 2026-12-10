#!/bin/bash
# Build bản web chạy offline (PWA) vào build/web.
# - CanvasKit đóng gói kèm (--no-web-resources-cdn), không tải từ CDN.
# - Sinh build/web/sw.js: cache sẵn mọi file của bản build, font Google cache khi tải lần đầu.
# Thử trên Mac:  ./build_web.sh && (cd build/web && python3 -m http.server 8080) -> http://localhost:8080
# iPhone: host build/web trên HTTPS, mở bằng Safari 1 lần (có mạng) -> Chia sẻ -> Thêm vào MH chính.
set -euo pipefail
export LANG=en_US.UTF-8
cd "$(dirname "$0")"

flutter build web --release --no-web-resources-cdn --pwa-strategy=none "$@"

cd build/web
rm -f flutter_service_worker.js
cp ../../web/_headers .  # Flutter không copy file bắt đầu bằng _
FILES=$(find . -type f ! -name sw.js ! -name '.last_build_id' ! -name _headers | sed 's|^\./||' | sort)
VERSION=$(echo "$FILES" | xargs shasum | shasum | cut -c1-12)
{
  echo "// Sinh tự động bởi build_web.sh, không sửa tay."
  echo "const CACHE = 'viec-$VERSION';"
  echo "const FILES = ["
  echo "  './',"
  echo "$FILES" | sed "s|.*|  '&',|"
  echo "];"
  cat ../../web_sw_template.js
} > sw.js
echo "Xong: build/web (cache $VERSION, $(echo "$FILES" | wc -l | tr -d ' ') file)"
