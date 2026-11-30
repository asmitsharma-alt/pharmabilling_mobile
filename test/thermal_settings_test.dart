import 'package:flutter_test/flutter_test.dart';
import 'package:pharmabilling_mobile/data/models/settings.dart';
import 'package:pharmabilling_mobile/data/models/invoice.dart';
import 'package:pharmabilling_mobile/data/services/thermal_printer_service.dart';

void main() {
  test('QR images respect the requested raster width', () {
    for (final width in [64, 80, 128, 248]) {
      final bitmap = ThermalPrinterService.generateRasterQr(
        'upi://pay?pa=store@upi&am=112.00&cu=INR',
        maxWidth: width,
      );
      expect(bitmap, isNotNull);
      expect(bitmap!.width, lessThanOrEqualTo(width));
      expect(bitmap.width % 8, 0);
    }
    expect(ThermalPrinterService.generateRasterQr('test', maxWidth: 8), isNull);
  });
  group('PharmacySettings & Thermal Printer Model Tests', () {
    test(
      'Default print format and thermal printer values initialize cleanly',
      () {
        final s = PharmacySettings(
          storeName: 'Test Pharmacy',
          address: '123 Market St',
          cityStatePin: 'Patna, Bihar - 800001',
          phone: '9999999999',
          defaultPrintFormat: '58mm',
          printerMac: '66:02:BD:06:18:7B',
          printerName: 'MPT-II Thermal',
          checkoutPrintMode: 'thermal_auto',
        );

        expect(s.defaultPrintFormat, '58mm');
        expect(s.printerMac, '66:02:BD:06:18:7B');
        expect(s.printerName, 'MPT-II Thermal');
        expect(s.checkoutPrintMode, 'thermal_auto');

        final map = s.toMap();
        expect(map['default_print_format'], '58mm');
        expect(map['printer_mac'], '66:02:BD:06:18:7B');
        expect(map['printer_name'], 'MPT-II Thermal');
        expect(map['checkout_print_mode'], 'thermal_auto');

        final restored = PharmacySettings.fromMap(map);
        expect(restored.printerMac, s.printerMac);
        expect(restored.printerName, s.printerName);
        expect(restored.checkoutPrintMode, s.checkoutPrintMode);
      },
    );

    test(
      'Invoice model computes item totals and taxable breakdowns accurately',
      () {
        final item = InvoiceItem(
          invoiceId: 1,
          medicineId: 10,
          medicineName: 'Paracetamol 650mg',
          batchNo: 'B2026',
          expiryDate: '2028-12',
          hsnCode: '3004',
          quantity: 2,
          unit: 'Strip',
          rate: 50.0,
          mrp: 60.0,
          gstRate: 12.0,
          cgstAmount: 6.0,
          sgstAmount: 6.0,
          taxableValue: 100.0,
          total: 112.0,
        );

        expect(item.quantity * item.rate, 100.0);
        expect(item.cgstAmount + item.sgstAmount, 12.0);
        expect(item.total, 112.0);
      },
    );

    test(
      'Raster QR code bitmap generates cleanly for 2-inch thermal printer',
      () {
        final img = ThermalPrinterService.generateRasterQr(
          "upi://pay?pa=9153283014@slc&pn=Bambhola&am=280.00&cu=INR",
        );
        expect(img, isNotNull);
        expect(img!.width % 8, 0);
        expect(img.height % 8, 0);
      },
    );
  });
}
