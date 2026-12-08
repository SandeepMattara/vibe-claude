#!/usr/bin/env bash
# Chuyen tablet giua 2 che do:
#   mac      -> tablet la man hinh thu 3 cua Mac (Side Screen)
#   android  -> tablet chay Android, dung chuot/ban phim Mac qua Deskflow
#   status   -> in che do hien tai (mac | android | none)
#
# Dong cuoi cung in ra luon co dang:  RESULT|ok|<thong diep>  hoac  RESULT|fail|<thong diep>
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
DF_PKG=org.tfv.deskflow
DF_A11Y=org.tfv.deskflow/org.tfv.deskflow.services.GlobalInputService
DF_PORT=24800
SS_PKG=com.sidescreen.app
SS_PORT=54321
SS_APP=/Applications/SideScreen.app
GBOARD=com.google.android.inputmethod.latin/com.android.inputmethod.latin.LatinIME

say()    { printf '  • %s\n' "$*"; }
result() { printf 'RESULT|%s|%s\n' "$1" "$2"; exit $([ "$1" = ok ] && echo 0 || echo 1); }
pysleep(){ python3 -c "import time;time.sleep($1)"; }

# --- adb + tablet ------------------------------------------------------------
ADB="$(command -v adb 2>/dev/null)"
for p in "$HOME/Library/Android/sdk/platform-tools/adb" /opt/homebrew/bin/adb /usr/local/bin/adb; do
  [ -z "$ADB" ] && [ -x "$p" ] && ADB="$p"
done

find_tablet() {
  [ -n "$ADB" ] || result fail "Khong tim thay adb (brew install --cask android-platform-tools)"
  "$ADB" start-server >/dev/null 2>&1
  SERIAL=""
  for _ in $(seq 1 8); do
    SERIAL="$("$ADB" devices | awk 'NR>1 && $2=="device" && $1 !~ /^emulator-/ {print $1; exit}')"
    [ -n "$SERIAL" ] && return 0
    pysleep 1
  done
  if "$ADB" devices | awk 'NR>1 && $2=="unauthorized"' | grep -q .; then
    result fail "Tablet chua cho phep may nay - bam Allow tren tablet roi thu lai"
  fi
  result fail "Khong thay tablet - kiem tra cap USB va USB debugging"
}
sh_() { "$ADB" -s "$SERIAL" shell "$@" | tr -d '\r'; }

# Bam vao nut co chu $2 cua app $1 tren man hinh tablet. Tra ve 0 neu bam duoc.
tap_text() {
  sh_ uiautomator dump /sdcard/ui-switch.xml >/dev/null 2>&1
  local xy
  xy="$(sh_ cat /sdcard/ui-switch.xml | python3 -I -c '
import sys, re, xml.etree.ElementTree as ET
pkg, want = sys.argv[1], sys.argv[2].lower()
try:
    root = ET.fromstring(sys.stdin.read())
except Exception:
    sys.exit(1)
for n in root.iter("node"):
    t = (n.get("text") or n.get("content-desc") or "").strip().lower()
    if n.get("package") == pkg and t == want and n.get("enabled") == "true":
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds")))
        print((x1 + x2) // 2, (y1 + y2) // 2)
        break
' "$1" "$2")"
  [ -n "$xy" ] || return 1
  sh_ input tap $xy
}

# --- tat tung che do -----------------------------------------------------------
stop_deskflow() {
  osascript -e 'tell application "Deskflow" to quit' >/dev/null 2>&1
  pkill -x deskflow-core 2>/dev/null; pkill -x Deskflow 2>/dev/null
  if [ -n "${SERIAL:-}" ]; then
    # Tat Accessibility cua Deskflow de con tro Android khong de len hinh Mac.
    if [ "$(sh_ settings get secure enabled_accessibility_services)" = "$DF_A11Y" ]; then
      sh_ settings put secure enabled_accessibility_services '""'
    fi
    case "$(sh_ settings get secure default_input_method)" in
      $DF_PKG/*) sh_ ime set "$GBOARD" >/dev/null ;;
    esac
    sh_ am force-stop "$DF_PKG"
    "$ADB" -s "$SERIAL" reverse --remove tcp:$DF_PORT >/dev/null 2>&1
  fi
}

stop_sidescreen() {
  osascript -e 'tell application "SideScreen" to quit' >/dev/null 2>&1
  pysleep 1
  pkill -x SideScreen 2>/dev/null
  if [ -n "${SERIAL:-}" ]; then
    sh_ am force-stop "$SS_PKG"
    "$ADB" -s "$SERIAL" reverse --remove tcp:$SS_PORT >/dev/null 2>&1
  fi
}

# --- che do: man hinh thu 3 ---------------------------------------------------
mode_mac() {
  find_tablet
  [ -d "$SS_APP" ] || result fail "Chua cai Side Screen tren Mac"
  sh_ pm path "$SS_PKG" | grep -q . || result fail "Chua cai Side Screen tren tablet"

  say "Tat che do Android (Deskflow)"
  stop_deskflow

  say "Bat Side Screen tren Mac"
  defaults write com.sidescreen.app SideScreen_autoStartStreamingOnLaunch -bool true
  defaults write com.sidescreen.app SideScreen_startupMode -string usb
  if ! pgrep -x SideScreen >/dev/null; then open -a "$SS_APP"; fi
  local up=0
  for _ in $(seq 1 15); do
    lsof -nP -iTCP:$SS_PORT -sTCP:LISTEN >/dev/null 2>&1 && { up=1; break; }
    pysleep 1
  done
  [ $up = 1 ] || result fail "Side Screen tren Mac chua chay (mo app, kiem tra quyen Screen Recording)"
  "$ADB" -s "$SERIAL" reverse tcp:$SS_PORT tcp:$SS_PORT >/dev/null

  say "Mo Side Screen tren tablet va bam Connect"
  sh_ monkey -p "$SS_PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  local connected=0
  for i in $(seq 1 20); do
    if lsof -nP -iTCP:$SS_PORT -sTCP:ESTABLISHED 2>/dev/null | grep -q SideScree; then connected=1; break; fi
    # thu bam Connect vai lan dau (giao dien can thoi gian de hien)
    if [ $i -le 8 ] && [ $((i % 2)) = 1 ]; then tap_text "$SS_PKG" "connect" || true; fi
    pysleep 1
  done
  [ $connected = 1 ] || result fail "Tablet chua ket noi - mo Side Screen tren tablet, chon tab USB, bam Connect"

  say "Xep tablet ngoai cung ben phai"
  for _ in $(seq 1 8); do
    "$HERE/xep-man-hinh" >/dev/null 2>&1; rc=$?
    [ $rc = 0 ] && break
    pysleep 1
  done
  result ok "Tablet dang la man hinh thu 3 cua Mac"
}

# --- che do: Android ------------------------------------------------------------
mode_android() {
  find_tablet
  [ -d /Applications/Deskflow.app ] || result fail "Chua cai Deskflow tren Mac"
  sh_ pm path "$DF_PKG" | grep -q . || result fail "Chua cai Deskflow tren tablet"

  say "Tat che do man hinh thu 3 (Side Screen)"
  stop_sidescreen

  say "Noi cong $DF_PORT qua cap USB"
  "$ADB" -s "$SERIAL" reverse tcp:$DF_PORT tcp:$DF_PORT >/dev/null || result fail "Khong tao duoc adb reverse"

  # Quyen tren tablet (MIUI hay tu dat lai) + con tro.
  local restart=0
  if ! sh_ appops get "$DF_PKG" SYSTEM_ALERT_WINDOW | grep -q allow; then
    sh_ appops set "$DF_PKG" SYSTEM_ALERT_WINDOW allow; restart=1
  fi
  [ "$(sh_ settings get secure enabled_accessibility_services)" = "$DF_A11Y" ] || restart=1
  sh_ dumpsys window windows | grep -E 'Window #' | grep -q "u0 $DF_PKG}" || restart=1
  if [ $restart = 1 ]; then
    say "Bat Accessibility cua Deskflow tren tablet"
    sh_ settings put secure enabled_accessibility_services '""'
    pysleep 1.5
    sh_ settings put secure enabled_accessibility_services "$DF_A11Y"
    sh_ settings put secure accessibility_enabled 1
    pysleep 2
  fi

  say "Mo Deskflow tren Mac va tablet"
  pgrep -x deskflow-core >/dev/null || open -a Deskflow || result fail "Khong mo duoc Deskflow tren Mac"
  sh_ monkey -p "$DF_PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1

  for _ in $(seq 1 20); do
    if lsof -nP -iTCP:$DF_PORT -sTCP:ESTABLISHED 2>/dev/null | grep -q deskflow; then
      sh_ input keyevent KEYCODE_HOME >/dev/null 2>&1
      result ok "Tablet dang chay Android - keo chuot qua mep phai de sang tablet"
    fi
    pysleep 1
  done
  result fail "Chua ket noi - tren tablet mo Deskflow, kiem tra Host=127.0.0.1 Port=$DF_PORT roi Save"
}

mode_status() {
  if pgrep -x SideScreen >/dev/null && lsof -nP -iTCP:$SS_PORT -sTCP:ESTABLISHED 2>/dev/null | grep -q SideScree; then
    echo mac
  elif lsof -nP -iTCP:$DF_PORT -sTCP:ESTABLISHED 2>/dev/null | grep -q deskflow; then
    echo android
  else
    echo none
  fi
}

case "${1:-}" in
  mac)     mode_mac ;;
  android) mode_android ;;
  status)  mode_status ;;
  *) echo "Cach dung: $0 mac|android|status"; exit 64 ;;
esac
