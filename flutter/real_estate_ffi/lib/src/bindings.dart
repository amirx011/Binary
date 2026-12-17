import 'dart:ffi';

import 'package:ffi/ffi.dart';

typedef ReModelLoadNative = Pointer<Void> Function(
  Pointer<Utf8> path,
  Pointer<Utf8> error,
  IntPtr errorSize,
);
typedef ReModelLoadDart = Pointer<Void> Function(
  Pointer<Utf8> path,
  Pointer<Utf8> error,
  int errorSize,
);

typedef ReModelLoadFromMemoryNative = Pointer<Void> Function(
  Pointer<Void> data,
  IntPtr size,
  Pointer<Utf8> error,
  IntPtr errorSize,
);
typedef ReModelLoadFromMemoryDart = Pointer<Void> Function(
  Pointer<Void> data,
  int size,
  Pointer<Utf8> error,
  int errorSize,
);

typedef ReModelFreeNative = Void Function(Pointer<Void> model);
typedef ReModelFreeDart = void Function(Pointer<Void> model);

typedef RePredictSimpleNative = Int32 Function(
  Pointer<Void> model,
  Pointer<Utf8> city,
  Pointer<Utf8> neighborhood,
  Pointer<Utf8> property,
  Double buildingSize,
  Int32 rooms,
  Int32 constructionYear,
  Int32 floor,
  Int32 elevator,
  Int32 parking,
  Int32 warehouse,
  Int32 lang,
  Pointer<Pointer<Utf8>> outJson,
  Pointer<Utf8> error,
  IntPtr errorSize,
);
typedef RePredictSimpleDart = int Function(
  Pointer<Void> model,
  Pointer<Utf8> city,
  Pointer<Utf8> neighborhood,
  Pointer<Utf8> property,
  double buildingSize,
  int rooms,
  int constructionYear,
  int floor,
  int elevator,
  int parking,
  int warehouse,
  int lang,
  Pointer<Pointer<Utf8>> outJson,
  Pointer<Utf8> error,
  int errorSize,
);

typedef RePredictFullNative = Int32 Function(
  Pointer<Void> model,
  Pointer<Utf8> city,
  Pointer<Utf8> neighborhood,
  Pointer<Utf8> property,
  Double buildingSize,
  Double landSize,
  Int32 rooms,
  Int32 constructionYear,
  Int32 floor,
  Int32 totalFloors,
  Int32 unitPerFloor,
  Int32 elevator,
  Int32 parking,
  Int32 warehouse,
  Int32 balcony,
  Int32 rebuilt,
  Int32 pool,
  Int32 businessDeed,
  Int32 lang,
  Pointer<Pointer<Utf8>> outJson,
  Pointer<Utf8> error,
  IntPtr errorSize,
);
typedef RePredictFullDart = int Function(
  Pointer<Void> model,
  Pointer<Utf8> city,
  Pointer<Utf8> neighborhood,
  Pointer<Utf8> property,
  double buildingSize,
  double landSize,
  int rooms,
  int constructionYear,
  int floor,
  int totalFloors,
  int unitPerFloor,
  int elevator,
  int parking,
  int warehouse,
  int balcony,
  int rebuilt,
  int pool,
  int businessDeed,
  int lang,
  Pointer<Pointer<Utf8>> outJson,
  Pointer<Utf8> error,
  int errorSize,
);

typedef ReFreeStringNative = Void Function(Pointer<Utf8> text);
typedef ReFreeStringDart = void Function(Pointer<Utf8> text);

typedef ReVersionNative = Pointer<Utf8> Function();
typedef ReVersionDart = Pointer<Utf8> Function();

/// Low-level bindings for `libreal_estate_ffi`.
class RealEstateBindings {
  RealEstateBindings(DynamicLibrary library)
    : modelLoad = library.lookupFunction<ReModelLoadNative, ReModelLoadDart>(
        're_model_load',
      ),
      modelLoadFromMemory = library
          .lookupFunction<
            ReModelLoadFromMemoryNative,
            ReModelLoadFromMemoryDart
          >('re_model_load_from_memory'),
      modelFree = library.lookupFunction<ReModelFreeNative, ReModelFreeDart>(
        're_model_free',
      ),
      predictSimple = library
          .lookupFunction<RePredictSimpleNative, RePredictSimpleDart>(
            're_predict_simple',
          ),
      predictFull = library
          .lookupFunction<RePredictFullNative, RePredictFullDart>(
            're_predict_full',
          ),
      freeString = library.lookupFunction<ReFreeStringNative, ReFreeStringDart>(
        're_free_string',
      ),
      version = library.lookupFunction<ReVersionNative, ReVersionDart>(
        're_version',
      );

  final ReModelLoadDart modelLoad;
  final ReModelLoadFromMemoryDart modelLoadFromMemory;
  final ReModelFreeDart modelFree;
  final RePredictSimpleDart predictSimple;
  final RePredictFullDart predictFull;
  final ReFreeStringDart freeString;
  final ReVersionDart version;
}
