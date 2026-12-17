#!/usr/bin/env bash
# Build the Linux desktop bundle and a self-installing .tar.gz.
#
#   packaging/linux/build.sh
#   APP_VERSION=1.2.0 packaging/linux/build.sh
#
# Output: dist/real-estate-valuator-<version>-linux-x64.tar.gz
set -euo pipefail

# shellcheck source=../common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/common.sh"

need tar

ARCH="$(uname -m)"
case "$ARCH" in
  x86_64 | amd64) ARCH="x64" ;;
  aarch64 | arm64) ARCH="arm64" ;;
  *) die "معماری پشتیبانی‌نشده: $ARCH" ;;
esac

STAGE_NAME="$APP_SLUG-$APP_VERSION-linux-$ARCH"
BUNDLE="$EXAMPLE_DIR/build/linux/$ARCH/release/bundle"

sync_plugin_assets
prepare_flutter

log "ساخت نسخه Release لینوکس ($ARCH)..."
(cd "$EXAMPLE_DIR" && flutter build linux --release)

[ -d "$BUNDLE" ] || die "خروجی build پیدا نشد: $BUNDLE"

log "بسته‌بندی در $DIST_DIR ..."
rm -rf "$DIST_DIR/$STAGE_NAME"
mkdir -p "$DIST_DIR/$STAGE_NAME/app"

cp -a "$BUNDLE/." "$DIST_DIR/$STAGE_NAME/app/"
chmod +x "$DIST_DIR/$STAGE_NAME/app/$APP_SLUG"
install -m 0755 "$PACKAGING_DIR/linux/install.sh" "$DIST_DIR/$STAGE_NAME/install.sh"
install -m 0755 "$PACKAGING_DIR/linux/uninstall.sh" "$DIST_DIR/$STAGE_NAME/uninstall.sh"
install -m 0644 "$PACKAGING_DIR/assets/real-estate-valuator.png" "$DIST_DIR/$STAGE_NAME/icon.png"
install -m 0644 "$PACKAGING_DIR/linux/README.txt" "$DIST_DIR/$STAGE_NAME/README.txt"

ARCHIVE="$DIST_DIR/$STAGE_NAME.tar.gz"
tar -czf "$ARCHIVE" -C "$DIST_DIR" "$STAGE_NAME"
rm -rf "$DIST_DIR/$STAGE_NAME"

SIZE="$(stat -c%s "$ARCHIVE" 2>/dev/null || stat -f%z "$ARCHIVE")"
ok "بسته لینوکس آماده شد:"
printf '    %s  (%s)\n' "$ARCHIVE" "$(human_size "$SIZE")"
printf '    sha256: %s\n' "$(sha256_of "$ARCHIVE")"
printf '\n    نصب: tar -xzf %s && cd %s && ./install.sh\n\n' \
  "$(basename "$ARCHIVE")" "$STAGE_NAME"

report_project_size
