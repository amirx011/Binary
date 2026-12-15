#!/usr/bin/env bash
# One entry point for producing installable packages.
#
#   ./package.sh linux      # dist/*.tar.gz         (Linux desktop)
#   ./package.sh android    # dist/*-universal.apk  (Android)
#   ./package.sh windows    # dist/*.exe + .zip     (run on Windows)
#   ./package.sh ios        # dist/*.ipa            (run on macOS)
#   ./package.sh all        # everything the host can build
#   ./package.sh icons      # regenerate app icons
#   ./package.sh clean      # remove dist/ and Flutter build output
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=packaging/common.sh
source "$ROOT/packaging/common.sh"

usage() {
  cat <<'EOF'
Usage: ./package.sh <target>

Targets:
  linux     Linux desktop bundle + self-installing .tar.gz
  android   Universal release APK (arm64 + armv7 + x86_64)
  windows   Portable .zip + Inno Setup .exe (must run on Windows)
  ios       Signed .ipa (must run on macOS with Xcode)
  all       Build every target supported by the current host
  icons     Regenerate icons for all platforms
  clean     Remove dist/ and transient Flutter build output

Set DIST_DIR to change the output directory (default: ./dist).
Set APP_VERSION to override the version from the Flutter pubspec.
EOF
}

build_windows_hint() {
  warn "بسته ویندوز باید روی ویندوز ساخته شود. / Run on Windows:"
  printf '    .\\package.ps1 windows\n'
}

build_ios_hint() {
  warn "بسته iOS باید روی macOS با Xcode ساخته شود. / Run on macOS:"
  printf '    ./package.sh ios\n'
}

run_linux() {
  bash "$ROOT/packaging/linux/build.sh"
}

run_android() {
  bash "$ROOT/packaging/android/build.sh"
}

run_windows() {
  case "$(uname -s)" in
    MINGW* | MSYS*)
      powershell.exe -ExecutionPolicy Bypass -File "$ROOT/package.ps1" windows
      ;;
    *)
      build_windows_hint
      return 1
      ;;
  esac
}

run_ios() {
  bash "$ROOT/packaging/ios/build.sh"
}

run_all() {
  local host failures=0
  host="$(uname -s)"

  case "$host" in
    Linux)
      log "میزبان لینوکس: ساخت بسته لینوکس و اندروید"
      run_linux || failures=$((failures + 1))
      run_android || failures=$((failures + 1))
      build_windows_hint
      build_ios_hint
      ;;
    Darwin)
      log "میزبان macOS: ساخت بسته iOS و اندروید"
      run_ios || failures=$((failures + 1))
      run_android || failures=$((failures + 1))
      build_windows_hint
      ;;
    MINGW* | MSYS*)
      log "میزبان ویندوز: ساخت بسته ویندوز و اندروید"
      run_windows || failures=$((failures + 1))
      run_android || failures=$((failures + 1))
      build_ios_hint
      ;;
    *)
      die "میزبان ناشناخته: $host"
      ;;
  esac

  [ "$failures" -eq 0 ] || die "$failures مورد از ساخت ناموفق بود."
  return 0
}

target="${1:-all}"
case "$target" in
  linux) run_linux ;;
  android) run_android ;;
  windows) run_windows ;;
  ios) run_ios ;;
  all | release) run_all ;;
  icons)
    need uv
    (cd "$ROOT" && uv run python packaging/make_icons.py)
    ;;
  clean)
    log "پاک‌سازی خروجی‌ها..."
    rm -rf "$DIST_DIR"
    clean_flutter_builds
    ok "تمیز شد."
    ;;
  -h | --help | help) usage ;;
  *) usage; exit 1 ;;
esac
