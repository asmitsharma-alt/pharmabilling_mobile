import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../models/invoice.dart';
import '../models/settings.dart';

class PrinterResult {
  final bool success;
  final String message;

  PrinterResult({required this.success, required this.message});
}

class ThermalPrinterService {
  /// Checks if Bluetooth radio is enabled on the device
  static Future<bool> isBluetoothAvailable() async {
    try {
      return await PrintBluetoothThermal.bluetoothEnabled;
    } catch (_) {
      return false;
    }
  }

  /// Checks if Bluetooth runtime permissions are granted
  static Future<bool> isPermissionGranted() async {
    try {
      if (Platform.isAndroid) {
        final connectStatus = await Permission.bluetoothConnect.status;
        final scanStatus = await Permission.bluetoothScan.status;
        if (connectStatus.isGranted && scanStatus.isGranted) return true;
      }
      return await PrintBluetoothThermal.isPermissionBluetoothGranted;
    } catch (_) {
      return false;
    }
  }

  /// Requests necessary Bluetooth and Location runtime permissions
  static Future<bool> requestBluetoothPermissions() async {
    try {
      if (Platform.isAndroid) {
        final statuses = await [
          Permission.bluetoothConnect,
          Permission.bluetoothScan,
          Permission.location,
        ].request();

        final connectGranted = statuses[Permission.bluetoothConnect]?.isGranted ?? true;
        final scanGranted = statuses[Permission.bluetoothScan]?.isGranted ?? true;
        if (connectGranted && scanGranted) {
          return true;
        }
      }
      return await PrintBluetoothThermal.isPermissionBluetoothGranted;
    } catch (e) {
      debugPrint("Error requesting Bluetooth permissions: $e");
      return false;
    }
  }

  /// Opens the device App Settings so user can manually allow permissions if blocked
  static Future<bool> openSettings() async {
    return await openAppSettings();
  }

  /// Fetches bonded/paired Bluetooth devices from Android OS
  static Future<List<BluetoothInfo>> getPairedPrinters() async {
    try {
      await requestBluetoothPermissions();
      final list = await PrintBluetoothThermal.pairedBluetooths;

      final sanitized = list.map((p) {
        String cleanName = p.name.trim();
        if (cleanName.isEmpty || cleanName.toLowerCase() == 'null') {
          cleanName = "Thermal Printer (${p.macAdress.length >= 5 ? p.macAdress.substring(p.macAdress.length - 5) : p.macAdress})";
        }
        return BluetoothInfo(name: cleanName, macAdress: p.macAdress.trim());
      }).toList();

      return sanitized;
    } catch (e) {
      debugPrint("Error getting paired printers: $e");
      return [];
    }
  }

  /// Checks live RFCOMM connection status
  static Future<bool> isConnected() async {
    try {
      return await PrintBluetoothThermal.connectionStatus;
    } catch (_) {
      return false;
    }
  }

  /// Connects to printer by MAC address
  static Future<bool> connect(String macAddress) async {
    final cleanMac = macAddress.trim();
    if (cleanMac.isEmpty) return false;
    try {
      await requestBluetoothPermissions();
      return await PrintBluetoothThermal.connect(macPrinterAddress: cleanMac);
    } catch (e) {
      debugPrint("Error connecting to $cleanMac: $e");
      return false;
    }
  }

  /// Closes Bluetooth socket connection
  static Future<void> disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
  }

  /// Generates a high-contrast bitmap QR code image for thermal printers
  static img.Image? generateRasterQr(String data, {int maxWidth = 248}) {
    try {
      final qrCode = QrCode.fromData(
        data: data,
        errorCorrectLevel: QrErrorCorrectLevel.L,
      );
      final qrImage = QrImage(qrCode);
      const quietZone = 2;
      final totalModules = qrImage.moduleCount + (quietZone * 2);

      // Pick integer scale: fits within maxWidth and paper width (384 dots on 58mm)
      int scale = (maxWidth / totalModules).floor();
      if (scale < 3) scale = 3;
      if (scale > 8) scale = 8;

      final innerSize = totalModules * scale;
      // Round up to nearest multiple of 8 for optimal ESC/POS raster alignment
      final pixelSize = ((innerSize + 7) ~/ 8) * 8;
      final offset = (pixelSize - (qrImage.moduleCount * scale)) ~/ 2;

      final image = img.Image(width: pixelSize, height: pixelSize);
      img.fill(image, color: img.ColorRgb8(255, 255, 255));

      final black = img.ColorRgb8(0, 0, 0);
      for (int r = 0; r < qrImage.moduleCount; r++) {
        for (int c = 0; c < qrImage.moduleCount; c++) {
          if (qrImage.isDark(r, c)) {
            final x = offset + c * scale;
            final y = offset + r * scale;
            img.fillRect(
              image,
              x1: x,
              y1: y,
              x2: x + scale - 1,
              y2: y + scale - 1,
              color: black,
            );
          }
        }
      }
      return image;
    } catch (e) {
      debugPrint("Error generating raster QR code: $e");
      return null;
    }
  }

  static img.Image? _cachedLogo58;
  static img.Image? _cachedLogo80;

  /// Loads and prepares the official Bambhola Medical logo for thermal printing
  static Future<img.Image?> getProcessedLogo({required bool is58mm}) async {
    if (is58mm && _cachedLogo58 != null) return _cachedLogo58;
    if (!is58mm && _cachedLogo80 != null) return _cachedLogo80;

    try {
      final byteData = await rootBundle.load('assets/logo.png');
      final bytes = byteData.buffer.asUint8List();
      final src = img.decodeImage(bytes);
      if (src == null) return null;

      // 58mm: 368 dots (fits 384 roll cleanly); 80mm: 512 dots (fits 576 roll)
      final targetWidth = is58mm ? 368 : 512;
      final resized = img.copyResize(src, width: targetWidth);

      // High-contrast binarization: crisp black ink on pure white roll
      for (final pixel in resized) {
        final lum = pixel.luminanceNormalized;
        if (lum < 0.65) {
          pixel.r = 0;
          pixel.g = 0;
          pixel.b = 0;
          pixel.a = 255;
        } else {
          pixel.r = 255;
          pixel.g = 255;
          pixel.b = 255;
          pixel.a = 255;
        }
      }

      if (is58mm) {
        _cachedLogo58 = resized;
      } else {
        _cachedLogo80 = resized;
      }
      return resized;
    } catch (e) {
      debugPrint("Could not load logo asset: $e");
      return null;
    }
  }

  /// Prints a professional test slip with store details and pre-filled amount UPI QR code
  static Future<PrinterResult> testPrintReceipt(PharmacySettings settings) async {
    if (settings.printerMac.trim().isEmpty) {
      return PrinterResult(
        success: false,
        message: "No Bluetooth thermal printer selected or MAC address entered.",
      );
    }

    final btOn = await isBluetoothAvailable();
    if (!btOn) {
      return PrinterResult(
        success: false,
        message: "Bluetooth is OFF. Please turn on Bluetooth in Android Quick Settings.",
      );
    }

    bool connected = await isConnected();
    if (!connected) {
      connected = await connect(settings.printerMac);
      if (!connected) {
        return PrinterResult(
          success: false,
          message: "Failed to connect to '${settings.printerName.isNotEmpty ? settings.printerName : settings.printerMac}'. Ensure printer is ON and paired in phone Bluetooth settings.",
        );
      }
    }

    try {
      final is58mm = settings.defaultPrintFormat != '80mm';
      final profile = await CapabilityProfile.load();
      final paperSize = is58mm ? PaperSize.mm58 : PaperSize.mm80;
      final generator = Generator(paperSize, profile);
      List<int> bytes = [];

      bytes += generator.reset();

      // Store Logo (Official Bambhola Medical Logo)
      final logo = await getProcessedLogo(is58mm: is58mm);
      if (logo != null) {
        bytes += generator.imageRaster(logo, align: PosAlign.center, imageFn: PosImageFn.bitImageRaster);
        bytes += generator.feed(1);
      } else {
        bytes += generator.text(
          settings.storeName.toUpperCase(),
          styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2),
        );
      }
      if (settings.address.isNotEmpty) {
        bytes += generator.text(settings.address, styles: const PosStyles(align: PosAlign.center, bold: false));
      }
      if (settings.cityStatePin.isNotEmpty) {
        bytes += generator.text(settings.cityStatePin, styles: const PosStyles(align: PosAlign.center, bold: false));
      }
      if (settings.phone.isNotEmpty) {
        bytes += generator.text("Ph: ${settings.phone}", styles: const PosStyles(align: PosAlign.center, bold: true));
      }
      if (settings.dlNo20b.isNotEmpty || settings.dlNo21b.isNotEmpty) {
        bytes += generator.text(
          "DL: ${settings.dlNo20b} / ${settings.dlNo21b}",
          styles: const PosStyles(align: PosAlign.center, bold: true),
        );
      }
      if (settings.gstin.isNotEmpty) {
        bytes += generator.text("GSTIN: ${settings.gstin}", styles: const PosStyles(align: PosAlign.center, bold: true));
      }

      bytes += generator.hr(ch: '=');
      bytes += generator.text(
        "TEST RECEIPT / VERIFICATION",
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
      bytes += generator.hr(ch: '=');

      bytes += generator.row([
        PosColumn(text: "Printer : ${settings.printerName.isNotEmpty ? settings.printerName : 'Thermal POS'}", width: is58mm ? 7 : 7, styles: const PosStyles(bold: true)),
        PosColumn(text: "Roll: ${is58mm ? '2-Inch (58mm)' : '3-Inch (80mm)'}", width: is58mm ? 5 : 5, styles: const PosStyles(align: PosAlign.right)),
      ]);
      bytes += generator.text("MAC: ${settings.printerMac}", styles: const PosStyles(fontType: PosFontType.fontB));
      bytes += generator.text("Time: ${DateTime.now().toLocal().toString().substring(0, 19)}", styles: const PosStyles(fontType: PosFontType.fontB));
      bytes += generator.hr(ch: '-');

      // Sample Item
      bytes += generator.text("Sample Test Medicine 650mg", styles: const PosStyles(bold: true));
      bytes += generator.row([
        PosColumn(text: "B:TST01 Exp:12/28", width: 6, styles: const PosStyles(fontType: PosFontType.fontB)),
        PosColumn(text: "1 x 100.00", width: 3, styles: const PosStyles(fontType: PosFontType.fontB, align: PosAlign.right)),
        PosColumn(text: "100.00", width: 3, styles: const PosStyles(bold: true, align: PosAlign.right)),
      ]);
      bytes += generator.hr(ch: '=');

      // Big Bold Net Total
      bytes += generator.row([
        PosColumn(
          text: "NET TOTAL:",
          width: 6,
          styles: const PosStyles(bold: true, height: PosTextSize.size2),
        ),
        PosColumn(
          text: "Rs 100.00",
          width: 6,
          styles: const PosStyles(bold: true, align: PosAlign.right, height: PosTextSize.size2),
        ),
      ]);
      bytes += generator.hr(ch: '=');

      // Dynamic Auto-Filled Amount UPI QR Code (Rasterized for 100% thermal printer compatibility)
      if (settings.upiId.isNotEmpty) {
        final upiPayload = "upi://pay?pa=${settings.upiId}&pn=${Uri.encodeComponent(settings.storeName.isNotEmpty ? settings.storeName : 'Pharmacy')}&am=100.00&cu=INR&tn=TestReceipt";
        bytes += generator.feed(1);
        bytes += generator.text("SCAN TO PAY: Rs 100.00", styles: const PosStyles(align: PosAlign.center, bold: true));
        bytes += generator.text("(Amount is locked & auto-written)", styles: const PosStyles(align: PosAlign.center, fontType: PosFontType.fontB));
        bytes += generator.feed(1);
        final qrImg = generateRasterQr(upiPayload, maxWidth: is58mm ? 240 : 320);
        if (qrImg != null) {
          bytes += generator.imageRaster(qrImg, align: PosAlign.center, imageFn: PosImageFn.bitImageRaster);
        } else {
          bytes += generator.qrcode(upiPayload, size: is58mm ? QRSize.size6 : QRSize.size7, cor: QRCorrection.L, align: PosAlign.center);
        }
        bytes += generator.feed(1);
        bytes += generator.text("GPay | PhonePe | Paytm | BHIM", styles: const PosStyles(align: PosAlign.center, fontType: PosFontType.fontB));
      }

      bytes += generator.feed(1);
      bytes += generator.text("Thermal Printing Verified OK!", styles: const PosStyles(align: PosAlign.center, bold: true));
      bytes += generator.feed(3);
      bytes += generator.cut();

      final printed = await PrintBluetoothThermal.writeBytes(bytes);
      if (printed) {
        return PrinterResult(success: true, message: "Professional test slip printed successfully!");
      } else {
        return PrinterResult(success: false, message: "Connected, but printer failed to print. Check paper roll.");
      }
    } catch (e) {
      return PrinterResult(success: false, message: "Error printing test slip: $e");
    }
  }

  /// Formats and sends invoice directly to thermal printer with professional layout & dynamic locked UPI QR code
  static Future<PrinterResult> printInvoice(Invoice invoice, PharmacySettings settings) async {
    if (settings.printerMac.trim().isEmpty) {
      return PrinterResult(
        success: false,
        message: "No Bluetooth thermal printer selected in Settings.",
      );
    }

    final btOn = await isBluetoothAvailable();
    if (!btOn) {
      return PrinterResult(
        success: false,
        message: "Bluetooth is turned off on this phone. Please turn it on in Quick Settings.",
      );
    }

    // Connect if not already connected
    bool connected = await isConnected();
    if (!connected) {
      connected = await connect(settings.printerMac);
      if (!connected) {
        return PrinterResult(
          success: false,
          message: "Could not connect to '${settings.printerName.isNotEmpty ? settings.printerName : settings.printerMac}'. Ensure printer is ON and paired in phone Bluetooth settings.",
        );
      }
    }

    try {
      final is58mm = settings.defaultPrintFormat != '80mm';
      final bytes = await _generateReceiptBytes(invoice, settings, is58mm: is58mm);
      final printed = await PrintBluetoothThermal.writeBytes(bytes);

      if (printed) {
        return PrinterResult(
          success: true,
          message: "Invoice ${invoice.invoiceNo} sent to thermal printer!",
        );
      } else {
        return PrinterResult(
          success: false,
          message: "Printer communication failed. Please check paper roll and power.",
        );
      }
    } catch (e) {
      return PrinterResult(
        success: false,
        message: "Error formatting thermal receipt: $e",
      );
    }
  }

  /// Generates ESC/POS binary data with 2-inch professional layout, bold typography, and auto-filled amount UPI QR
  static Future<List<int>> _generateReceiptBytes(
    Invoice invoice,
    PharmacySettings settings, {
    required bool is58mm,
  }) async {
    final profile = await CapabilityProfile.load();
    final paperSize = is58mm ? PaperSize.mm58 : PaperSize.mm80;
    final generator = Generator(paperSize, profile);
    List<int> bytes = [];

    // Reset printer & Set character code
    bytes += generator.reset();

    // 1. Store Logo (Official Bambhola Medical Logo)
    final logo = await getProcessedLogo(is58mm: is58mm);
    if (logo != null) {
      bytes += generator.imageRaster(logo, align: PosAlign.center, imageFn: PosImageFn.bitImageRaster);
      bytes += generator.feed(1);
    } else {
      bytes += generator.text(
        settings.storeName.toUpperCase(),
        styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2),
      );
    }
    if (settings.address.isNotEmpty) {
      bytes += generator.text(settings.address, styles: const PosStyles(align: PosAlign.center, bold: false));
    }
    if (settings.cityStatePin.isNotEmpty) {
      bytes += generator.text(settings.cityStatePin, styles: const PosStyles(align: PosAlign.center, bold: false));
    }
    if (settings.phone.isNotEmpty) {
      bytes += generator.text("Ph: ${settings.phone}", styles: const PosStyles(align: PosAlign.center, bold: true));
    }
    if (settings.dlNo20b.isNotEmpty || settings.dlNo21b.isNotEmpty) {
      bytes += generator.text(
        "Retail DL: ${settings.dlNo20b} / ${settings.dlNo21b}",
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
    }
    if (settings.gstin.isNotEmpty) {
      bytes += generator.text(
        "GSTIN: ${settings.gstin}",
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
    }

    // 2. Receipt Banner
    bytes += generator.hr(ch: '=');
    bytes += generator.text(
      "TAX INVOICE / CASH MEMO",
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    bytes += generator.hr(ch: '=');

    // 3. Invoice & Patient Metadata
    bytes += generator.row([
      PosColumn(text: "Bill No: ${invoice.invoiceNo}", width: is58mm ? 7 : 7, styles: const PosStyles(bold: true)),
      PosColumn(text: invoice.invoiceDate.split(' ')[0], width: is58mm ? 5 : 5, styles: const PosStyles(align: PosAlign.right, bold: true)),
    ]);
    bytes += generator.text(
      "Patient: ${invoice.customerName.isNotEmpty ? invoice.customerName : 'Walk-in'} (${invoice.customerPhone.isNotEmpty ? invoice.customerPhone : '-'})",
      styles: const PosStyles(fontType: PosFontType.fontB),
    );
    if (invoice.doctorName.isNotEmpty && invoice.doctorName.toLowerCase() != 'self') {
      bytes += generator.text("Doctor : Dr. ${invoice.doctorName}", styles: const PosStyles(fontType: PosFontType.fontB));
    }
    bytes += generator.row([
      PosColumn(text: "Payment: ${invoice.paymentMode}", width: 6, styles: const PosStyles(bold: true)),
      PosColumn(
        text: invoice.invoiceDate.contains(' ') ? invoice.invoiceDate.split(' ')[1] : '',
        width: 6,
        styles: const PosStyles(align: PosAlign.right, fontType: PosFontType.fontB),
      ),
    ]);

    // 4. Line Items Table Header
    bytes += generator.hr(ch: '-');
    if (is58mm) {
      // 58mm (2-Inch, 32 columns): Optimized 2-tier layout
      bytes += generator.row([
        PosColumn(text: "ITEM DESCRIPTION", width: 6, styles: const PosStyles(bold: true)),
        PosColumn(text: "QTY", width: 2, styles: const PosStyles(bold: true, align: PosAlign.right)),
        PosColumn(text: "RATE", width: 2, styles: const PosStyles(bold: true, align: PosAlign.right)),
        PosColumn(text: "AMOUNT", width: 2, styles: const PosStyles(bold: true, align: PosAlign.right)),
      ]);
      bytes += generator.hr(ch: '-');

      for (var it in invoice.items) {
        // Line 1: Bold Medicine Name
        bytes += generator.text(it.medicineName, styles: const PosStyles(bold: true));
        // Line 2: Batch & Expiry + Qty + Rate + Amount in compact font
        bytes += generator.row([
          PosColumn(text: "B:${it.batchNo} E:${it.expiryDate}", width: 6, styles: const PosStyles(fontType: PosFontType.fontB)),
          PosColumn(text: "${it.quantity}", width: 2, styles: const PosStyles(fontType: PosFontType.fontB, align: PosAlign.right)),
          PosColumn(text: it.rate.toStringAsFixed(1), width: 2, styles: const PosStyles(fontType: PosFontType.fontB, align: PosAlign.right)),
          PosColumn(text: it.total.toStringAsFixed(2), width: 2, styles: const PosStyles(bold: true, align: PosAlign.right)),
        ]);
      }
    } else {
      // 80mm (3-Inch, 48 columns): Full tabular layout
      bytes += generator.row([
        PosColumn(text: "Item Description", width: 5, styles: const PosStyles(bold: true)),
        PosColumn(text: "Batch", width: 2, styles: const PosStyles(bold: true)),
        PosColumn(text: "Exp", width: 1, styles: const PosStyles(bold: true)),
        PosColumn(text: "Qty", width: 1, styles: const PosStyles(bold: true, align: PosAlign.right)),
        PosColumn(text: "Rate", width: 1, styles: const PosStyles(bold: true, align: PosAlign.right)),
        PosColumn(text: "Amt (Rs)", width: 2, styles: const PosStyles(bold: true, align: PosAlign.right)),
      ]);
      bytes += generator.hr(ch: '-');

      for (var it in invoice.items) {
        bytes += generator.row([
          PosColumn(text: it.medicineName, width: 5, styles: const PosStyles(bold: true)),
          PosColumn(text: it.batchNo, width: 2),
          PosColumn(text: it.expiryDate, width: 1),
          PosColumn(text: "${it.quantity}", width: 1, styles: const PosStyles(align: PosAlign.right)),
          PosColumn(text: it.rate.toStringAsFixed(2), width: 1, styles: const PosStyles(align: PosAlign.right)),
          PosColumn(text: it.total.toStringAsFixed(2), width: 2, styles: const PosStyles(align: PosAlign.right, bold: true)),
        ]);
      }
    }

    // 5. Taxes & Subtotal Summary
    bytes += generator.hr(ch: '-');
    bytes += generator.row([
      PosColumn(text: "Taxable Value:", width: is58mm ? 7 : 8),
      PosColumn(text: "Rs ${invoice.taxableAmount.toStringAsFixed(2)}", width: is58mm ? 5 : 4, styles: const PosStyles(align: PosAlign.right)),
    ]);
    bytes += generator.row([
      PosColumn(text: "CGST Amount:", width: is58mm ? 7 : 8),
      PosColumn(text: "Rs ${invoice.cgstAmount.toStringAsFixed(2)}", width: is58mm ? 5 : 4, styles: const PosStyles(align: PosAlign.right)),
    ]);
    bytes += generator.row([
      PosColumn(text: "SGST Amount:", width: is58mm ? 7 : 8),
      PosColumn(text: "Rs ${invoice.sgstAmount.toStringAsFixed(2)}", width: is58mm ? 5 : 4, styles: const PosStyles(align: PosAlign.right)),
    ]);
    if (invoice.discountAmount > 0) {
      bytes += generator.row([
        PosColumn(text: "Discount:", width: is58mm ? 7 : 8),
        PosColumn(text: "-Rs ${invoice.discountAmount.toStringAsFixed(2)}", width: is58mm ? 5 : 4, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }
    if (invoice.roundOff != 0) {
      bytes += generator.row([
        PosColumn(text: "Round Off:", width: is58mm ? 7 : 8),
        PosColumn(text: "Rs ${invoice.roundOff.toStringAsFixed(2)}", width: is58mm ? 5 : 4, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }

    // 6. NET PAYABLE (Big Bold Highlight)
    bytes += generator.hr(ch: '=');
    bytes += generator.row([
      PosColumn(
        text: "NET TOTAL:",
        width: 6,
        styles: const PosStyles(bold: true, height: PosTextSize.size2),
      ),
      PosColumn(
        text: "Rs ${invoice.netTotal.toStringAsFixed(2)}",
        width: 6,
        styles: const PosStyles(bold: true, align: PosAlign.right, height: PosTextSize.size2),
      ),
    ]);
    bytes += generator.hr(ch: '=');

    // 7. Dynamic Locked UPI QR Code (Auto-fills exact amount, cannot be altered)
    if (settings.upiId.isNotEmpty && invoice.netTotal > 0) {
      final payeeName = Uri.encodeComponent(settings.storeName.isNotEmpty ? settings.storeName : "Pharmacy");
      final invoiceNote = Uri.encodeComponent("Bill-${invoice.invoiceNo}");
      final exactAmount = invoice.netTotal.toStringAsFixed(2);
      final upiUri = "upi://pay?pa=${settings.upiId}&pn=$payeeName&am=$exactAmount&cu=INR&tn=$invoiceNote";

      bytes += generator.feed(1);
      bytes += generator.text(
        "SCAN TO PAY: Rs $exactAmount",
        styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size1),
      );
      bytes += generator.text(
        "(Exact amount pre-filled automatically)",
        styles: const PosStyles(align: PosAlign.center, fontType: PosFontType.fontB),
      );
      bytes += generator.feed(1);

      final qrImg = generateRasterQr(upiUri, maxWidth: is58mm ? 240 : 320);
      if (qrImg != null) {
        bytes += generator.imageRaster(qrImg, align: PosAlign.center, imageFn: PosImageFn.bitImageRaster);
      } else {
        bytes += generator.qrcode(
          upiUri,
          size: is58mm ? QRSize.size6 : QRSize.size7,
          cor: QRCorrection.L,
          align: PosAlign.center,
        );
      }

      bytes += generator.feed(1);
      bytes += generator.text(
        "Google Pay | PhonePe | Paytm | BHIM",
        styles: const PosStyles(align: PosAlign.center, fontType: PosFontType.fontB, bold: true),
      );
    }

    // 8. Terms and Footer
    if (settings.terms.isNotEmpty) {
      bytes += generator.feed(1);
      bytes += generator.text(
        settings.terms,
        styles: const PosStyles(align: PosAlign.center, fontType: PosFontType.fontB),
      );
    }
    bytes += generator.feed(1);
    bytes += generator.text(
      "Thank you! Wish you speedy recovery!",
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );

    // 9. Feed and Cut
    bytes += generator.feed(3);
    bytes += generator.cut();

    return bytes;
  }
}
