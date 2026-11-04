import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';

class BackupService {
  static Future<File> getBackupFile() async {
    final dbPath = await DatabaseHelper.instance.getDbPath();
    final dbFile = File(dbPath);

    if (!await dbFile.exists()) {
      throw Exception("Database file not found!");
    }

    // Flush any pending WAL data
    final db = await DatabaseHelper.instance.database;
    await db.rawQuery('PRAGMA wal_checkpoint(FULL)');

    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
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
        text: 'Bambhola Medical SQLite Database Backup file (${DateFormat('dd-MMM-yyyy').format(DateTime.now())}). Keep this file safe to restore store inventory and invoices.',
      ),
    );
  }

  // 2. Download / Save Locally to phone storage
  static Future<String> downloadBackupLocally() async {
    final backupFile = await getBackupFile();

    // Check common Android public download locations
    Directory? targetDir;
    if (Platform.isAndroid) {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        targetDir = downloadDir;
      } else {
        targetDir = await getExternalStorageDirectory();
      }
    } else {
      targetDir = await getApplicationDocumentsDirectory();
    }

    if (targetDir == null) {
      throw Exception("Could not access local storage directory.");
    }

    final destinationPath = "${targetDir.path}/${backupFile.uri.pathSegments.last}";
    await backupFile.copy(destinationPath);
    return destinationPath;
  }

  // 3. Restore from a selected backup file
  static Future<bool> restoreBackup() async {
    final files = await FilePicker.pickFiles(
      type: FileType.any,
    );

    if (files.isEmpty || files.first.path == null) {
      return false; // User cancelled
    }

    final selectedFilePath = files.first.path!;
    final selectedFile = File(selectedFilePath);

    if (!await selectedFile.exists()) {
      throw Exception("Selected backup file could not be found.");
    }

    // Close the current active database connection
    await DatabaseHelper.instance.closeDb();

    // Overwrite the app's database with the backup file
    final targetDbPath = await DatabaseHelper.instance.getDbPath();
    await selectedFile.copy(targetDbPath);

    // Re-initialize connection
    await DatabaseHelper.instance.database;
    return true;
  }
}
