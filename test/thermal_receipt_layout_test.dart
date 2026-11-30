import 'package:flutter_test/flutter_test.dart';
import 'package:pharmabilling_mobile/data/models/settings.dart';
import 'package:pharmabilling_mobile/data/services/thermal_printer_service.dart';
import 'package:pharmabilling_mobile/data/services/thermal_receipt_layout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Logo header omits duplicate shop name', () {
    final layout = ThermalReceiptLayout.build(
      ThermalPrinterService.sampleInvoice(),
      PharmacySettings(storeName: 'Unique Shop Name', address: 'Market Street'),
      is58mm: true,
      showStoreName: false,
    );
    expect(
      layout.body.any((line) => line.text.contains('UNIQUE SHOP NAME')),
      isFalse,
    );
    expect(
      layout.body.any((line) => line.text.contains('Market Street')),
      isTrue,
    );
  });
  for (final is58mm in [true, false]) {
    test(
      'Receipt fits ${is58mm ? 32 : 48} columns and retains financial details',
      () {
        final layout = ThermalReceiptLayout.build(
          ThermalPrinterService.sampleInvoice(),
          PharmacySettings(
            storeName: 'A Pharmacy With A Very Long Store Name For Wrapping',
          ),
          is58mm: is58mm,
        );
        expect(
          [
            ...layout.body,
            ...layout.footer,
          ].every((line) => line.text.length <= (is58mm ? 32 : 48)),
          isTrue,
        );
        final text = layout.body.map((line) => line.text).join('\n');
        expect(text, contains('Bill: TEST-001'));
        expect(text, contains('Batch: DEMO01'));
        expect(text, contains('Exp: 2028-12'));
        expect(text, contains('112.00'));
        expect(text, contains('56.00'));
        expect(text, contains('168.00'));
        expect(
          layout.body.where(
            (line) => line.tall && line.text.contains('168.00'),
          ),
          hasLength(1),
        );
      },
    );
    test(
      'ESC/POS receipt generation works for ${is58mm ? 58 : 80}mm',
      () async {
        final bytes = await ThermalPrinterService.generateReceiptBytes(
          ThermalPrinterService.sampleInvoice(),
          PharmacySettings(),
          is58mm: is58mm,
          testReceipt: true,
        );
        expect(bytes.take(2), [0x1b, 0x40]);
        expect(
          String.fromCharCodes(bytes),
          contains('TEST PRINT - DO NOT PAY'),
        );
        final rasters = <(int, int)>[];
        for (var i = 0; i + 7 < bytes.length; i++) {
          if (bytes[i] != 0x1d ||
              bytes[i + 1] != 0x76 ||
              bytes[i + 2] != 0x30) {
            continue;
          }
          final rowBytes = bytes[i + 4] | (bytes[i + 5] << 8);
          final height = bytes[i + 6] | (bytes[i + 7] << 8);
          rasters.add((rowBytes * 8, height));
          i += 7 + rowBytes * height;
        }
        expect(rasters, hasLength(2));
        final (logoWidth, logoHeight) = rasters.first;
        expect(logoWidth / logoHeight, closeTo(2000 / 666, 0.03));
        expect(logoWidth, lessThan(is58mm ? 384 : 576));
        final (qrWidth, qrHeight) = rasters.last;
        expect(qrWidth, qrHeight);
        expect(qrWidth, greaterThan(is58mm ? 240 : 320));
        expect(qrWidth, lessThanOrEqualTo(is58mm ? 336 : 480));
      },
    );
  }
  test('Long unbroken batch identifiers wrap without losing characters', () {
    final input = 'B' * 95;
    final lines = ThermalReceiptLayout.wrap(input, 32);
    expect(lines.every((line) => line.length <= 32), isTrue);
    expect(lines.join(), input);
    expect(
      ThermalReceiptLayout.wrap('Bad\x1b@name', 32).join(),
      isNot(contains('\x1b')),
    );
  });
}
