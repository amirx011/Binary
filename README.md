# پیش‌بینی قیمت املاک

پروژه‌ای کامل برای برآورد قیمت آگهی‌های فروش املاک ایران: مدل دسته‌بندی بازه قیمت + رگرسیون قیمت، لایه C مستقل از پایتون، پلاگین Flutter و اپلیکیشن دوزبانه (فارسی/انگلیسی) برای **Linux، Windows، Android و iOS**.

مدل روی **همه آگهی‌های فروش** دیتاست `real_estate_ads.csv` (آپارتمان، ویلا/خانه، زمین، مغازه، اداری، صنعتی/کشاورزی و پیش‌فروش؛ حدود ۵۵۸ هزار آگهی معتبر) آموزش می‌بیند و ۵۶ ویژگی ورودی دارد: متراژ بنا و زمین، تعداد خواب، سال ساخت، طبقه و کل طبقات، واحد در هر طبقه، آسانسور/پارکینگ/انباری/بالکن/استخر، بازسازی و سند تجاری، شهر و محله، نوع ملک و نسبت‌های ساخته‌شده (نسبت زمین به بنا، سهم طبقه، متراژ هر خواب، مساحت کل).

## ساختار پروژه

```
real-estate-price-prediction/
├── data/
│   ├── raw/real_estate_ads.csv.xz  # داده سبک و فشرده (~۱۸MB، ۴۵ ستون مدل)
│   ├── interim/                    # داده نیمه‌پاک‌شده
│   └── processed/                  # داده نهایی / خروجی پیش‌بینی
├── notebooks/01_eda.ipynb          # کاوش داده
├── src/real_estate/
│   ├── config.py                   # مسیرها، ستون‌ها، ویژگی‌های مشتق‌شده
│   ├── data/load.py                # خواندن + پاک‌سازی + ویژگی‌های مشتق‌شده
│   ├── data/compress.py            # سبک‌سازی و فشرده‌سازی خودکار داده
│   ├── features/build.py           # Pipeline و پارامترهای XGBoost
│   ├── features/target.py          # ساخت بازه‌های قیمتی (چارک)
│   ├── models/train.py             # آموزش رگرسیون + ارزیابی
│   ├── models/train_classifier.py  # آموزش دسته‌بندی بازه قیمت
│   ├── models/export_ffi.py        # خروجی باینری مستقل (فرمت v4)
│   ├── models/classify.py          # پیش‌بینی تعاملی + پارسر متن فارسی/انگلیسی
│   ├── models/evaluate.py          # معیارهای MAE/RMSE/R²/MAPE
│   └── models/predict.py           # پیش‌بینی با مدل رگرسیون
├── models/                         # classifier.joblib + classifier.bin + متادیتا
├── reports/                        # metrics.json، classification.json، figures/
├── ffi/
│   ├── include/real_estate.h       # API لایه C (re_predict_simple / re_predict_full)
│   ├── src/real_estate.c           # پیاده‌سازی مستقل از پایتون
│   ├── tools/predict.c             # CLI تست لایه C
│   └── CMakeLists.txt              # build برای Linux/Windows/macOS/Android/iOS
├── flutter/real_estate_ffi/        # پلاگین Flutter + اپ نمونه دوزبانه
├── packaging/
│   ├── linux/                      # ساخت .tar.gz + install.sh/uninstall.sh
│   ├── android/                    # ساخت APK یونیورسال + نصب با adb
│   ├── windows/                    # ساخت .exe با Inno Setup + نسخه پرتابل
│   ├── ios/                        # ساخت .ipa + نصب روی دستگاه
│   └── make_icons.py               # آیکون همه پلتفرم‌ها از یک طرح
├── tests/                          # تست‌های پایتون، ویژگی‌ها و FFI
├── install.sh / install.ps1        # نصب محیط توسعه (Linux/macOS و Windows)
├── package.sh / package.ps1        # ساخت بسته‌های نصبی
├── Makefile
└── .gitignore
```

## نصب محیط توسعه

نسخه سبک و CPU-only است (بدون CUDA/GPU).

### Linux و macOS

```bash
./install.sh                # uv + وابستگی‌ها + داده + مدل + FFI + تست
./install.sh --skip-tests   # گزینه‌های دیگر: --skip-data --skip-ffi --skip-flutter --skip-train
```

اسکریپت این کارها را می‌کند:

1. اگر `uv` نباشد نصبش می‌کند و پایتون ۳.۱۲ را می‌آورد.
2. `uv sync` را اجرا می‌کند (`.venv` ساخته می‌شود).
3. اگر `data/raw/real_estate_ads.csv` باشد آن را سبک و به `.xz` فشرده می‌کند.
4. اگر داده موجود و مدل نبود، مدل دسته‌بندی را آموزش می‌دهد و خروجی FFI می‌سازد.
5. کتابخانه C را با CMake می‌سازد و تست‌ها را اجرا می‌کند.

معادل دستی:

```bash
make setup              # = uv sync
make data               # سبک‌سازی/فشرده‌سازی در صورت وجود CSV خام
make train-classifier   # آموزش مدل + خروجی classifier.bin
make ffi-build          # ساخت کتابخانه C
make test               # pytest
make help               # فهرست همه هدف‌ها
```

### Windows

ساده‌ترین راه: روی `install.bat` دوبار کلیک کن، یا:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
.\install.ps1 -SkipTests
```

`install.ps1` همان مراحل لینوکس را انجام می‌دهد (uv، وابستگی‌ها، داده، مدل/FFI در صورت وجود، تست). `make` روی ویندوز اجباری نیست؛ دستورهای `uv run python -m ...` را مستقیم اجرا کن.

Jupyter در وابستگی‌های اصلی نیست:

```bash
make eda    # Jupyter را فقط برای همان اجرا نصب و باز می‌کند
```

## آموزش و ارزیابی

```bash
make train-quick        # رگرسیون سریع روی نمونه ۱۰۰ هزار ردیفی
make train              # رگرسیون کامل با XGBoost (داده را خودکار آماده می‌کند)
make train-classifier   # دسته‌بندی بازه قیمت روی همه آگهی‌های فروش + خروجی FFI
```

> `make train` قبل از آموزش `make data` را اجرا می‌کند: اگر CSV خام باشد فقط ستون‌های موردنیاز مدل را نگه می‌دارد، به `real_estate_ads.csv.xz` فشرده می‌کند (بعد از بررسی تعداد ردیف‌ها) و CSV اصلی را حذف می‌کند. حجم داده از ۷۴۵ به حدود ۱۸ مگابایت می‌رسد و pandas نسخه فشرده را مستقیم می‌خواند.

آخرین نتیجه آموزش مدل دسته‌بندی (فرمت v4، ۲۸۰۰ درخت، ۵۶ ویژگی):

| معیار | مقدار |
| --- | --- |
| دقت (Accuracy) | **۰.۷۰۷** |
| F1 ماکرو | ۰.۷۰۷ |
| F1 وزنی | ۰.۷۰۶ |
| داده آموزش | ۴۴۶٬۹۴۰ ردیف |
| داده تست | ۱۱۱٬۷۳۵ ردیف |

معیارها در `reports/classification.json` ذخیره می‌شوند؛ گزارش، دقت زیرمجموعه مسکونی را هم جداگانه می‌دهد (آخرین اجرا: **۰.۷۴۳** روی ۸۳٬۲۶۵ نمونه تست مسکونی).

گزینه‌های مهم آموزش:

```bash
# فقط آپارتمان/ویلا (مقایسه با نسخه قبلی)
uv run python -m real_estate.models.train_classifier --residential-only

# کنترل مستقیم مدل
uv run python -m real_estate.models.train_classifier \
  --estimators 3200 --max-depth 8 --learning-rate 0.05

# نمونه‌گیری برای آزمایش سریع
uv run python -m real_estate.models.train_classifier --sample 80000

# تعداد بازه‌های قیمت
uv run python -m real_estate.models.train_classifier --bins 5
```

## پیش‌بینی قیمت یک ملک

### تعاملی

```bash
make classify
```

### مستقیم با فیلدها

```bash
uv run python -m real_estate.models.classify \
  --city تهران --size 100 --rooms 2 --year 1395 \
  --floor 3 --total-floors 6 --unit-per-floor 2 \
  --elevator y --parking y --warehouse n --balcony y
```

### با متن آزاد فارسی/انگلیسی

```bash
uv run python -m real_estate.models.classify --text "خانه ۱۰۰ متری تهران با پارکینگ"
uv run python -m real_estate.models.classify \
  --text "2 bedroom apartment 85 m2 in Tehran with parking and elevator" --lang en
```

پارسر متن، متراژ، شهر، خواب، سال ساخت، طبقه، نوع ملک (آپارتمان/ویلا/زمین/مغازه/اداری/پیش‌فروش) و آسانسور/پارکینگ/انباری را استخراج می‌کند. اگر متراژ پیدا نشود پیام راهنما می‌دهد؛ برای دقت بیشتر حالت فیلدبه‌فیلد را استفاده کن.

گزینه‌های جدید CLI: `--land-size`، `--total-floors`، `--unit-per-floor`، `--balcony`، `--rebuilt`، `--pool`، `--business-deed`.

خروجی نمونه (`--text "خانه ۱۰۰ متری تهران"`):

```
=== نتیجه ===
بازه قیمتی: بیشتر از 6.0 میلیارد تومان
محدوده معمول: 7.4 تا 22.0 میلیارد تومان
احتمال این بازه: 40.2%
برآورد تقریبی: 6.1 میلیارد تومان
```

- بازه‌ها با چارک روی همه آگهی‌های فروش محاسبه می‌شوند: **۱.۵ / ۲.۹ / ۶.۰ میلیارد تومان**.
- «محدوده معمول» ۶۰٪ میانی قیمت آگهی‌های همان بازه است (صدک ۲۰ تا ۸۰). این عدد بازه‌های مدل را عوض نمی‌کند و فقط تصویر واقعی‌تری از قیمت‌های داخل آن بازه می‌دهد؛ به همین دلیل در بازه بالای ۶ میلیارد پهن‌تر است (دنباله بلند قیمت).
- برچسب‌های فارسی و انگلیسی داخل مدل ذخیره می‌شوند؛ `--lang en` فقط زبان نمایش را عوض می‌کند.
- خروجی اصلی، بازه و احتمال است. عدد «برآورد تقریبی» میانگین وزنی میانه قیمت بازه‌ها با احتمال هر بازه است؛ برای تخمین نقطه‌ای دقیق‌تر، رگرسیون جدا را با `make predict` اجرا کن.
- بازه‌های باریک‌تر به قیمت افت دقت ممکن نیست: با ۶ بازه دقت از ۰.۷۰۷ به ۰.۶۱۴ و با ۸ بازه به ۰.۵۴۲ می‌رسد (همان split و همان ویژگی‌ها). برای همین ۴ بازه پیش‌فرض مانده و به‌جای باریک‌کردن مرزها، «محدوده معمول» اضافه شده است.

## لایه C و FFI

مدل به یک فایل باینری مستقل (**فرمت v4**) تبدیل می‌شود که کتابخانه C بدون پایتون، pandas یا XGBoost آن را می‌خواند. همان کد روی Linux، Windows، Android، iOS و macOS کامپایل می‌شود.

```bash
make ffi-build   # classifier.bin + libreal_estate.so + CLI تست
make ffi-test
```

خروجی‌ها:

- `models/classifier.bin` — پیش‌پردازش + درخت‌ها + برچسب‌ها (حدود ۱۶MB)
- `ffi/build/libreal_estate.so` — کتابخانه مشترک لینوکس
- `ffi/build/real_estate_predict` — CLI تست

استفاده از C با همه جزئیات:

```c
#include "real_estate.h"

char error[512];
re_model *model = re_model_load("models/classifier.bin", error, sizeof(error));
if (model == NULL) {
    fprintf(stderr, "%s\n", error);
    return 1;
}

char *json = NULL;
int rc = re_predict_full(
    model,
    "تهران",          /* شهر: فارسی، English یا slug */
    NULL,             /* محله */
    "villa",          /* apartment / villa / plot / shop / office / presell */
    120,              /* متراژ بنا */
    300,              /* متراژ زمین (NAN اگر نامشخص) */
    3,                /* خواب */
    1390,             /* سال ساخت شمسی */
    4,                /* طبقه */
    6,                /* کل طبقات */
    2,                /* واحد در هر طبقه */
    1, 1, 1,          /* آسانسور، پارکینگ، انباری */
    1, 0, 0, -1,      /* بالکن، بازسازی، استخر، سند تجاری (-1 = نامشخص) */
    RE_LANG_FA,
    &json, error, sizeof(error)
);
if (rc == 0) {
    puts(json);
    re_free_string(json);
}
re_model_free(model);
```

`re_predict_simple` همان API قبلی است و فقط فیلدهای پایه را می‌گیرد؛ برای سازگاری حفظ شده و داخلاً `re_predict_full` را صدا می‌زند.

خروجی JSON شامل `class_id`، `label_fa`، `label_en`، `probability`، `estimated_price`، `typical_low`، `typical_high` و توزیع احتمال همه بازه‌هاست. `typical_low`/`typical_high` همان محدوده ۶۰٪ میانی بازه برنده‌اند و برای نمایش «محدوده معمول» در اپ استفاده می‌شوند. برای فلاتر، بارگذاری از حافظه:

```c
re_model *re_model_load_from_memory(const void *data, size_t size, ...);
```

نکته‌های پیاده‌سازی:

- آستانه‌های درخت‌ها و برگ‌ها `float32` و آمار پیش‌پردازش `float64` ذخیره می‌شوند تا خروجی C با پایتون در حد `1e-7` یکی باشد.
- ویژگی‌های مشتق‌شده (نسبت زمین به بنا، سهم طبقه، متراژ هر خواب، مساحت کل، پرچم‌های نوع ملک و امکانات) هم در `data/load.py` و هم در `real_estate.c` با فرمول یکسان ساخته می‌شوند؛ تست `tests/test_ffi.py` این برابری را چک می‌کند.
- `building_age` در ورودی تک‌ملکی `NaN` می‌ماند و با میانه داده آموزش پر می‌شود، دقیقاً مثل `classify.py`.

## پلاگین Flutter

پلاگین در `flutter/real_estate_ffi/` است و کد C را خودکار برای هر پلتفرم build می‌کند؛ مدل هم به‌صورت asset داخل پلاگین قرار دارد.

```dart
import 'package:real_estate_ffi/real_estate_ffi.dart';

final model = await RealEstateModel.fromAsset();
final result = model.predict(
  city: 'تهران',
  buildingSize: 120,
  landSize: 300,
  property: 'house-villa-sell',
  rooms: 3,
  constructionYear: 1390,
  floor: 4,
  totalFloors: 6,
  unitPerFloor: 2,
  elevator: 1,
  parking: 1,
  warehouse: 1,
  balcony: 1,
  rebuilt: 0,
  pool: 0,
  businessDeed: RealEstateModel.unknownInt,
  language: RealEstateLanguage.fa,
);
print(result.labelFa);          // بیشتر از 6.0 میلیارد تومان
print(result.estimatedPrice);   // 7.66e9
model.dispose();
```

فیلدهای اختیاری جدید: `landSize`، `totalFloors`، `unitPerFloor`، `balcony`، `rebuilt`، `pool`، `businessDeed`. مقدار ۱ = دارد، ۰ = ندارد، `unknownInt` = نامشخص.

### اپلیکیشن دوزبانه

اپ نمونه یک صفحه دوستونه است: ستون ورودی (توضیح سریع، شهر/محله، متراژ بنا و زمین، نوع ملک، خواب/سال/طبقه/کل طبقات/واحد در طبقه، امکانات) و ستون خروجی (بازه، محدوده معمول، احتمال، برآورد تقریبی، نمودار توزیع). دکمه فارسی/English کل رابط را عوض می‌کند و مدل کاملاً آفلاین اجرا می‌شود.

رابط کاربری فقط **دارک‌مود** است، با پالت بنفش پاستلی و فونت وزیرمتن؛ لایت‌مود عمداً حذف شده تا اپ در همه پلتفرم‌ها یک ظاهر ثابت داشته باشد. در حالت خالی، کارت «چطور کار می‌کند؟» سه قدم را نشان می‌دهد و در حالت نتیجه، دکمه کپی خلاصه گزارش‌ها را در کلیپ‌بورد می‌گذارد.

**هیچ ران‌تایم پایتونی داخل بسته نیست.** در زمان build فقط مدل با XGBoost آموزش داده می‌شود؛ خروجی نهایی یک مدل باینری (`classifier.bin`) به‌همراه کتابخانه C است که همان استنتاج درخت‌ها را انجام می‌دهد. پایتون فقط برای آموزش/تست روی ماشین توسعه لازم است.

```bash
cd flutter/real_estate_ffi/example

flutter build linux --release     # Linux
flutter build windows --release   # Windows (روی ویندوز)
flutter build apk --release       # Android (NDK لازم است)
flutter build ipa --release       # iOS (روی macOS با Xcode)
```

بعد از هر آموزش مجدد:

```bash
make flutter-sync
```

`make flutter-sync` فایل‌های `ffi/src/real_estate.c`، `ffi/include/real_estate.h` و `models/classifier.bin` را به پلاگین کپی می‌کند و اسکریپت‌های بسته‌بندی هم همین کار را خودکار انجام می‌دهند.

نکته‌های پلتفرمی:

- Android از NDK و CMake خود Flutter استفاده می‌کند؛ فلگ ۱۶KB page size هم تنظیم شده است.
- iOS/macOS از طریق Podspec و فایل forwarder همان `src/real_estate.c` را کامپایل می‌کنند.
- Windows با MSVC و `/utf-8` build می‌شود تا برچسب‌های فارسی سالم بمانند.
- Bundle ID و Application ID برابر `com.realestate.valuator` است.

## بسته‌بندی و نصب خروجی‌ها

یک فرمان برای همه پلتفرم‌ها:

```bash
./package.sh all        # هر چیزی که میزبان فعلی بتواند بسازد
./package.sh linux      # Linux
./package.sh android    # Android
./package.sh windows    # فقط روی ویندوز
./package.sh ios        # فقط روی macOS
./package.sh clean      # حذف dist/ و خروجی‌های موقت
./package.sh icons      # ساخت دوباره آیکون‌ها
```

روی ویندوز:

```powershell
.\package.ps1 windows
.\package.ps1 android
.\package.ps1 all
```

| پلتفرم | خروجی در `dist/` | ساخت روی |
| --- | --- | --- |
| Linux | `real-estate-valuator-<ver>-linux-x64.tar.gz` | Linux |
| Android | `real-estate-valuator-<ver>-universal.apk` | Linux/Windows/macOS + Android SDK |
| Windows | `PropertyValuer-<ver>-setup.exe` و `real-estate-valuator-<ver>-windows-x64.zip` | Windows (Inno Setup 6) |
| iOS | `real-estate-valuator-<ver>.ipa` | macOS + Xcode |

### Linux (`.tar.gz`)

```bash
make package-linux
tar -xzf dist/real-estate-valuator-1.0.0-linux-x64.tar.gz
cd real-estate-valuator-1.0.0-linux-x64
./install.sh              # ~/.local، میان‌بر منو و فرمان real-estate-valuator
sudo ./install.sh --system
./install.sh --prefix /opt/valuator
./uninstall.sh            # حذف کامل
```

بسته شامل کل bundle فلاتر، مدل، آیکون، `install.sh`، `uninstall.sh` و راهنمای فارسی/انگلیسی است.

### Android (APK یونیورسال)

```bash
make package-android
./packaging/android/install.sh                      # آخرین APK در dist/
./packaging/android/install.sh --device emulator-5554
./packaging/android/install.sh --uninstall
```

APK شامل `arm64-v8a`، `armeabi-v7a` و `x86_64` است. برای انتشار در Google Play/Myket باید امضای release را در `flutter/real_estate_ffi/example/android/app/build.gradle.kts` تنظیم کنی؛ نسخه فعلی با کلید debug امضا می‌شود تا نصب مستقیم کار کند.

### Windows (`.exe` و پرتابل)

```powershell
.\package.ps1 windows
# یا
.\packaging\windows\build.ps1
.\packaging\windows\build.ps1 -PortableOnly
```

- `dist\PropertyValuer-<ver>-setup.exe` — نصب‌کننده Inno Setup با میان‌بر Start Menu/Desktop و uninstaller.
- `dist\real-estate-valuator-<ver>-windows-x64.zip` — نسخه پرتابل.
- اگر Inno Setup نصب نبود: `winget install JRSoftware.InnoSetup` و دوباره اجرا کن.

### iOS (`.ipa`)

```bash
# روی macOS
EXPORT_METHOD=ad-hoc ./package.sh ios       # ad-hoc | development | app-store | enterprise
./packaging/ios/install.sh --list
./packaging/ios/install.sh                  # با ideviceinstaller یا devicectl
```

ساخت IPA به macOS، Xcode و Team/Provisioning تنظیم‌شده در Xcode نیاز دارد. توزیع رسمی از طریق App Store Connect/TestFlight انجام می‌شود.

> ساخت بسته ویندوز در این مخزن فقط روی ویندوز و ساخت IPA فقط روی macOS تست می‌شود؛ اسکریپت‌ها برای همان میزبان نوشته شده‌اند. روی لینوکس `package.sh all` بسته‌های Linux و Android را می‌سازد و برای دو مورد دیگر راهنمای میزبان را چاپ می‌کند.

## نکات مدل‌سازی

- هدف `price_value` است؛ آگهی‌های اجاره (بدون قیمت فروش) خودکار حذف می‌شوند.
- به دلیل چولگی شدید قیمت، رگرسیون روی `log1p(price)` آموزش می‌بیند و با `expm1` برمی‌گردد (`LOG_TARGET` در `config.py`).
- دسته‌ای‌ها با `TargetEncoder` کدگذاری می‌شوند؛ چون داخل `Pipeline` است، در اعتبارسنجی متقابل نشتی ندارد.
- `price_per_meter` فقط برای EDA است و در ویژگی‌های مدل نیست.
- ستون‌های متنی `title` و `description` برای کاهش حجم ذخیره نمی‌شوند؛ مدل هم از آن‌ها استفاده نمی‌کند.
- آموزش روی ۵۵۸ هزار ردیف حدود ۲ دقیقه با ۱۶ هسته CPU طول می‌کشد؛ مدل نهایی حدود ۸۳۰ هزار گره و ۲۸۰۰ درخت دارد.
- `make clean-flutter` پوشه‌های build فلاتر را پاک می‌کند. سقف ۵۰۰ مگابایتی پروژه (با `.venv`) حفظ می‌شود؛ `.venv` و وابستگی‌های نصب‌شده هرگز حذف نمی‌شوند.
