#!/usr/bin/env bash
# Remove an installation created by install.sh.
#
#   ./uninstall.sh                 # current-user install in ~/.local
#   ./uninstall.sh --system        # /usr/local install (run with sudo)
#   ./uninstall.sh --prefix /opt
set -euo pipefail

APP_SLUG="real-estate-valuator"
SYSTEM=0
PREFIX=""

die() {
  printf '[error] %s\n' "$*" >&2
  exit 1
}

while [ $# -gt 0 ]; do
  case "$1" in
    --system)
      SYSTEM=1
      shift
      ;;
    --prefix)
      [ $# -ge 2 ] || die "--prefix به یک مسیر نیاز دارد."
      PREFIX="$2"
      shift 2
      ;;
    --prefix=*)
      PREFIX="${1#*=}"
      shift
      ;;
    -h | --help)
      echo "Usage: ./uninstall.sh [--system] [--prefix DIR]"
      exit 0
      ;;
    *) die "گزینه ناشناخته: $1" ;;
  esac
done

if [ "$SYSTEM" -eq 1 ]; then
  [ "$(id -u)" -eq 0 ] || die "برای حذف سیستمی با sudo اجرا کن: sudo ./uninstall.sh --system"
  PREFIX="${PREFIX:-/usr/local}"
elif [ -z "$PREFIX" ]; then
  if [ "$(id -u)" -eq 0 ]; then
    PREFIX="/usr/local"
  else
    PREFIX="$HOME/.local"
  fi
fi

APP_DIR="$PREFIX/lib/$APP_SLUG"
BIN_LINK="$PREFIX/bin/$APP_SLUG"
ICON="$PREFIX/share/icons/hicolor/256x256/apps/$APP_SLUG.png"
DESKTOP="$PREFIX/share/applications/$APP_SLUG.desktop"

found=0
for path in "$APP_DIR" "$BIN_LINK" "$ICON" "$DESKTOP"; do
  if [ -e "$path" ] || [ -L "$path" ]; then
    found=1
    rm -rf "$path"
    printf 'removed %s\n' "$path"
  fi
done

if [ "$found" -eq 0 ]; then
  printf 'چیزی برای حذف پیدا نشد (%s).\n' "$PREFIX"
  exit 0
fi

update-desktop-database "$PREFIX/share/applications" >/dev/null 2>&1 || true
gtk-update-icon-cache -f -t "$PREFIX/share/icons/hicolor" >/dev/null 2>&1 || true
printf '[ok] %s حذف شد.\n' "$APP_SLUG"
