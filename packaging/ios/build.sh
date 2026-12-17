#!/usr/bin/env bash
# Build a signed iOS package (.ipa). Must run on macOS with Xcode.
#
#   packaging/ios/build.sh
#   EXPORT_METHOD=app-store packaging/ios/build.sh
#   EXPORT_METHOD=development packaging/ios/build.sh
#
# Signing must be configured once in Xcode (Runner target > Signing &
# Capabilities > Team). Output: dist/real-estate-valuator-<version>.ipa
set -euo pipefail

# shellcheck source=../common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/common.sh"

if [ "$(uname -s)" != "Darwin" ]; then
  die "ساخت IPA فقط روی macOS با Xcode ممکن است. / iOS builds require macOS + Xcode."
fi
need flutter
need xcodebuild

EXPORT_METHOD="${EXPORT_METHOD:-ad-hoc}"
case "$EXPORT_METHOD" in
  app-store | ad-hoc | development | enterprise) ;;
  *) die "EXPORT_METHOD نامعتبر: $EXPORT_METHOD" ;;
esac

sync_plugin_assets
prepare_flutter

log "ساخت IPA با export-method=$EXPORT_METHOD ..."
(
  cd "$EXAMPLE_DIR"
  flutter build ipa --release --export-method "$EXPORT_METHOD" --build-name "$APP_VERSION"
)

IPA="$(find "$EXAMPLE_DIR/build/ios/ipa" -maxdepth 1 -name '*.ipa' 2>/dev/null | head -n1)"
[ -n "$IPA" ] || die "IPA ساخته نشد. امضای Xcode و Team را بررسی کن."

mkdir -p "$DIST_DIR"
TARGET="$DIST_DIR/$APP_SLUG-$APP_VERSION.ipa"
cp "$IPA" "$TARGET"

SIZE="$(stat -f%z "$TARGET")"
ok "بسته iOS آماده شد:"
printf '    %s  (%s)\n' "$TARGET" "$(human_size "$SIZE")"
printf '    sha256: %s\n' "$(sha256_of "$TARGET")"
printf '\n    نصب روی دستگاه: ./packaging/ios/install.sh %s\n' "$(basename "$TARGET")"
printf '    توزیع رسمی: App Store Connect / TestFlight\n\n'

report_project_size
