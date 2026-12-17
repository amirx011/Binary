# real_estate_ffi

Flutter FFI plugin for the Iranian real-estate price-range classifier. The
native model is a self-contained XGBoost export; the plugin does not need
Python, pandas, or XGBoost at runtime.

Supported platforms: **Android, iOS, Linux, macOS, Windows**.

## What is inside

- `src/real_estate.c` / `src/real_estate.h` — the portable C inference layer.
- `assets/classifier.bin` — the exported model (Persian + English labels).
- `lib/real_estate_ffi.dart` — high-level Dart API.
- `lib/src/bindings.dart` — `dart:ffi` bindings.
- `example/` — the bilingual two-panel app: property details on one side,
  predicted range and probability distribution on the other.

The C source and model are copied from the Python project:

```bash
# From the repository root
make ffi-export
make flutter-sync
```

`make flutter-sync` updates `src/real_estate.c`, `src/real_estate.h`, and
`assets/classifier.bin` after retraining.

## Usage

Add the package to your app:

```yaml
dependencies:
  real_estate_ffi:
    path: ../real_estate_ffi
```

Load the bundled model and predict:

```dart
import 'package:real_estate_ffi/real_estate_ffi.dart';

final model = await RealEstateModel.fromAsset();
try {
  final result = model.predict(
    city: 'تهران',          // Persian, English, or slug
    buildingSize: 120,
    landSize: 300,          // optional; useful for villas and plots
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
  print(result.labelFa);         // بیشتر از 6.0 میلیارد تومان
  print(result.probability);     // 0.5821...
  print(result.estimatedPrice);  // 7661812510.43
} finally {
  model.dispose();
}
```

Other loading options:

```dart
// From a file path.
final model = RealEstateModel.fromFile('/path/to/classifier.bin');

// From bytes (e.g. downloaded model).
final model = RealEstateModel.fromBytes(bytes);
```

The native model is immutable after loading. Each `RealEstateModel` owns a
native handle, so dispose it when the screen/feature is finished.

## API notes

- `city`: Persian name (`تهران`), English name (`Tehran`), or Divar-style slug
  (`tehran`).
- `neighborhood`: optional; Persian aliases for common Tehran neighborhoods are
  included.
- `property`: `apartment`, `villa`, `house`, `plot`, `shop`, `office`, `presell`,
  or a `cat3` slug such as `apartment-sell`.
- `rooms`, `constructionYear`, `floor`, `totalFloors`, `unitPerFloor`: use the
  `unknownInt` / `unknownFloor` constants (or `0` for an unknown Jalali year)
  when the user does not know.
- `landSize`: optional, in m²; leave `null` when unknown.
- `elevator`, `parking`, `warehouse`, `balcony`, `rebuilt`, `pool`,
  `businessDeed`: `1` yes, `0` no, `-1` (`unknownInt`) unknown.
- The model was trained on every sale category (apartments, villas, plots,
  shops, offices, industrial, presale), so the same API covers all of them.
- Output is a **price range** plus an estimated price derived from the class
  medians. It is not an exact appraisal.

## Building

The Flutter tool builds the C source automatically for each platform.

```bash
# Linux
cd example
flutter build linux

# Windows
flutter build windows

# Android (requires Android SDK + NDK)
flutter build apk --release

# iOS / macOS (run on macOS with Xcode)
flutter build ipa --release
flutter build macos
```

Installable packages for Linux, Android, Windows, and iOS are produced by the
repository's `package.sh` / `package.ps1` scripts (see `packaging/README.md`).

Standalone C library (useful for debugging):

```bash
cmake -S ../../ffi -B ../../ffi/build -DCMAKE_BUILD_TYPE=Release
cmake --build ../../ffi/build
../../ffi/build/real_estate_predict ../../models/classifier.bin تهران 100 fa
```

## Testing

The Dart test needs the compiled Linux plugin library:

```bash
cd example
flutter build linux --debug
cd ..
LD_LIBRARY_PATH="$PWD/example/build/linux/x64/debug/bundle/lib" \
  flutter test test/real_estate_ffi_test.dart
```

From the repository root the same steps are wrapped:

```bash
make flutter-test   # sync C/model, analyze, build Linux, run Dart tests
make flutter-run    # launch the example app on Linux
```

On Windows/macOS/iOS/Android, run the example app instead; the test only
covers the host library loading path.
