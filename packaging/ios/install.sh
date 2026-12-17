#!/usr/bin/env bash
# Install a signed .ipa on a connected iPhone/iPad (macOS).
#
#   packaging/ios/install.sh
#   packaging/ios/install.sh dist/real-estate-valuator-1.0.0.ipa
#   packaging/ios/install.sh --list
#
# The .ipa must be signed with a provisioning profile that includes the
# device UDID. App Store / TestFlight builds cannot be side-loaded directly.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DIST_DIR="${DIST_DIR:-$PROJECT_ROOT/dist}"

die() {
  printf '[error] %s\n' "$*" >&2
  exit 1
}

[ "$(uname -s)" = "Darwin" ] || die "نصب IPA فقط روی macOS ممکن است."

IPA=""
BUNDLE=""
DEVICE=""

while [ $# -gt 0 ]; do
  case "$1" in
    --device)
      [ $# -ge 2 ] || die "--device به UDID نیاز دارد."
      DEVICE="$2"
      shift 2
      ;;
    --device=*)
      DEVICE="${1#*=}"
      shift
      ;;
    --bundle)
      [ $# -ge 2 ] || die "--bundle به مسیر .app نیاز دارد."
      BUNDLE="$2"
      shift 2
      ;;
    --list)
      if command -v idevice_id >/dev/null 2>&1; then
        idevice_id -l
      else
        xcrun devicectl list devices
      fi
      exit 0
      ;;
    -h | --help)
      echo "Usage: ./install.sh [IPA] [--device UDID] [--bundle Runner.app] [--list]"
      exit 0
      ;;
    -*)
      die "گزینه ناشناخته: $1"
      ;;
    *)
      IPA="$1"
      shift
      ;;
  esac
done

if [ -z "$IPA" ] && [ -n "$BUNDLE" ]; then
  [ -d "$BUNDLE" ] || die "پوشه .app پیدا نشد: $BUNDLE"
  [ -n "$DEVICE" ] || die "برای نصب .app با devicectl، --device UDID لازم است."
  xcrun devicectl device install app --device "$DEVICE" "$BUNDLE"
  exit $?
fi

if [ -z "$IPA" ]; then
  IPA="$(find "$DIST_DIR" -maxdepth 1 -name '*.ipa' -type f 2>/dev/null | head -n1)"
fi
[ -n "$IPA" ] && [ -f "$IPA" ] || die "فایل IPA پیدا نشد. اول packaging/ios/build.sh را اجرا کن."

printf '==> Installing %s\n' "$(basename "$IPA")"

if command -v ideviceinstaller >/dev/null 2>&1; then
  if [ -n "$DEVICE" ]; then
    ideviceinstaller -u "$DEVICE" -i "$IPA"
  else
    ideviceinstaller -i "$IPA"
  fi
  exit $?
fi

if [ -n "$DEVICE" ] && xcrun devicectl help >/dev/null 2>&1; then
  # devicectl expects an .app bundle; extract it from the .ipa.
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  unzip -q "$IPA" -d "$TMP"
  APP="$(find "$TMP/Payload" -maxdepth 1 -name '*.app' | head -n1)"
  [ -n "$APP" ] || die "Payload/*.app داخل IPA پیدا نشد."
  xcrun devicectl device install app --device "$DEVICE" "$APP"
  exit $?
fi

cat >&2 <<EOF
[!] ابزار نصب پیدا نشد. یکی از این دو راه:

  1) نصب libimobiledevice (پیشنهادی):
       brew install libimobiledevice
       ./install.sh "$(basename "$IPA")"

  2) نصب دستی با Xcode:
       Xcode > Window > Devices and Simulators > + > انتخاب فایل IPA

  برای دستگاه مشخص با devicectl:
       ./install.sh --device <UDID> --bundle build/ios/iphoneos/Runner.app
EOF
exit 1
