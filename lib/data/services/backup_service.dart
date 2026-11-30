import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';

class BackupService {
  static bool _restoring = false;
  static Future<File> getBackupFile() async {
    final db = await DatabaseHelper.instance.database;
    final dbPath = await DatabaseHelper.instance.getDbPath();
    final dbFile = File(dbPath);

    if (!await dbFile.exists()) {
      throw Exception("Database file not found!");
    }

    // Flush any pending WAL data
    final checkpoint = await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    if (checkpoint.isNotEmpty && checkpoint.first['busy'] != 0) {
      throw StateError(
        'Database is busy. Try the backup again after checkout.',
      );
    }

    final timestamp = DateFormat('yyyyMMdd_HHmmss_SSS').format(DateTime.now());
    final backupFileName = "BambholaMedical_Backup_$timestamp.db";

    final tempDir = await getTemporaryDirectory();
    final backupFile = File("${tempDir.path}/$backupFileName");

    return await dbFile.copy(backupFile.path);
  }

  // 1. Share via WhatsApp, Drive, Gmail, Bluetooth
  static Future<void> shareBackup() async {
    final file = await getBackupFile();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Bambhola Medical Store Backup',
        text:
            'Bambhola Medical SQLite Database Backup file (${DateFormat('dd-MMM-yyyy').format(DateTime.now())}). Keep this file safe to restore store inventory and invoices.',
      ),
    );
  }

  // 2. Download / Save Locally to phone storage
  static Future<String> downloadBackupLocally() async {
    final backupFile = await getBackupFile();

    final destination = await FilePicker.saveFile(
      fileName: backupFile.uri.pathSegments.last,
      bytes: await backupFile.readAsBytes(),
    );
    if (destination == null) return 'Backup save cancelled.';
    return destination.toString();
  }

  // 3. Restore from a selected backup file
  static Future<bool> restoreBackup() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return false;
    await restoreFromFile(files.first.path!);
    return true;
  }

  static Future<void> restoreFromFile(String selectedFilePath) async {
    if (_restoring) throw StateError('A restore is already in progress.');
    _restoring = true;
    try {
      final selectedFile = File(selectedFilePath);

      if (!await selectedFile.exists()) {
        throw Exception("Selected backup file could not be found.");
      }

      final targetDbPath = await DatabaseHelper.instance.getDbPath();
      // Validate a private staged copy before touching the current database.
      final staged = await selectedFile.copy('$targetDbPath.restore');
      try {
        await validateBackup(staged.path);
        await DatabaseHelper.instance.database;
        await DatabaseHelper.instance.closeDb();
        final previous = await File(targetDbPath).rename(
          '$targetDbPath.previous_${DateTime.now().microsecondsSinceEpoch}',
        );
        try {
          await staged.rename(targetDbPath);
          await DatabaseHelper.instance.database;
        } catch (_) {
          await DatabaseHelper.instance.closeDb();
          if (await File(targetDbPath).exists()) {
            await File(targetDbPath).delete();
          }
          await previous.rename(targetDbPath);
          await DatabaseHelper.instance.database;
          rethrow;
        }
        // Retain the previous database as a recovery snapshot.
      } finally {
        if (await staged.exists()) await staged.delete();
      }
    } finally {
      _restoring = false;
    }
  }

  static Future<void> validateBackup(String path) async {
    final db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
    try {
      final integrity = await db.rawQuery('PRAGMA integrity_check');
      if (integrity.length != 1 || integrity.first.values.single != 'ok') {
        throw const FormatException('The backup database is damaged.');
      }
      final version = await db.getVersion();
      if (version < 1 || version > 4) {
        throw const FormatException('Unsupported backup database version.');
      }
      const requiredColumns = {
        'settings':
            'id,store_name,address,city_state_pin,phone,email,gstin,dl_no_20b,dl_no_21b,upi_id,terms,default_print_format',
        'medicines':
            'id,name,generic_name,manufacturer,hsn_code,rack,category,default_gst_rate,unit,pack_size,min_stock_alert',
        'batches':
            'id,medicine_id,batch_no,expiry_date,mrp,purchase_rate,sale_rate,stock_qty',
        'invoices':
            'id,invoice_no,invoice_date,customer_name,customer_phone,doctor_name,doctor_reg_no,payment_mode,subtotal,discount_amount,taxable_amount,cgst_amount,sgst_amount,round_off,net_total',
        'invoice_items':
            'id,invoice_id,medicine_id,medicine_name,generic_name,batch_no,expiry_date,hsn_code,quantity,unit,pack_size,mrp,rate,discount_percent,taxable_value,gst_rate,cgst_amount,sgst_amount,total',
      };
      for (final table in requiredColumns.entries) {
        await db.rawQuery('SELECT ${table.value} FROM ${table.key} LIMIT 0');
      }
      if (version >= 3) {
        await db.rawQuery(
          'SELECT category,batch_id FROM invoice_items LIMIT 0',
        );
        await db.rawQuery(
          'SELECT printer_mac,printer_name,checkout_print_mode FROM settings LIMIT 0',
        );
      }
      if (version >= 4) {
        await db.rawQuery(
          'SELECT medicine_id,barcode,barcode_key,package_text FROM medicine_scan_profiles LIMIT 0',
        );
      }
    } finally {
      await db.close();
    }
  }
}
