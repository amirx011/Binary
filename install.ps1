#requires -version 5.1
<#
    Windows setup for the real-estate price prediction project.

    Usage (PowerShell):
        .\install.ps1
        .\install.ps1 -SkipTests
        .\install.ps1 -SkipData
        .\install.ps1 -SkipFfi

    Or simply double-click install.bat.
#>

[CmdletBinding()]
param(
    [switch]$SkipTests,
    [switch]$SkipData,
    [switch]$SkipFfi
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$ProjectRoot = $PSScriptRoot
Set-Location $ProjectRoot

function Write-Step {
    param([string]$Message)
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "[ok] $Message" -ForegroundColor Green
}

Write-Host "Real Estate Price Prediction - Windows setup" -ForegroundColor Yellow
Write-Host "Project: $ProjectRoot"

# ---------------------------------------------------------------------------
# 1) uv
# ---------------------------------------------------------------------------
$uv = Get-Command uv -ErrorAction SilentlyContinue
if (-not $uv) {
    Write-Step "uv not found. Installing uv..."
    Invoke-RestMethod https://astral.sh/uv/install.ps1 | Invoke-Expression
    $env:Path = "$env:USERPROFILE\.local\bin;$env:USERPROFILE\.cargo\bin;$env:Path"

    $uv = Get-Command uv -ErrorAction SilentlyContinue
    if (-not $uv) {
        throw "uv installation failed. Close this window, open a new PowerShell, and run the script again."
    }
}
Write-Ok ("uv " + (uv --version))

# ---------------------------------------------------------------------------
# 2) Python environment + dependencies (uv installs Python 3.12 if needed)
# ---------------------------------------------------------------------------
Write-Step "Installing dependencies (uv sync)..."
uv sync
if ($LASTEXITCODE -ne 0) {
    throw "uv sync failed with exit code $LASTEXITCODE"
}
Write-Ok "Dependencies installed."

# ---------------------------------------------------------------------------
# 3) Dataset: keep only model columns and compress to .xz
# ---------------------------------------------------------------------------
if (-not $SkipData) {
    Write-Step "Preparing dataset..."

    $rawCsv = Join-Path $ProjectRoot "data\raw\real_estate_ads.csv"
    $archive = Join-Path $ProjectRoot "data\raw\real_estate_ads.csv.xz"

    if (Test-Path $rawCsv) {
        Write-Host "Found raw CSV. Slimming and compressing (first run may take a few minutes)..."
        uv run python -m real_estate.data.compress --slim --remove-source
        if ($LASTEXITCODE -ne 0) {
            throw "Dataset preparation failed."
        }
    }
    elseif (Test-Path $archive) {
        Write-Ok "Compressed dataset already present (no extraction needed)."
    }
    else {
        Write-Warning "No dataset found in data\raw\. Put real_estate_ads.csv there and run this script again."
    }
}

# ---------------------------------------------------------------------------
# 4) C / FFI layer (optional; needs CMake + a C compiler)
# ---------------------------------------------------------------------------
if (-not $SkipFfi) {
    $modelPath = Join-Path $ProjectRoot "models\classifier.bin"
    $cmake = Get-Command cmake -ErrorAction SilentlyContinue

    if (-not (Test-Path $modelPath)) {
        Write-Warning "models\classifier.bin not found. Train first:"
        Write-Host "  uv run python -m real_estate.models.train_classifier --model xgboost"
        Write-Host "  uv run python -m real_estate.models.export_ffi"
    }
    elseif (-not $cmake) {
        Write-Warning "CMake not found; skipping the C/FFI build."
        Write-Host "Install CMake (winget install Kitware.CMake) or Visual Studio Build Tools, then run:"
        Write-Host "  cmake -S ffi -B ffi\build -DCMAKE_BUILD_TYPE=Release"
        Write-Host "  cmake --build ffi\build --config Release"
    }
    else {
        Write-Step "Building the C FFI library..."
        cmake -S ffi -B ffi/build -DCMAKE_BUILD_TYPE=Release
        if ($LASTEXITCODE -ne 0) {
            throw "CMake configure failed."
        }
        cmake --build ffi/build --config Release
        if ($LASTEXITCODE -ne 0) {
            throw "CMake build failed."
        }
        Write-Ok "C FFI library built in ffi\build."
    }
}

# ---------------------------------------------------------------------------
# 5) Tests
# ---------------------------------------------------------------------------
if (-not $SkipTests) {
    Write-Step "Running tests..."
    uv run pytest -q
    if ($LASTEXITCODE -ne 0) {
        throw "Tests failed."
    }
    Write-Ok "All tests passed."
}

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "Setup finished." -ForegroundColor Green
Write-Host ""
Write-Host "Next commands (PowerShell):"
Write-Host "  uv run python -m real_estate.models.train --model ridge --nrows 300000 --sample 100000"
Write-Host "  uv run python -m real_estate.models.train --model xgboost"
Write-Host "  uv run python -m real_estate.models.train_classifier --model xgboost"
Write-Host "  uv run python -m real_estate.models.classify --lang en"
Write-Host "  uv run python -m real_estate.models.predict --nrows 500"
Write-Host "  uv run pytest -q"
Write-Host ""
Write-Host "Flutter plugin (Windows/Android/iOS/Linux):"
Write-Host "  cd flutter\real_estate_ffi\example"
Write-Host "  flutter build windows"
Write-Host "  flutter build apk --release"
Write-Host ""
Write-Host "Optional: install GNU Make (winget install GnuWin32.Make) to use 'make train'."
