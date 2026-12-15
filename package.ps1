#requires -version 5.1
<#
    Windows entry point for packaging.

        .\package.ps1 windows    Portable .zip + Inno Setup .exe
        .\package.ps1 android    Universal APK
        .\package.ps1 all        Windows + Android
        .\package.ps1 clean      Remove dist/ and Flutter build output
        .\package.ps1 icons      Regenerate icons

    On macOS/Linux use ./package.sh instead.
#>

[CmdletBinding()]
param(
    [ValidateSet("windows", "android", "all", "clean", "icons")]
    [string]$Target = "all"
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$ProjectRoot = $PSScriptRoot
$ExampleDir = Join-Path $ProjectRoot "flutter\real_estate_ffi\example"
$PluginDir = Join-Path $ProjectRoot "flutter\real_estate_ffi"
$DistDir = if ($env:DIST_DIR) { $env:DIST_DIR } else { Join-Path $ProjectRoot "dist" }

function Write-Step { param([string]$Message) Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok { param([string]$Message) Write-Host "[ok] $Message" -ForegroundColor Green }

function Get-AppVersion {
    $pubspec = Get-Content (Join-Path $ExampleDir "pubspec.yaml") -Raw
    if ($env:APP_VERSION) { return $env:APP_VERSION }
    if ($pubspec -match '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)') { return $Matches[1] }
    return "1.0.0"
}

function Invoke-Icons {
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
        throw "uv is required to regenerate icons."
    }
    Push-Location $ProjectRoot
    try { & uv run python packaging/make_icons.py }
    finally { Pop-Location }
}

function Invoke-Android {
    # Prefer the shared bash script (Git Bash/WSL) so Linux and Windows produce
    # byte-identical layout and messages.
    $bash = Get-Command bash -ErrorAction SilentlyContinue
    if ($bash) {
        & bash (Join-Path $ProjectRoot "packaging\android\build.sh")
        if (-not $?) { throw "Android packaging failed." }
        return
    }

    Write-Step "Syncing C sources and model into the Flutter plugin"
    Copy-Item (Join-Path $ProjectRoot "ffi\src\real_estate.c") (Join-Path $PluginDir "src\real_estate.c") -Force
    Copy-Item (Join-Path $ProjectRoot "ffi\include\real_estate.h") (Join-Path $PluginDir "src\real_estate.h") -Force
    Copy-Item (Join-Path $ProjectRoot "models\classifier.bin") (Join-Path $PluginDir "assets\classifier.bin") -Force

    Write-Step "Building universal APK with the Flutter CLI"
    if (-not $env:ANDROID_HOME -and -not $env:ANDROID_SDK_ROOT) {
        $sdk = Join-Path $env:LOCALAPPDATA "Android\Sdk"
        if (Test-Path $sdk) { $env:ANDROID_HOME = $sdk }
    }
    $version = Get-AppVersion
    Push-Location $ExampleDir
    try {
        & flutter build apk --release --target-platform android-arm,android-arm64,android-x64 --build-name $version
        if ($LASTEXITCODE -ne 0) { throw "flutter build apk failed." }
    }
    finally { Pop-Location }

    New-Item -ItemType Directory -Path $DistDir -Force | Out-Null
    $apk = Join-Path $ExampleDir "build\app\outputs\flutter-apk\app-release.apk"
    $apkTarget = Join-Path $DistDir "real-estate-valuator-$version-universal.apk"
    Copy-Item $apk $apkTarget -Force
    $hash = (Get-FileHash $apkTarget -Algorithm SHA256).Hash.ToLower()
    Write-Ok ("APK: {0} ({1:N1} MB)" -f $apkTarget, ((Get-Item $apkTarget).Length / 1MB))
    Write-Host "    sha256: $hash"
}

switch ($Target) {
    "windows" {
        & (Join-Path $ProjectRoot "packaging\windows\build.ps1")
        if (-not $?) { throw "Windows packaging failed." }
    }
    "android" { Invoke-Android }
    "all" {
        & (Join-Path $ProjectRoot "packaging\windows\build.ps1")
        if (-not $?) { throw "Windows packaging failed." }
        Invoke-Android
    }
    "clean" {
        Write-Step "Cleaning dist and Flutter build directories"
        if (Test-Path $DistDir) { Remove-Item $DistDir -Recurse -Force }
        foreach ($path in @(
            (Join-Path $PluginDir "build"),
            (Join-Path $ExampleDir "build"),
            (Join-Path $PluginDir ".dart_tool"),
            (Join-Path $ExampleDir ".dart_tool"),
            (Join-Path $ExampleDir "android\.gradle"),
            (Join-Path $ExampleDir "android\.cxx"),
            (Join-Path $ExampleDir "android\app\.cxx")
        )) {
            if (Test-Path $path) { Remove-Item $path -Recurse -Force }
        }
        Write-Ok "Clean."
    }
    "icons" { Invoke-Icons }
}
