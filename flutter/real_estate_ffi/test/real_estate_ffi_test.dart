import 'package:flutter_test/flutter_test.dart';
import 'package:real_estate_ffi/real_estate_ffi.dart';

void main() {
  test('loads the native model and predicts in both languages', () {
    final model = RealEstateModel.fromFile('assets/classifier.bin');
    addTearDown(model.dispose);

    final fa = model.predict(
      city: 'تهران',
      buildingSize: 100,
      rooms: 2,
      constructionYear: 1395,
      floor: 3,
      elevator: 1,
      parking: 1,
      warehouse: 0,
    );
    final en = model.predict(
      city: 'Tehran',
      buildingSize: 100,
      rooms: 2,
      constructionYear: 1395,
      floor: 3,
      elevator: 1,
      parking: 1,
      warehouse: 0,
      language: RealEstateLanguage.en,
    );

    expect(fa.classId, 3);
    expect(fa.probability, closeTo(0.410833, 1e-4));
    expect(fa.labelFa, contains('بیشتر از'));
    expect(en.labelEn, startsWith('Over'));
    expect(en.estimatedPrice, closeTo(6422348614.58, 1));
    expect(fa.ranges.length, 4);
    expect(fa.currency, 'IRT');
    // v4: the central 60% band of listings in the predicted bracket.
    expect(fa.typicalLow, greaterThan(0));
    expect(fa.typicalHigh, greaterThan(fa.typicalLow));

  });

  test('uses every optional field without changing the API', () {
    final model = RealEstateModel.fromFile('assets/classifier.bin');
    addTearDown(model.dispose);

    final villa = model.predict(
      city: 'کیاشهر',
      property: 'villa',
      buildingSize: 120,
      landSize: 300,
      rooms: 3,
      constructionYear: 1390,
      floor: 2,
      totalFloors: 3,
      unitPerFloor: 2,
      elevator: 1,
      parking: 1,
      warehouse: 1,
      balcony: 1,
      rebuilt: 0,
      pool: 1,
      businessDeed: RealEstateModel.unknownInt,
    );

    expect(villa.ranges.length, 4);
    expect(villa.probability, greaterThan(0));
    expect(villa.estimatedPrice, greaterThan(0));
  });

  test('rejects an invalid building size', () {
    final model = RealEstateModel.fromFile('assets/classifier.bin');
    addTearDown(model.dispose);

    expect(
      () => model.predict(city: 'tehran', buildingSize: 0),
      throwsArgumentError,
    );
  });
}
