import 'package:flutter_test/flutter_test.dart';
import 'package:pharmabilling_mobile/data/models/medicine_scan_profile.dart';

void main() {
  test('pack text keeps strengths and matches whole words', () {
    final catalog = [
      MedicineScanCandidate(id: 1, name: 'Brand 50 mg', genericName: ''),
      MedicineScanCandidate(id: 2, name: 'Brand 500 mg', genericName: ''),
      MedicineScanCandidate(id: 3, name: 'Brand 0.5 mg', genericName: ''),
      MedicineScanCandidate(id: 4, name: 'Brand 5 mg', genericName: ''),
    ];
    final matcher = MedicinePackageMatcher(catalog);
    expect(matcher.match(['BRAND-500MG tablets']).map((m) => m.id), [2]);
    expect(matcher.match(['BRAND 0.5mg']).map((m) => m.id), [3]);
    expect(matcher.match(['OTHERBRAND 500 mg']), isEmpty);
    expect(matcher.match(['BRAND\n500 MG']).map((m) => m.id), [2]);
  });

  test('OCR preserves ambiguous matches for explicit confirmation', () {
    final catalog = [
      MedicineScanCandidate(
        id: 1,
        name: 'Example tablets',
        genericName: '',
        packageText: 'Example 10mg',
      ),
      MedicineScanCandidate(
        id: 2,
        name: 'Example blister',
        genericName: '',
        packageText: 'Example 10mg',
      ),
    ];
    expect(
      MedicinePackageMatcher(
        catalog,
      ).match(['EXAMPLE 10 MG', 'Example Tablets']).map((m) => m.id),
      [1, 2],
    );
  });

  test(
    'barcode keys normalize GTIN and leave other payloads as opaque text',
    () {
      expect(medicineBarcodeKey('4006381333931'), 'gtin:04006381333931');
      expect(
        medicineBarcodeKey(']d2010400638133393110B2'),
        'gtin:04006381333931',
      );
      expect(
        medicineBarcodeKey('https://example.test/check'),
        'raw:https://example.test/check',
      );
      expect(medicineBarcodeKey('a' * 513), isNull);
    },
  );
}
