import '../models/invoice.dart';
import '../models/settings.dart';

class ReceiptLine {
  final String text;
  final bool bold;
  final bool centered;
  final bool tall;

  const ReceiptLine(
    this.text, {
    this.bold = false,
    this.centered = false,
    this.tall = false,
  });
}

/// Monospaced, full-width rows: 32 characters on 58mm, 48 on 80mm.
/// Kept independent of Bluetooth so previews and tests use the printed layout.
class ThermalReceiptLayout {
  final List<ReceiptLine> body;
  final List<ReceiptLine> footer;

  ThermalReceiptLayout._(this.body, this.footer);

  factory ThermalReceiptLayout.build(
    Invoice invoice,
    PharmacySettings settings, {
    required bool is58mm,
    bool testReceipt = false,
    bool showStoreName = true,
  }) {
    final width = is58mm ? 32 : 48;
    final body = <ReceiptLine>[];
    final footer = <ReceiptLine>[];
    String money(double value) => value.toStringAsFixed(2);
    String quantity(double value) => value == value.truncateToDouble()
        ? value.toInt().toString()
        : value.toString();
    void add(
      String value, {
      bool bold = false,
      bool centered = false,
      bool tall = false,
    }) {
      for (final text in wrap(value, width)) {
        body.add(ReceiptLine(text, bold: bold, centered: centered, tall: tall));
      }
    }

    void pair(
      String label,
      String value, {
      bool bold = false,
      bool tall = false,
    }) {
      if (label.length + value.length + 1 > width) {
        add(label, bold: bold);
        add(value.padLeft(width), bold: bold, tall: tall);
      } else {
        add(
          '$label${' ' * (width - label.length - value.length)}$value',
          bold: bold,
          tall: tall,
        );
      }
    }

    final rule = '-' * width;
    if (showStoreName) {
      add(
        settings.storeName.toUpperCase(),
        bold: true,
        centered: true,
        tall: true,
      );
    }
    for (final field in [settings.address, settings.cityStatePin]) {
      if (field.trim().isNotEmpty) add(field, centered: true);
    }
    if (settings.phone.trim().isNotEmpty) {
      add('Ph: ${settings.phone}', centered: true);
    }
    if (settings.gstin.trim().isNotEmpty) {
      add('GSTIN: ${settings.gstin}', centered: true);
    }
    if (settings.dlNo20b.trim().isNotEmpty) {
      add('DL 20: ${settings.dlNo20b}', centered: true);
    }
    if (settings.dlNo21b.trim().isNotEmpty) {
      add('DL 21: ${settings.dlNo21b}', centered: true);
    }
    add(rule);
    add(
      testReceipt ? 'TEST PRINT - DO NOT PAY' : 'TAX INVOICE / CASH MEMO',
      bold: true,
      centered: true,
    );
    add(rule);
    add('Bill: ${invoice.invoiceNo}', bold: true);
    final date = DateTime.tryParse(invoice.invoiceDate);
    add(
      date == null
          ? 'Date: ${invoice.invoiceDate}'
          : 'Date: ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}  ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
    );
    add(
      'Patient: ${invoice.customerName.trim().isEmpty ? 'Walk-in' : invoice.customerName}',
    );
    if (invoice.customerPhone.trim().isNotEmpty) {
      add('Phone: ${invoice.customerPhone}');
    }
    if (invoice.doctorName.trim().isNotEmpty) {
      add('Doctor: ${invoice.doctorName}');
    }
    if (invoice.doctorRegNo.trim().isNotEmpty) {
      add('Reg: ${invoice.doctorRegNo}');
    }
    add('Payment: ${invoice.paymentMode}', bold: true);
    add(rule);
    pair('ITEM / QTY x RATE', 'AMOUNT', bold: true);
    add(rule);
    for (var index = 0; index < invoice.items.length; index++) {
      final item = invoice.items[index];
      add('${index + 1}. ${item.medicineName}', bold: true);
      add('Batch: ${item.batchNo}  Exp: ${item.expiryDate}');
      pair(
        '${quantity(item.quantity)} ${item.unit} x ${money(item.rate)}',
        money(item.total),
        bold: true,
      );
      add('MRP ${money(item.mrp)}  GST ${quantity(item.gstRate)}%');
      if (item.discountPercent > 0) {
        add('Item discount: ${quantity(item.discountPercent)}%');
      }
      if (item.category != 'OTC') add(item.category);
      if (index < invoice.items.length - 1) add('');
    }
    add(rule);
    pair('Items', invoice.items.length.toString());
    pair('Taxable value', money(invoice.taxableAmount));
    pair('CGST', money(invoice.cgstAmount));
    pair('SGST', money(invoice.sgstAmount));
    if (invoice.discountAmount > 0) {
      pair('Bill discount', '-${money(invoice.discountAmount)}');
    }
    if (invoice.roundOff != 0) {
      pair(
        'Round off',
        '${invoice.roundOff > 0 ? '+' : ''}${money(invoice.roundOff)}',
      );
    }
    add('=' * width);
    pair('TOTAL (Rs)', money(invoice.netTotal), bold: true, tall: true);
    add('=' * width);
    for (final paragraph in settings.terms.split('\n')) {
      if (paragraph.trim().isEmpty) continue;
      for (final line in wrap(paragraph, width)) {
        footer.add(ReceiptLine(line));
      }
    }
    footer.add(const ReceiptLine(''));
    footer.add(
      const ReceiptLine('Thank you. Take care!', centered: true, bold: true),
    );
    footer.add(
      const ReceiptLine('Keep this bill for reference.', centered: true),
    );
    return ThermalReceiptLayout._(body, footer);
  }

  static List<String> wrap(String input, int width) {
    // Prevent user-entered control characters from becoming printer commands.
    final clean = input.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ');
    if (clean.trim().isEmpty) return [''];
    final lines = <String>[];
    var remaining = clean;
    while (remaining.length > width) {
      var split = remaining.lastIndexOf(' ', width);
      if (split <= 0) split = width;
      lines.add(remaining.substring(0, split));
      remaining = remaining.substring(split).trimLeft();
    }
    if (remaining.isNotEmpty) lines.add(remaining);
    return lines;
  }
}
