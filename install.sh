#!/usr/bin/env bash
# Linux / macOS development setup, mirroring install.ps1 on Windows.
#
#   ./install.sh
#   ./install.sh --skip-tests
#   ./install.sh --skip-data --skip-flutter
#   ./install.sh --skip-train   # never train, only build what exists
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

SKIP_TESTS=0
SKIP_DATA=0
SKIP_FFI=0
SKIP_FLUTTER=0
SKIP_TRAIN=0

while [ $# -gt 0 ]; do
  case "$1" in
    --skip-tests) SKIP_TESTS=1 ;;
    --skip-data) SKIP_DATA=1 ;;
    --skip-ffi) SKIP_FFI=1 ;;
    --skip-flutter) SKIP_FLUTTER=1 ;;
    --skip-train) SKIP_TRAIN=1 ;;
    -h | --help)
      echo "Usage: ./install.sh [--skip-tests] [--skip-data] [--skip-ffi] [--skip-flutter] [--skip-train]"
      exit 0
      ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

step() { printf '\n\033[1;36m==>\033[0m %s\n' "$*"; }
ok() { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }

printf '\033[1;33mReal Estate Price Prediction - Linux/macOS setup\033[0m\n'
printf 'Project: %s\n' "$ROOT"

# ---------------------------------------------------------------------------
# 1) uv + Python 3.12 dependencies
# ---------------------------------------------------------------------------
if ! command -v uv >/dev/null 2>&1; then
  if [ -x "$HOME/.local/bin/uv" ]; then
    export PATH="$HOME/.local/bin:$PATH"
  else
    step "uv not found. Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
    command -v uv >/dev/null 2>&1 || {
      echo "uv installation failed. Open a new terminal and rerun ./install.sh" >&2
      exit 1
    }
  fi
fi
ok "uv $(uv --version | awk '{print $2}')"

step "Installing Python dependencies (uv sync)..."
uv sync
ok "Dependencies installed."

# ---------------------------------------------------------------------------
# 2) Dataset
# ---------------------------------------------------------------------------
RAW_CSV="$ROOT/data/raw/real_estate_ads.csv"
ARCHIVE="$ROOT/data/raw/real_estate_ads.csv.xz"

if [ "$SKIP_DATA" -eq 1 ]; then
  ok "Skipping dataset preparation (--skip-data)."
elif [ -f "$RAW_CSV" ]; then
  step "Slimming and compressing the dataset (first run may take a few minutes)..."
  uv run python -m real_estate.data.compress --slim --remove-source
  ok "Dataset prepared: $ARCHIVE"
elif [ -f "$ARCHIVE" ]; then
  ok "Compressed dataset already present."
else
  warn "No dataset found in data/raw/."
  warn "Put real_estate_ads.csv (or real_estate_ads.csv.xz) there, then rerun ./install.sh"
fi

# ---------------------------------------------------------------------------
# 3) Model (train only when the dataset is available)
# ---------------------------------------------------------------------------
if [ ! -f "$ROOT/models/classifier.bin" ] && [ "$SKIP_TRAIN" -eq 0 ] && [ -f "$ARCHIVE" ]; then
  step "Training the price-range classifier on every sale listing..."
  uv run python -m real_estate.models.train_classifier --model xgboost
  uv run python -m real_estate.models.export_ffi
  ok "Model trained and exported."
fi

# ---------------------------------------------------------------------------
# 4) C / FFI library
# ---------------------------------------------------------------------------
if [ "$SKIP_FFI" -eq 0 ]; then
  if [ ! -f "$ROOT/models/classifier.bin" ]; then
    warn "models/classifier.bin not found; skipping the C/FFI build."
  elif ! command -v cmake >/dev/null 2>&1; then
    warn "CMake not found; skipping the C/FFI build."
    warn "Install CMake and run: make ffi-build"
  else
    step "Building the C FFI library..."
    cmake -S ffi -B ffi/build -DCMAKE_BUILD_TYPE=Release >/dev/null
    cmake --build ffi/build -j >/dev/null
    ok "C FFI library built in ffi/build."
  fi
fi

# ---------------------------------------------------------------------------
# 5) Flutter plugin
# ---------------------------------------------------------------------------
if [ "$SKIP_FLUTTER" -eq 0 ]; then
  if command -v flutter >/dev/null 2>&1; then
    step "Fetching Flutter dependencies..."
    (cd flutter/real_estate_ffi/example && flutter pub get >/dev/null)
    ok "Flutter dependencies ready."
  else
    warn "Flutter is not installed; skipping. Install it from https://flutter.dev"
  fi
fi

# ---------------------------------------------------------------------------
# 6) Tests
# ---------------------------------------------------------------------------
if [ "$SKIP_TESTS" -eq 0 ]; then
  step "Running tests..."
  uv run pytest -q
  ok "All tests passed."
fi

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
printf '\n\033[1;32mSetup finished.\033[0m\n\n'
cat <<'EOF'
Next commands:
  make train                 # regression model (auto-prepares data)
  make train-classifier      # price-range classifier + FFI export
  make classify              # interactive price-range prediction
  make ffi-test              # C layer sanity check
  make flutter-run           # run the desktop app on Linux

Packaging:
  ./package.sh linux         # Linux .tar.gz
  ./package.sh android       # universal APK
  ./package.sh all           # everything this host can build
  ./package.sh windows       # (on Windows) .exe installer
  ./package.sh ios           # (on macOS) .ipa

Flutter:
  cd flutter/real_estate_ffi/example
  flutter build linux --release
EOF
