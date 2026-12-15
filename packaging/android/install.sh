#!/usr/bin/env bash
# Install the universal APK on a connected Android device or emulator.
#
#   packaging/android/install.sh
#   packaging/android/install.sh dist/real-estate-valuator-1.0.0-universal.apk
#   packaging/android/install.sh --device emulator-5554
#   packaging/android/install.sh --uninstall
set -euo pipefail

APP_SLUG="real-estate-valuator"
PACKAGE_ID="com.realestate.valuator"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DIST_DIR="${DIST_DIR:-$PROJECT_ROOT/dist}"

die() {
  printf '[error] %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<EOF
Usage: ./install.sh [APK] [--device SERIAL] [--uninstall]

Without an APK argument, the newest dist/*.apk is installed.
With --uninstall, the app is removed from the selected device.

Package: $PACKAGE_ID
EOF
}

APK=""
SERIAL=""
UNINSTALL=0

while [ $# -gt 0 ]; do
  case "$1" in
    --device)
      [ $# -ge 2 ] || die "--device به یک شناسه نیاز دارد."
      SERIAL="$2"
      shift 2
      ;;
    --device=*)
      SERIAL="${1#*=}"
      shift
      ;;
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    -*)
      die "گزینه ناشناخته: $1"
      ;;
    *)
      APK="$1"
      shift
      ;;
  esac
done

if [ -z "${ANDROID_HOME:-}" ]; then
  for candidate in "$HOME/Android/Sdk" "$HOME/Library/Android/sdk" \
    "${LOCALAPPDATA:-}/Android/Sdk" /usr/lib/android-sdk; do
    if [ -d "$candidate" ]; then
      ANDROID_HOME="$candidate"
      break
    fi
  done
fi

ADB="$(command -v adb || true)"
if [ -z "$ADB" ] && [ -n "${ANDROID_HOME:-}" ] && [ -x "$ANDROID_HOME/platform-tools/adb" ]; then
  ADB="$ANDROID_HOME/platform-tools/adb"
fi
[ -n "$ADB" ] || die "adb پیدا نشد. Android platform-tools را نصب کن."

ADB_ARGS=()
if [ -n "$SERIAL" ]; then
  ADB_ARGS=(-s "$SERIAL")
fi

DEVICES=()
while IFS= read -r device; do
  [ -n "$device" ] && DEVICES+=("$device")
done < <("$ADB" devices | awk 'NR > 1 && $2 == "device" {print $1}')
if [ "${#DEVICES[@]}" -eq 0 ]; then
  die "هیچ گوشی/امولاتوری متصل نیست. USB debugging را روشن کن."
fi
if [ "${#DEVICES[@]}" -gt 1 ] && [ -z "$SERIAL" ]; then
  printf 'چند دستگاه متصل است؛ با --device یکی را انتخاب کن:\n'
  printf '  %s\n' "${DEVICES[@]}"
  exit 1
fi

if [ "$UNINSTALL" -eq 1 ]; then
  "$ADB" "${ADB_ARGS[@]}" uninstall "$PACKAGE_ID" || true
  printf '[ok] %s حذف شد.\n' "$PACKAGE_ID"
  exit 0
fi

if [ -z "$APK" ]; then
  APK="$(find "$DIST_DIR" -maxdepth 1 -name '*.apk' -printf '%T@ %p\n' 2>/dev/null |
    sort -nr | head -n1 | cut -d' ' -f2-)"
fi
[ -n "$APK" ] && [ -f "$APK" ] || die "فایل APK پیدا نشد. اول packaging/android/build.sh را اجرا کن."

printf '==> Installing %s\n' "$(basename "$APK")"
"$ADB" "${ADB_ARGS[@]}" install -r -d "$APK"
"$ADB" "${ADB_ARGS[@]}" shell monkey -p "$PACKAGE_ID" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
printf '[ok] نصب شد. برنامه را روی گوشی باز کن.\n'
