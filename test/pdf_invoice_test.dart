import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmabilling_mobile/data/models/invoice.dart';
import 'package:pharmabilling_mobile/data/models/settings.dart';
import 'package:pharmabilling_mobile/data/services/pdf_invoice_service.dart';

void main() {
  test(
    'a large invoice generates multiple PDF pages without overflow',
    () async {
      final items = List.generate(
        100,
        (index) => InvoiceItem(
          medicineId: index + 1,
          medicineName: 'Medicine number $index',
          batchNo: 'B$index',
          expiryDate: '2099-12',
          quantity: 1,
          mrp: 120,
          rate: 100,
          taxableValue: 100,
          gstRate: 12,
          cgstAmount: 6,
          sgstAmount: 6,
          total: 112,
        ),
      );
      final invoice = Invoice(
        invoiceNo: 'INV-TEST',
        invoiceDate: '2026-11-14',
        subtotal: 10000,
        taxableAmount: 10000,
        cgstAmount: 600,
        sgstAmount: 600,
        netTotal: 11200,
        items: items,
      );
      final bytes = await PdfInvoiceService.buildInvoicePdf(
        invoice,
        PharmacySettings(),
      );
      final content = latin1.decode(bytes);
      expect(content.startsWith('%PDF-'), isTrue);
      expect(
        RegExp(r'/Type\s*/Page\b').allMatches(content).length,
        greaterThan(1),
      );
    },
  );
}
