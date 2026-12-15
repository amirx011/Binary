#requires -version 5.1
<#
    Build the Windows release of Property Valuer and, when Inno Setup is
    installed, a single-file installer (.exe).

    Run on Windows from the repository root:

        .\package.ps1 windows
        # or directly:
        .\packaging\windows\build.ps1
        .\packaging\windows\build.ps1 -PortableOnly

    Outputs in dist\:
        real-estate-valuator-<version>-windows-x64.zip    portable build
        PropertyValuer-<version>-setup.exe                installer (Inno Setup)
#>

[CmdletBinding()]
param(
    [switch]$PortableOnly
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$ScriptDir = $PSScriptRoot
$ProjectRoot = (Resolve-Path (Join-Path $ScriptDir "..\..")).Path
$ExampleDir = Join-Path $ProjectRoot "flutter\real_estate_ffi\example"
$PluginDir = Join-Path $ProjectRoot "flutter\real_estate_ffi"
$DistDir = if ($env:DIST_DIR) { $env:DIST_DIR } else { Join-Path $ProjectRoot "dist" }

function Write-Step { param([string]$Message) Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok { param([string]$Message) Write-Host "[ok] $Message" -ForegroundColor Green }
function Write-Warn { param([string]$Message) Write-Host "[!] $Message" -ForegroundColor Yellow }

$pubspec = Get-Content (Join-Path $ExampleDir "pubspec.yaml") -Raw
$version = if ($env:APP_VERSION) { $env:APP_VERSION } elseif ($pubspec -match '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)') { $Matches[1] } else { "1.0.0" }

Write-Host "Property Valuer - Windows packaging $version" -ForegroundColor Yellow

# ---------------------------------------------------------------------------
# 1) Keep the plugin's C sources and model in sync
# ---------------------------------------------------------------------------
Write-Step "Syncing C sources and model into the Flutter plugin"
$model = Join-Path $ProjectRoot "models\classifier.bin"
if (-not (Test-Path $model)) {
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
        throw "models\classifier.bin is missing and uv is not installed. Run: uv run python -m real_estate.models.export_ffi"
    }
    & uv run python -m real_estate.models.export_ffi
    if ($LASTEXITCODE -ne 0) { throw "Model export failed." }
}
Copy-Item (Join-Path $ProjectRoot "ffi\src\real_estate.c") (Join-Path $PluginDir "src\real_estate.c") -Force
Copy-Item (Join-Path $ProjectRoot "ffi\include\real_estate.h") (Join-Path $PluginDir "src\real_estate.h") -Force
Copy-Item $model (Join-Path $PluginDir "assets\classifier.bin") -Force
Write-Ok "Plugin assets are current."

# ---------------------------------------------------------------------------
# 2) Build the Flutter Windows release
# ---------------------------------------------------------------------------
Write-Step "Building Flutter Windows release (Visual Studio C++ toolchain required)"
Push-Location $ExampleDir
try {
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed." }
    & flutter build windows --release --build-name $version
    if ($LASTEXITCODE -ne 0) { throw "flutter build windows failed." }
}
finally {
    Pop-Location
}

$bundle = Join-Path $ExampleDir "build\windows\x64\runner\Release"
if (-not (Test-Path (Join-Path $bundle "real-estate-valuator.exe"))) {
    throw "Expected real-estate-valuator.exe in $bundle. Check windows\CMakeLists.txt BINARY_NAME."
}
Write-Ok "Windows bundle built."

# ---------------------------------------------------------------------------
# 3) Portable zip
# ---------------------------------------------------------------------------
New-Item -ItemType Directory -Path $DistDir -Force | Out-Null
$portableName = "real-estate-valuator-$version-windows-x64"
$portableDir = Join-Path $DistDir $portableName
if (Test-Path $portableDir) { Remove-Item $portableDir -Recurse -Force }
New-Item -ItemType Directory -Path $portableDir -Force | Out-Null
Copy-Item (Join-Path $bundle "*") $portableDir -Recurse -Force
Copy-Item (Join-Path $ScriptDir "README.txt") (Join-Path $portableDir "README.txt") -Force

$zipPath = Join-Path $DistDir "$portableName.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path (Join-Path $portableDir "*") -DestinationPath $zipPath -CompressionLevel Optimal
Remove-Item $portableDir -Recurse -Force
Write-Ok ("Portable build: {0} ({1:N1} MB)" -f $zipPath, ((Get-Item $zipPath).Length / 1MB))

# ---------------------------------------------------------------------------
# 4) Inno Setup installer (.exe)
# ---------------------------------------------------------------------------
if ($PortableOnly) {
    Write-Warn "Skipping the installer because -PortableOnly was passed."
}
else {
    $isccCandidates = @()
    if (${env:ProgramFiles(x86)}) {
        $isccCandidates += (Join-Path ${env:ProgramFiles(x86)} "Inno Setup 6\ISCC.exe")
    }
    if ($env:ProgramFiles) {
        $isccCandidates += (Join-Path $env:ProgramFiles "Inno Setup 6\ISCC.exe")
    }
    if ($env:LOCALAPPDATA) {
        $isccCandidates += (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe")
    }
    $iscc = $null
    foreach ($candidate in $isccCandidates) {
        if ($candidate -and (Test-Path $candidate)) { $iscc = $candidate; break }
    }
    if (-not $iscc) {
        $command = Get-Command ISCC.exe -ErrorAction SilentlyContinue
        if ($command) { $iscc = $command.Source }
    }

    if ($iscc) {
        Write-Step "Creating the .exe installer with Inno Setup"
        $iss = Join-Path $ScriptDir "installer.iss"
        & $iscc "/DMyAppVersion=$version" "/DSourceDir=$bundle" "/DOutputDir=$DistDir" $iss
        if ($LASTEXITCODE -ne 0) { throw "Inno Setup compilation failed." }
        $installer = Join-Path $DistDir "PropertyValuer-$version-setup.exe"
        if (Test-Path $installer) {
            $hash = (Get-FileHash $installer -Algorithm SHA256).Hash.ToLower()
            Write-Ok ("Installer: {0} ({1:N1} MB)" -f $installer, ((Get-Item $installer).Length / 1MB))
            Write-Host "    sha256: $hash"
        }
    }
    else {
        Write-Warn "Inno Setup 6 was not found; the .exe installer was skipped."
        Write-Host "    Install it with: winget install JRSoftware.InnoSetup"
        Write-Host "    Then rerun: .\packaging\windows\build.ps1"
    }
}

Write-Host ""
Write-Ok "Windows packaging finished."
Write-Host "    dist\ with the portable .zip and (optionally) the setup .exe"
