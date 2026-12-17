#!/usr/bin/env bash
# Shared helpers for the packaging scripts. Source it, do not execute it.
set -euo pipefail

PACKAGING_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$PACKAGING_DIR/.." && pwd)"
PLUGIN_DIR="$PROJECT_ROOT/flutter/real_estate_ffi"
EXAMPLE_DIR="$PLUGIN_DIR/example"
DIST_DIR="${DIST_DIR:-$PROJECT_ROOT/dist}"
APP_SLUG="real-estate-valuator"
APP_DISPLAY_NAME="Property Valuer"

APP_VERSION="${APP_VERSION:-$(sed -n 's/^version:[[:space:]]*\([0-9][0-9.]*\).*/\1/p' "$EXAMPLE_DIR/pubspec.yaml" | head -n1)}"
APP_VERSION="${APP_VERSION:-1.0.0}"

if [ -t 1 ]; then
  _C_CYAN=$'\033[1;36m'
  _C_GREEN=$'\033[1;32m'
  _C_YELLOW=$'\033[1;33m'
  _C_RED=$'\033[1;31m'
  _C_OFF=$'\033[0m'
else
  _C_CYAN=""
  _C_GREEN=""
  _C_YELLOW=""
  _C_RED=""
  _C_OFF=""
fi

log() { printf '%s==>%s %s\n' "$_C_CYAN" "$_C_OFF" "$*"; }
ok() { printf '%s[ok]%s %s\n' "$_C_GREEN" "$_C_OFF" "$*"; }
warn() { printf '%s[!]%s %s\n' "$_C_YELLOW" "$_C_OFF" "$*" >&2; }
die() {
  printf '%s[error]%s %s\n' "$_C_RED" "$_C_OFF" "$*" >&2
  exit 1
}

need() {
  command -v "$1" >/dev/null 2>&1 || die "«$1» نصب نیست. / '$1' is not installed."
}

human_size() {
  if command -v numfmt >/dev/null 2>&1; then
    numfmt --to=iec --suffix=B "$1"
  else
    echo "$1 bytes"
  fi
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    echo "unavailable"
  fi
}

# Keep the bundled C source and model byte-identical to the canonical ones.
sync_plugin_assets() {
  local model="$PROJECT_ROOT/models/classifier.bin"
  if [ ! -f "$model" ]; then
    log "مدل باینری FFI پیدا نشد؛ در حال ساخت..."
    need uv
    (cd "$PROJECT_ROOT" && uv run python -m real_estate.models.export_ffi)
  fi
  cp "$PROJECT_ROOT/ffi/src/real_estate.c" "$PLUGIN_DIR/src/real_estate.c"
  cp "$PROJECT_ROOT/ffi/include/real_estate.h" "$PLUGIN_DIR/src/real_estate.h"
  cp "$model" "$PLUGIN_DIR/assets/classifier.bin"
  ok "کد C و مدل با پلاگین فلاتر همگام شد."
}

prepare_flutter() {
  need flutter
  (cd "$EXAMPLE_DIR" && flutter pub get >/dev/null)
  ok "وابستگی‌های فلاتر آماده‌اند."
}

detect_android_sdk() {
  if [ -n "${ANDROID_HOME:-}" ] && [ -d "$ANDROID_HOME" ]; then
    export ANDROID_SDK_ROOT="$ANDROID_HOME"
    return
  fi
  local candidate
  for candidate in \
    "$HOME/Android/Sdk" \
    "$HOME/Library/Android/sdk" \
    "${LOCALAPPDATA:-}/Android/Sdk" \
    /usr/lib/android-sdk; do
    if [ -d "$candidate" ]; then
      export ANDROID_HOME="$candidate"
      export ANDROID_SDK_ROOT="$candidate"
      return
    fi
  done
  die "Android SDK پیدا نشد. ANDROID_HOME را تنظیم کن. / Set ANDROID_HOME."
}

# Remove transient Flutter build output once an artifact is safely in dist/.
clean_flutter_builds() {
  rm -rf "$PLUGIN_DIR/build" "$EXAMPLE_DIR/build"
  rm -rf "$PLUGIN_DIR/.dart_tool" "$EXAMPLE_DIR/.dart_tool"
  # Android keeps ~1GB of intermediates in project-local Gradle/CXX caches.
  rm -rf "$EXAMPLE_DIR/android/.gradle" "$EXAMPLE_DIR/android/.cxx"
  rm -rf "$EXAMPLE_DIR/android/app/.cxx"
}

report_project_size() {
  local total_mb build_mb=0 effective_mb
  total_mb="$(du -sm "$PROJECT_ROOT" | cut -f1)"
  local dir
  for dir in "$PLUGIN_DIR/build" "$EXAMPLE_DIR/build" \
    "$PLUGIN_DIR/.dart_tool" "$EXAMPLE_DIR/.dart_tool" \
    "$EXAMPLE_DIR/android/.gradle" "$EXAMPLE_DIR/android/.cxx" \
    "$EXAMPLE_DIR/android/app/.cxx"; do
    if [ -d "$dir" ]; then
      build_mb=$((build_mb + $(du -sm "$dir" | cut -f1)))
    fi
  done
  effective_mb=$((total_mb - build_mb))

  if [ "$effective_mb" -gt 500 ]; then
    warn "حجم مؤثر پروژه ${effective_mb}MB است (سقف ۵۰۰MB)؛ با 'make clean-flutter' آزاد کن."
  else
    ok "حجم مؤثر پروژه: ${effective_mb}MB (سقف ۵۰۰MB) | با build های موقت: ${total_mb}MB."
  fi
}
