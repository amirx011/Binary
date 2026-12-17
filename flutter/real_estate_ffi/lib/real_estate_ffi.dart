import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

import 'src/bindings.dart';

/// Output language for class labels and numbers.
enum RealEstateLanguage { fa, en }

/// One price range returned by the classifier.
class PriceRange {
  const PriceRange({
    required this.classId,
    required this.label,
    required this.labelFa,
    required this.labelEn,
    required this.probability,
  });

  final int classId;
  final String label;
  final String labelFa;
  final String labelEn;
  final double probability;

  factory PriceRange.fromJson(Map<String, dynamic> json) => PriceRange(
    classId: json['class_id'] as int,
    label: json['label'] as String,
    labelFa: json['label_fa'] as String,
    labelEn: json['label_en'] as String,
    probability: (json['probability'] as num).toDouble(),
  );
}

/// Prediction for one property.
class RealEstatePrediction {
  const RealEstatePrediction({
    required this.classId,
    required this.label,
    required this.labelFa,
    required this.labelEn,
    required this.probability,
    required this.estimatedPrice,
    required this.typicalLow,
    required this.typicalHigh,
    required this.currency,
    required this.language,
    required this.ranges,
  });

  final int classId;
  final String label;
  final String labelFa;
  final String labelEn;
  final double probability;
  final double estimatedPrice;

  /// Central 60% band of listings inside the predicted range. Shorter than the
  /// full class window and purely descriptive: the probability above still
  /// refers to the whole class, not to this band.
  final double typicalLow;
  final double typicalHigh;
  final String currency;
  final String language;
  final List<PriceRange> ranges;

  factory RealEstatePrediction.fromJson(Map<String, dynamic> json) {
    final ranges = (json['probabilities'] as List<dynamic>)
        .map((item) => PriceRange.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    return RealEstatePrediction(
      classId: json['class_id'] as int,
      label: json['label'] as String,
      labelFa: json['label_fa'] as String,
      labelEn: json['label_en'] as String,
      probability: (json['probability'] as num).toDouble(),
      estimatedPrice:
          (json['estimated_price'] as num?)?.toDouble() ?? double.nan,
      typicalLow: (json['typical_low'] as num?)?.toDouble() ?? double.nan,
      typicalHigh: (json['typical_high'] as num?)?.toDouble() ?? double.nan,
      currency: json['currency'] as String? ?? 'IRT',
      language: json['lang'] as String? ?? 'fa',
      ranges: ranges,
    );
  }
}

/// Error raised by the native FFI layer.
class RealEstateException implements Exception {
  RealEstateException(this.message);

  final String message;

  @override
  String toString() => 'RealEstateException: $message';
}

/// Thread-safe-ish wrapper around one native model instance.
///
/// The native model is immutable after loading, so predictions can be called
/// from multiple isolates as long as each isolate has its own [RealEstateModel]
/// or shares the native pointer carefully (the model owns no mutable state).
class RealEstateModel {
  RealEstateModel._(this._bindings, this._model);

  final RealEstateBindings _bindings;
  Pointer<Void> _model;
  bool _disposed = false;

  static const String defaultAsset =
      'packages/real_estate_ffi/assets/classifier.bin';
  static const int unknownInt = -1;
  static const int unknownFloor = -2147483648;

  /// Load the model from a filesystem path.
  factory RealEstateModel.fromFile(String path) {
    final bindings = _loadBindings();
    final error = calloc<Uint8>(1024);
    final pathNative = path.toNativeUtf8();
    try {
      final model = bindings.modelLoad(pathNative, error.cast<Utf8>(), 1024);
      if (model == nullptr) {
        throw RealEstateException(_readError(error.cast<Utf8>()));
      }
      return RealEstateModel._(bindings, model);
    } finally {
      calloc.free(pathNative);
      calloc.free(error);
    }
  }

  /// Load the model from raw bytes (e.g. a Flutter asset).
  factory RealEstateModel.fromBytes(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'must not be empty');
    }
    final bindings = _loadBindings();
    final error = calloc<Uint8>(1024);
    final data = calloc<Uint8>(bytes.length);
    try {
      data.asTypedList(bytes.length).setAll(0, bytes);
      final model = bindings.modelLoadFromMemory(
        data.cast<Void>(),
        bytes.length,
        error.cast<Utf8>(),
        1024,
      );
      if (model == nullptr) {
        throw RealEstateException(_readError(error.cast<Utf8>()));
      }
      return RealEstateModel._(bindings, model);
    } finally {
      calloc.free(data);
      calloc.free(error);
    }
  }

  /// Load the bundled model asset.
  static Future<RealEstateModel> fromAsset([
    String assetPath = defaultAsset,
  ]) async {
    final data = await rootBundle.load(assetPath);
    return RealEstateModel.fromBytes(data.buffer.asUint8List());
  }

  /// Native library version string.
  static String get nativeVersion {
    final bindings = _loadBindings();
    final pointer = bindings.version();
    return pointer.toDartString();
  }

  RealEstatePrediction predict({
    required String city,
    required double buildingSize,
    String? neighborhood,
    String? property,
    double? landSize,
    int rooms = unknownInt,
    int constructionYear = 0,
    int floor = unknownFloor,
    int totalFloors = unknownInt,
    int unitPerFloor = unknownInt,
    int elevator = unknownInt,
    int parking = unknownInt,
    int warehouse = unknownInt,
    int balcony = unknownInt,
    int rebuilt = unknownInt,
    int pool = unknownInt,
    int businessDeed = unknownInt,
    RealEstateLanguage language = RealEstateLanguage.fa,
  }) {
    if (_disposed) {
      throw StateError('RealEstateModel has been disposed.');
    }
    if (buildingSize <= 0 || !buildingSize.isFinite) {
      throw ArgumentError.value(
        buildingSize,
        'buildingSize',
        'must be a positive number',
      );
    }

    final cityNative = city.toNativeUtf8();
    final neighborhoodNative =
        neighborhood?.toNativeUtf8() ?? nullptr.cast<Utf8>();
    final propertyNative = property?.toNativeUtf8() ?? nullptr.cast<Utf8>();
    final error = calloc<Uint8>(1024);
    final outJson = calloc<Pointer<Utf8>>();
    try {
      final status = _bindings.predictFull(
        _model,
        cityNative,
        neighborhoodNative,
        propertyNative,
        buildingSize,
        landSize ?? double.nan,
        rooms,
        constructionYear,
        floor,
        totalFloors,
        unitPerFloor,
        elevator,
        parking,
        warehouse,
        balcony,
        rebuilt,
        pool,
        businessDeed,
        language == RealEstateLanguage.en ? 1 : 0,
        outJson,
        error.cast<Utf8>(),
        1024,
      );
      if (status != 0) {
        throw RealEstateException(_readError(error.cast<Utf8>()));
      }
      final pointer = outJson.value;
      if (pointer == nullptr) {
        throw RealEstateException('native layer returned an empty response');
      }
      try {
        final jsonText = pointer.toDartString();
        final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
        return RealEstatePrediction.fromJson(decoded);
      } finally {
        _bindings.freeString(pointer);
      }
    } finally {
      calloc.free(cityNative);
      if (neighborhoodNative != nullptr) {
        calloc.free(neighborhoodNative);
      }
      if (propertyNative != nullptr) {
        calloc.free(propertyNative);
      }
      calloc.free(error);
      calloc.free(outJson);
    }
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _bindings.modelFree(_model);
    _model = nullptr;
  }
}

const String _libName = 'real_estate_ffi';

DynamicLibrary _openLibrary() {
  if (Platform.isIOS || Platform.isMacOS) {
    // CocoaPods normally links the plugin statically, so the symbols may live
    // in the process rather than in a separate framework.
    try {
      return DynamicLibrary.open('$_libName.framework/$_libName');
    } catch (_) {
      return DynamicLibrary.process();
    }
  }
  if (Platform.isAndroid || Platform.isLinux) {
    return DynamicLibrary.open('lib$_libName.so');
  }
  if (Platform.isWindows) {
    return DynamicLibrary.open('$_libName.dll');
  }
  throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
}

RealEstateBindings? _cachedBindings;

RealEstateBindings _loadBindings() {
  return _cachedBindings ??= RealEstateBindings(_openLibrary());
}

String _readError(Pointer<Utf8> error) {
  if (error == nullptr) {
    return 'unknown native error';
  }
  final message = error.toDartString();
  return message.isEmpty ? 'unknown native error' : message;
}
