#!/usr/bin/env bash
# Install Property Valuer from this extracted .tar.gz.
#
#   ./install.sh                 # current user, ~/.local
#   ./install.sh --system        # /usr/local (run with sudo)
#   ./install.sh --prefix /opt   # custom prefix
#   ./install.sh --no-desktop    # skip the application-menu entry
set -euo pipefail

APP_SLUG="real-estate-valuator"
APP_NAME="Property Valuer"
APP_NAME_FA="ارزشیاب ملک"

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
  printf '[error] %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Options:
  --system          Install for all users in /usr/local (requires sudo)
  --prefix DIR      Install under DIR (default: ~/.local)
  --no-desktop      Do not create an application-menu entry
  -h, --help        Show this help

After installing, run:  real-estate-valuator
Uninstall with:         ./uninstall.sh [same options]
EOF
}

PREFIX=""
SYSTEM=0
DESKTOP=1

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
    --no-desktop)
      DESKTOP=0
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      die "گزینه ناشناخته: $1 (--help را ببین)"
      ;;
  esac
done

if [ "$SYSTEM" -eq 1 ]; then
  [ "$(id -u)" -eq 0 ] || die "برای نصب سیستمی با sudo اجرا کن: sudo ./install.sh --system"
  PREFIX="${PREFIX:-/usr/local}"
elif [ -z "$PREFIX" ]; then
  if [ "$(id -u)" -eq 0 ]; then
    PREFIX="/usr/local"
  else
    PREFIX="$HOME/.local"
  fi
fi

[ -d "$SRC_DIR/app" ] || die "پوشه app پیدا نشد. فایل tar.gz را کامل استخراج کن."
[ -x "$SRC_DIR/app/$APP_SLUG" ] || die "فایل اجرایی $APP_SLUG پیدا نشد."

APP_DIR="$PREFIX/lib/$APP_SLUG"
BIN_DIR="$PREFIX/bin"
ICON_DIR="$PREFIX/share/icons/hicolor/256x256/apps"
DESKTOP_DIR="$PREFIX/share/applications"

printf '==> Installing %s in %s\n' "$APP_NAME" "$PREFIX"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR" "$BIN_DIR"
cp -a "$SRC_DIR/app/." "$APP_DIR/"
chmod +x "$APP_DIR/$APP_SLUG"
ln -sfn "$APP_DIR/$APP_SLUG" "$BIN_DIR/$APP_SLUG"

if [ "$DESKTOP" -eq 1 ]; then
  mkdir -p "$ICON_DIR" "$DESKTOP_DIR"
  install -m 0644 "$SRC_DIR/icon.png" "$ICON_DIR/$APP_SLUG.png"
  cat > "$DESKTOP_DIR/$APP_SLUG.desktop" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=$APP_NAME
Name[fa]=$APP_NAME_FA
GenericName=Property price estimator
GenericName[fa]=برآورد قیمت ملک
Comment=Estimate the price range of an Iranian property offline
Comment[fa]=برآورد بازه قیمتی ملک به‌صورت آفلاین
Exec="$APP_DIR/$APP_SLUG" %U
TryExec="$APP_DIR/$APP_SLUG"
Icon=$APP_SLUG
Terminal=false
Categories=Office;Finance;
Keywords=real-estate;price;property;ملک;قیمت;
StartupNotify=true
StartupWMClass=$APP_SLUG
EOF
  chmod 0644 "$DESKTOP_DIR/$APP_SLUG.desktop"
  update-desktop-database "$DESKTOP_DIR" >/dev/null 2>&1 || true
  gtk-update-icon-cache -f -t "$PREFIX/share/icons/hicolor" >/dev/null 2>&1 || true
fi

printf '\n[ok] Installed.\n'
printf '     Binary : %s/%s\n' "$BIN_DIR" "$APP_SLUG"
printf '     App    : %s\n' "$APP_DIR"
printf '\n     Run: real-estate-valuator\n'
if [ "$DESKTOP" -eq 1 ]; then
  printf '     Or open "Property Valuer" from your application menu.\n'
fi
printf '     On Wayland/X11 the app always runs fully offline.\n'
