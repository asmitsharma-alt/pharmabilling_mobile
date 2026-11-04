import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Indian Pharmacy GST Calculation Tests', () {
    test('12% GST calculation with 50/50 CGST and SGST split', () {
      const double qty = 2.0;
      const double rate = 32.0; // Dolo 650
      const double discountPercent = 0.0;
      const double gstRate = 12.0;

      final double subtotal = qty * rate;
      final double discountAmt = (subtotal * discountPercent) / 100.0;
      final double taxable = subtotal - discountAmt;

      final double cgst = (taxable * (gstRate / 2.0)) / 100.0;
      final double sgst = (taxable * (gstRate / 2.0)) / 100.0;
      final double total = taxable + cgst + sgst;

      expect(subtotal, 64.0);
      expect(taxable, 64.0);
      expect(cgst, 3.84);
      expect(sgst, 3.84);
      expect(total, 71.68);
    });

    test('Loose tablet pro-rata pricing (3 tablets from a 10-tablet strip)', () {
      const double stripRate = 100.0;
      const int packSize = 10;
      const int looseTabs = 3;

      final double tabPrice = stripRate / packSize;
      final double looseTotal = looseTabs * tabPrice;

      expect(tabPrice, 10.0);
      expect(looseTotal, 30.0);
    });

    test('Grand total round-off to nearest Rupee', () {
      const double rawTotal = 71.68;
      final double netTotal = rawTotal.roundToDouble();
      final double roundOff = double.parse((netTotal - rawTotal).toStringAsFixed(2));

      expect(netTotal, 72.0);
      expect(roundOff, 0.32);
    });
  });
}
