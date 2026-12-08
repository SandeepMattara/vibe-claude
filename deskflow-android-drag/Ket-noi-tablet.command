#!/usr/bin/env bash
# Ket noi tablet Android voi Deskflow tren Mac qua cap USB.
# Cam tablet vao Mac, roi bam dup file nay.
set -u

PKG=org.tfv.deskflow
A11Y=org.tfv.deskflow/org.tfv.deskflow.services.GlobalInputService
PORT=24800

ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
fail() { printf '\n  \033[31m✗ %s\033[0m\n\n' "$*"; read -r -p "  Bam Enter de dong..." _; exit 1; }

printf '\n\033[1m  Ket noi tablet (Deskflow qua USB)\033[0m\n\n'

# --- 1. Tim adb -------------------------------------------------------------
ADB="$(command -v adb 2>/dev/null)"
for p in "$HOME/Library/Android/sdk/platform-tools/adb" /opt/homebrew/bin/adb /usr/local/bin/adb; do
  [ -z "$ADB" ] && [ -x "$p" ] && ADB="$p"
done
[ -n "$ADB" ] || fail "Khong tim thay adb. Cai bang: brew install --cask android-platform-tools"

# --- 2. Tim tablet (bo qua emulator) ---------------------------------------
"$ADB" start-server >/dev/null 2>&1
SERIAL=""
for _ in $(seq 1 10); do
  SERIAL="$("$ADB" devices | awk 'NR>1 && $2=="device" && $1 !~ /^emulator-/ {print $1; exit}')"
  [ -n "$SERIAL" ] && break
  if "$ADB" devices | awk 'NR>1 && $2=="unauthorized"' | grep -q .; then
    warn "Tablet chua cho phep may nay -- bam Allow tren tablet..."
  fi
  sleep 1
done
[ -n "$SERIAL" ] || fail "Khong thay tablet. Kiem tra cap (phai la cap truyen du lieu) va USB debugging."
ok "Tablet: $SERIAL ($("$ADB" -s "$SERIAL" shell getprop ro.product.model | tr -d '\r'))"

sh_() { "$ADB" -s "$SERIAL" shell "$@" | tr -d '\r'; }

sh_ pm path "$PKG" | grep -q . || fail "Tablet chua cai app Deskflow. Xem README.md de cai."

# --- 3. Noi cong qua cap ----------------------------------------------------
"$ADB" -s "$SERIAL" reverse tcp:$PORT tcp:$PORT >/dev/null || fail "Khong tao duoc adb reverse."
ok "Da noi cong $PORT qua cap USB"

# --- 4. Quyen tren tablet (MIUI hay tu dat lai) -----------------------------
NEED_RESTART=0
if ! sh_ appops get "$PKG" SYSTEM_ALERT_WINDOW | grep -q allow; then
  sh_ appops set "$PKG" SYSTEM_ALERT_WINDOW allow
  NEED_RESTART=1
  ok "Cap lai quyen ve de (con tro)"
fi
if [ "$(sh_ settings get secure enabled_accessibility_services)" != "$A11Y" ]; then
  # Chi giu dich vu cua Deskflow, giong nhu luc cai dat.
  NEED_RESTART=1
fi
# Con tro (overlay) phai co cua so rieng; neu khong co thi khoi dong lai dich vu.
if ! sh_ dumpsys window windows | grep -E 'Window #' | grep -q "u0 $PKG}"; then
  NEED_RESTART=1
fi
if [ "$NEED_RESTART" = 1 ]; then
  sh_ settings put secure enabled_accessibility_services '""'
  sleep 1.5
  sh_ settings put secure enabled_accessibility_services "$A11Y"
  sh_ settings put secure accessibility_enabled 1
  sleep 2
  ok "Bat lai Accessibility cua Deskflow"
else
  ok "Quyen tren tablet da du"
fi

# --- 5. Mo app hai ben ------------------------------------------------------
if ! pgrep -x deskflow-core >/dev/null; then
  open -a Deskflow || fail "Khong mo duoc Deskflow tren Mac."
  ok "Da mo Deskflow tren Mac"
else
  ok "Deskflow tren Mac dang chay"
fi
sh_ monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
ok "Da mo app Deskflow tren tablet"

# --- 6. Cho ket noi ---------------------------------------------------------
printf '  … dang cho ket noi'
for _ in $(seq 1 20); do
  if lsof -nP -iTCP:$PORT -sTCP:ESTABLISHED 2>/dev/null | grep -q deskflow; then
    printf '\r'
    ok "DA KET NOI. Keo chuot qua mep man hinh de sang tablet."
    sh_ input keyevent KEYCODE_HOME >/dev/null 2>&1
    printf '\n  (Cua so nay tu dong sau 5 giay)\n\n'
    sleep 5
    osascript -e 'tell application "Terminal" to close (every window whose name contains "Ket-noi-tablet")' >/dev/null 2>&1 &
    exit 0
  fi
  printf '.'
  sleep 1
done
printf '\n'
warn "Chua thay ket noi sau 20 giay."
warn "Tren tablet: mo Deskflow > banh rang, kiem tra Host=127.0.0.1, Port=$PORT, TLS tat, roi Save."
warn "Tren Mac: mo Deskflow, kiem tra da Start (log: ~/Library/Deskflow/deskflow.log)."
read -r -p "  Bam Enter de dong..." _
