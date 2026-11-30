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
import 'thermal_receipt_layout.dart';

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

        final connectGranted =
            statuses[Permission.bluetoothConnect]?.isGranted ?? true;
        final scanGranted =
            statuses[Permission.bluetoothScan]?.isGranted ?? true;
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
          cleanName =
              "Thermal Printer (${p.macAdress.length >= 5 ? p.macAdress.substring(p.macAdress.length - 5) : p.macAdress})";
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
      const quietZone = 4;
      final totalModules = qrImage.moduleCount + (quietZone * 2);

      // Pick integer scale: fits within maxWidth and paper width (384 dots on 58mm)
      final availableWidth = (maxWidth ~/ 8) * 8;
      final scale = availableWidth ~/ totalModules;
      if (scale < 1) return null;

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
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      final src = img.decodeImage(bytes);
      if (src == null) return null;

      // Scale the whole logo proportionally with room on both sides.
      final targetWidth = is58mm ? 336 : 512;
      final resized = img.copyResize(
        src,
        width: targetWidth,
        interpolation: img.Interpolation.average,
      );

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
  static Future<PrinterResult> testPrintReceipt(
    PharmacySettings settings,
  ) async {
    if (settings.printerMac.trim().isEmpty) {
      return PrinterResult(
        success: false,
        message:
            "No Bluetooth thermal printer selected or MAC address entered.",
      );
    }

    final btOn = await isBluetoothAvailable();
    if (!btOn) {
      return PrinterResult(
        success: false,
        message:
            "Bluetooth is OFF. Please turn on Bluetooth in Android Quick Settings.",
      );
    }

    bool connected = await isConnected();
    if (!connected) {
      connected = await connect(settings.printerMac);
      if (!connected) {
        return PrinterResult(
          success: false,
          message:
              "Failed to connect to '${settings.printerName.isNotEmpty ? settings.printerName : settings.printerMac}'. Ensure printer is ON and paired in phone Bluetooth settings.",
        );
      }
    }

    try {
      final is58mm = settings.defaultPrintFormat != '80mm';
      final bytes = await generateReceiptBytes(
        sampleInvoice(),
        settings,
        is58mm: is58mm,
        testReceipt: true,
      );
      final printed = await PrintBluetoothThermal.writeBytes(bytes);
      if (printed) {
        return PrinterResult(
          success: true,
          message: "Professional test slip printed successfully!",
        );
      } else {
        return PrinterResult(
          success: false,
          message: "Connected, but printer failed to print. Check paper roll.",
        );
      }
    } catch (e) {
      return PrinterResult(
        success: false,
        message: "Error printing test slip: $e",
      );
    }
  }

  /// Formats and sends invoice directly to thermal printer with professional layout & dynamic locked UPI QR code
  static Future<PrinterResult> printInvoice(
    Invoice invoice,
    PharmacySettings settings,
  ) async {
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
        message:
            "Bluetooth is turned off on this phone. Please turn it on in Quick Settings.",
      );
    }

    // Connect if not already connected
    bool connected = await isConnected();
    if (!connected) {
      connected = await connect(settings.printerMac);
      if (!connected) {
        return PrinterResult(
          success: false,
          message:
              "Could not connect to '${settings.printerName.isNotEmpty ? settings.printerName : settings.printerMac}'. Ensure printer is ON and paired in phone Bluetooth settings.",
        );
      }
    }

    try {
      final is58mm = settings.defaultPrintFormat != '80mm';
      final bytes = await generateReceiptBytes(
        invoice,
        settings,
        is58mm: is58mm,
      );
      final printed = await PrintBluetoothThermal.writeBytes(bytes);

      if (printed) {
        return PrinterResult(
          success: true,
          message: "Invoice ${invoice.invoiceNo} sent to thermal printer!",
        );
      } else {
        return PrinterResult(
          success: false,
          message:
              "Printer communication failed. Please check paper roll and power.",
        );
      }
    } catch (e) {
      return PrinterResult(
        success: false,
        message: "Error formatting thermal receipt: $e",
      );
    }
  }

  /// A representative test invoice uses exactly the production receipt layout.
  static Invoice sampleInvoice() => Invoice(
    invoiceNo: 'TEST-001',
    invoiceDate: DateTime.now().toIso8601String(),
    customerName: 'Sample Patient',
    paymentMode: 'UPI',
    subtotal: 150,
    taxableAmount: 150,
    cgstAmount: 9,
    sgstAmount: 9,
    netTotal: 168,
    items: [
      InvoiceItem(
        medicineId: 0,
        medicineName: 'Paracetamol 650mg Tablets',
        batchNo: 'DEMO01',
        expiryDate: '2028-12',
        quantity: 1,
        mrp: 120,
        rate: 100,
        taxableValue: 100,
        gstRate: 12,
        cgstAmount: 6,
        sgstAmount: 6,
        total: 112,
      ),
      InvoiceItem(
        medicineId: 0,
        medicineName: 'Vitamin C 500mg',
        batchNo: 'DEMO02',
        expiryDate: '2028-10',
        quantity: 1,
        mrp: 60,
        rate: 50,
        taxableValue: 50,
        gstRate: 12,
        cgstAmount: 3,
        sgstAmount: 3,
        total: 56,
      ),
    ],
  );

  static Future<List<int>> generateReceiptBytes(
    Invoice invoice,
    PharmacySettings settings, {
    required bool is58mm,
    bool testReceipt = false,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(
      is58mm ? PaperSize.mm58 : PaperSize.mm80,
      profile,
    );
    final bytes = <int>[...generator.reset()];
    final logo = await getProcessedLogo(is58mm: is58mm);
    if (logo != null) {
      bytes.addAll(
        generator.imageRaster(
          logo,
          align: PosAlign.center,
          imageFn: PosImageFn.bitImageRaster,
        ),
      );
      bytes.addAll(generator.feed(1));
    }
    final layout = ThermalReceiptLayout.build(
      invoice,
      settings,
      is58mm: is58mm,
      testReceipt: testReceipt,
      showStoreName: logo == null,
    );
    void emit(ReceiptLine line) {
      bytes.addAll(
        generator.text(
          line.text,
          styles: PosStyles(
            fontType: PosFontType.fontA,
            bold: line.bold,
            align: line.centered ? PosAlign.center : PosAlign.left,
            height: line.tall ? PosTextSize.size2 : PosTextSize.size1,
          ),
        ),
      );
    }

    for (final line in layout.body) {
      emit(line);
    }
    if (settings.upiId.trim().isNotEmpty && invoice.netTotal > 0) {
      final payload = Uri(
        scheme: 'upi',
        host: 'pay',
        queryParameters: {
          'pa': settings.upiId.trim(),
          'pn': settings.storeName,
          'am': invoice.netTotal.toStringAsFixed(2),
          'cu': 'INR',
          'tn': testReceipt ? 'TestReceipt' : 'Bill-${invoice.invoiceNo}',
        },
      ).toString();
      emit(const ReceiptLine(''));
      emit(
        ReceiptLine(
          testReceipt ? 'SAMPLE QR - DO NOT PAY' : 'UPI PAYMENT',
          bold: true,
          centered: true,
        ),
      );
      emit(
        ReceiptLine(
          'Rs ${invoice.netTotal.toStringAsFixed(2)}',
          centered: true,
          bold: true,
        ),
      );
      final qr = generateRasterQr(payload, maxWidth: is58mm ? 336 : 480);
      if (qr != null) {
        bytes.addAll(
          generator.imageRaster(
            qr,
            align: PosAlign.center,
            imageFn: PosImageFn.bitImageRaster,
          ),
        );
      } else {
        bytes.addAll(generator.qrcode(payload, align: PosAlign.center));
      }
      emit(
        const ReceiptLine('Amount pre-filled. Verify in app.', centered: true),
      );
      for (final text in ThermalReceiptLayout.wrap(
        settings.upiId.trim(),
        is58mm ? 32 : 48,
      )) {
        emit(ReceiptLine(text, centered: true));
      }
      emit(const ReceiptLine(''));
    }
    for (final line in layout.footer) {
      emit(line);
    }
    bytes.addAll(generator.feed(3));
    bytes.addAll(generator.cut());
    return bytes;
  }
}
