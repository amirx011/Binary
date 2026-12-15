#!/usr/bin/env bash
# Build a universal (arm64 + armv7 + x86_64) release APK.
#
#   packaging/android/build.sh
#
# Output: dist/real-estate-valuator-<version>-universal.apk
set -euo pipefail

# shellcheck source=../common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/common.sh"

need flutter
detect_android_sdk

sync_plugin_assets
prepare_flutter

log "ساخت APK یونیورسال (arm64-v8a + armeabi-v7a + x86_64)..."
(
  cd "$EXAMPLE_DIR"
  flutter build apk \
    --release \
    --target-platform android-arm,android-arm64,android-x64 \
    --build-name "$APP_VERSION"
)

APK="$EXAMPLE_DIR/build/app/outputs/flutter-apk/app-release.apk"
[ -f "$APK" ] || die "APK ساخته نشد: $APK"

mkdir -p "$DIST_DIR"
TARGET="$DIST_DIR/$APP_SLUG-$APP_VERSION-universal.apk"
cp "$APK" "$TARGET"

SIZE="$(stat -c%s "$TARGET" 2>/dev/null || stat -f%z "$TARGET")"
ok "APK یونیورسال آماده شد:"
printf '    %s  (%s)\n' "$TARGET" "$(human_size "$SIZE")"
printf '    sha256: %s\n' "$(sha256_of "$TARGET")"
printf '\n    نصب روی گوشی متصل: ./packaging/android/install.sh %s\n\n' "$(basename "$TARGET")"

warn "این APK با کلید debug امضا شده است؛ قبل از انتشار در Google Play/Myket، امضای release را در android/app/build.gradle.kts تنظیم کن."

report_project_size
