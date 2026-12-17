# بسته‌بندی و نصب / Packaging and installation

این پوشه بسته‌های قابل نصب برای چهار پلتفرم می‌سازد. همه خروجی‌ها در `dist/` قرار می‌گیرند و `dist/` در `.gitignore` است.

> بسته‌ها حجیم‌اند (APK یونیورسال ~۵۲MB، tar لینوکس ~۱۵MB). برای نگه‌داشتن پروژه زیر سقف ۵۰۰MB، بعد از ساخت آن‌ها را از `dist/` بیرون ببر یا `./package.sh clean` بزن؛ کد و مدل دوباره بسته‌بندی می‌شوند.

```
./package.sh all        # هر چیزی که میزبان فعلی بتواند بسازد
./package.sh linux      # Linux   -> .tar.gz
./package.sh android    # Android -> APK یونیورسال
./package.sh windows    # Windows -> .exe / .zip   (فقط روی ویندوز)
./package.sh ios        # iOS     -> .ipa          (فقط روی macOS)
./package.sh icons      # ساخت دوباره آیکون‌ها
./package.sh clean      # حذف dist/ و build های موقت
```

روی ویندوز:

```powershell
.\package.ps1 windows
.\package.ps1 android
.\package.ps1 all
.\package.ps1 clean
```

## پیش‌نیازها

| هدف | نیازمندی |
| --- | --- |
| Linux | Flutter، GTK 3، CMake، `tar` |
| Android | Flutter، Android SDK + NDK، Java ۱۷+ |
| Windows | Flutter، Visual Studio 2022 (Desktop C++)، Inno Setup 6 (برای `.exe`) |
| iOS | macOS، Xcode، Team/Provisioning در Runner |

اسکریپت‌ها قبل از build، فایل‌های `ffi/src/real_estate.c`، `ffi/include/real_estate.h` و `models/classifier.bin` را با پلاگین فلاتر همگام می‌کنند. اگر مدل نبود و `uv` نصب بود، خودشان `export_ffi` را اجرا می‌کنند.

## Linux

```bash
make package-linux
# یا
bash packaging/linux/build.sh
```
خروجی: `dist/real-estate-valuator-<version>-linux-x64.tar.gz`

داخل بسته:

```
real-estate-valuator-<version>-linux-x64/
├── app/                    # bundle کامل Flutter (اجرایی + lib/ + data/)
├── install.sh              # نصب کاربری/سیستمی/مسیر دلخواه
├── uninstall.sh
├── icon.png
└── README.txt
```

نصب:

```bash
tar -xzf dist/real-estate-valuator-1.0.0-linux-x64.tar.gz
cd real-estate-valuator-1.0.0-linux-x64
./install.sh                      # ~/.local/bin + منوی برنامه‌ها
sudo ./install.sh --system        # /usr/local
./install.sh --prefix /opt/valuator
./install.sh --no-desktop         # بدون میان‌بر منو
./uninstall.sh                    # با همان --prefix/--system
```

## Android

```bash
make package-android
# یا
bash packaging/android/build.sh
```

خروجی: `dist/real-estate-valuator-<version>-universal.apk`

- APK یونیورسال شامل `arm64-v8a`، `armeabi-v7a` و `x86_64` است.
- با `ANDROID_HOME` یا مسیرهای رایج (`~/Android/Sdk`، `~/Library/Android/sdk`، `%LOCALAPPDATA%\Android\Sdk`) SDK را پیدا می‌کند.
- نسخه فعلی برای نصب مستقیم با کلید debug امضا می‌شود. برای انتشار، `signingConfig` را در `example/android/app/build.gradle.kts` تنظیم کن و نسخه را دوباره بساز.

نصب روی دستگاه:

```bash
./packaging/android/install.sh                       # آخرین APK در dist/
./packaging/android/install.sh path/to/app.apk
./packaging/android/install.sh --device emulator-5554
./packaging/android/install.sh --uninstall
```

## Windows

روی ویندوز از ریشه مخزن:

```powershell
.\package.ps1 windows
.\packaging\windows\build.ps1 -PortableOnly
```

خروجی‌ها:

- `dist\real-estate-valuator-<version>-windows-x64.zip` — پرتابل؛ فقط `real-estate-valuator.exe` را اجرا کن.
- `dist\PropertyValuer-<version>-setup.exe` — نصب‌کننده Inno Setup (Start Menu، میان‌بر دسکتاپ اختیاری، uninstaller).

اگر Inno Setup نصب نبود:

```powershell
winget install JRSoftware.InnoSetup
```

`installer.iss` از `packaging/assets/real-estate-valuator.ico` استفاده می‌کند؛ مسیرها نسبت به همان فایل resolve می‌شوند.

## iOS

روی macOS:

```bash
./package.sh ios
EXPORT_METHOD=development ./package.sh ios
EXPORT_METHOD=app-store ./package.sh ios
```

خروجی: `dist/real-estate-valuator-<version>.ipa`

- در Xcode یک‌بار Team و Bundle Identifier (`com.realestate.valuator`) را تنظیم کن.
- `ad-hoc` (پیش‌فرض) برای دستگاه‌های ثبت‌شده در provisioning profile مناسب است.
- برای App Store/TestFlight از `EXPORT_METHOD=app-store` و App Store Connect استفاده کن.

نصب روی دستگاه:

```bash
./packaging/ios/install.sh --list
./packaging/ios/install.sh dist/real-estate-valuator-1.0.0.ipa
./packaging/ios/install.sh --device <UDID> --bundle path/to/Runner.app
```

اگر `ideviceinstaller` نداری: `brew install libimobiledevice`.

## عیب‌یابی

- **Gradle lock / `Timeout waiting to lock build logic queue`**: یک daemon قدیمی را ببند:
  ```bash
  cd flutter/real_estate_ffi/example/android && ./gradlew --stop
  ```
  سپس دوباره build کن.
- **خرابی دانلود NDK / `Error reading Zip content from a SeekableByteChannel`**: نسخه‌ای که Flutter پیش‌فرض می‌خواهد نصب نشده است. یا با `sdkmanager "ndk;28.2.13676358"` نصبش کن، یا در `example/android/app/build.gradle.kts` مقدار `ndkVersion` را روی نسخه نصب‌شده (`ls $ANDROID_HOME/ndk`) بگذار. پوشه نیمه‌کاره NDK را قبل از تلاش دوباره حذف کن.
- **`flutter build apk` از SDK ایراد می‌گیرد**: `export ANDROID_HOME="$HOME/Android/Sdk"`.
- **حجم پروژه از ۵۰۰MB گذشت**: خروجی‌های build موقتی‌اند (build اندروید و کش Gradle محلی می‌تواند بیش از ۱GB شود):
  ```bash
  ./package.sh clean
  # یا فقط: make clean-flutter
  ```
  `.venv` و وابستگی‌های نصب‌شده حذف نمی‌شوند.
- **Windows SmartScreen**: فایل نصب امضای تجاری ندارد؛ «More info → Run anyway».
- **مدل قدیمی در بسته**: `make flutter-sync` یا دوباره `./package.sh ...` را اجرا کن.

## آیکون‌ها

```bash
uv run python packaging/make_icons.py
```

از یک طرح، آیکون Linux/Windows (ICO چنداندازه)، Android (mipmap 48–192) و iOS/macOS (همه اندازه‌های Contents.json) ساخته می‌شود.
