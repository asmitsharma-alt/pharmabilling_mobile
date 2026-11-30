import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Batch;
import 'package:pharmabilling_mobile/data/database/database_helper.dart';
import 'package:pharmabilling_mobile/data/models/invoice.dart';
import 'package:pharmabilling_mobile/data/models/medicine.dart';
import 'package:pharmabilling_mobile/data/models/medicine_scan_profile.dart';
import 'package:pharmabilling_mobile/data/models/settings.dart';
import 'package:pharmabilling_mobile/data/services/backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final helper = DatabaseHelper.instance;
  late Directory directory;
  late int medicineId;
  late int batchId;

  String month(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';
  InvoiceItem item({double quantity = 1, int? batch, String? expiry}) =>
      InvoiceItem(
        medicineId: medicineId,
        batchId: batch ?? batchId,
        medicineName: 'Test medicine',
        category: 'Schedule H1',
        batchNo: 'B1',
        expiryDate: expiry ?? '2099-12',
        quantity: quantity,
        mrp: 120,
        rate: 100,
        taxableValue: quantity * 100,
        gstRate: 12,
        cgstAmount: quantity * 6,
        sgstAmount: quantity * 6,
        total: quantity * 112,
      );
  Future<Invoice> sell(List<InvoiceItem> items) => helper.createInvoice(
    Invoice(
      invoiceNo: '',
      invoiceDate: DateTime.now().toIso8601String(),
      subtotal: 100,
      taxableAmount: 100,
      cgstAmount: 6,
      sgstAmount: 6,
      netTotal: 112,
    ),
    items,
  );

  setUp(() async {
    await helper.closeDb();
    directory = await Directory.systemTemp.createTemp('pharmabilling_test_');
    await databaseFactory.setDatabasesPath(directory.path);
    medicineId = await helper.addMedicine(
      Medicine(name: 'Test medicine', category: 'Schedule H1', rack: 'R42'),
    );
    batchId = await helper.addBatch(
      Batch(
        medicineId: medicineId,
        batchNo: 'B1',
        expiryDate: '2099-12',
        mrp: 120,
        saleRate: 100,
        stockQty: 3,
      ),
    );
  });
  tearDown(() async {
    await helper.closeDb();
    await directory.delete(recursive: true);
  });

  test(
    'overselling rolls back invoice, items, and all stock updates',
    () async {
      await expectLater(
        sell([item(quantity: 2), item(quantity: 2)]),
        throwsStateError,
      );
      expect(await helper.getInvoices(), isEmpty);
      expect((await helper.getBatches(medicineId)).single.stockQty, 3);
    },
  );
  test(
    'successful sale persists batch and historical schedule category',
    () async {
      await sell([item(quantity: 2)]);
      expect((await helper.getBatches(medicineId)).single.stockQty, 1);
      final savedItem = (await helper.getInvoices()).single.items.single;
      expect(savedItem.category, 'Schedule H1');
      expect(savedItem.batchId, batchId);
      await helper.deleteMedicine(medicineId);
      expect(await helper.getBatches(medicineId), isEmpty);
      expect(
        (await helper.getScheduleHReport()).single['category'],
        'Schedule H1',
      );
    },
  );
  test('expired stock cannot be sold and is excluded from POS', () async {
    final db = await helper.database;
    await db.update('batches', {'expiry_date': '2000-01'});
    expect(await helper.searchPosInventory('Test'), isEmpty);
    await expectLater(sell([item()]), throwsStateError);
    expect(await helper.getInvoices(), isEmpty);
  });

  test(
    'invoice history keeps line items with their invoices in newest-first order',
    () async {
      final older = await sell([item()]);
      final newer = await sell([item(), item()]);

      final history = await helper.getInvoices();
      expect(history.map((invoice) => invoice.id), [newer.id, older.id]);
      expect(history.first.items.map((line) => line.invoiceId), [
        newer.id,
        newer.id,
      ]);
      expect(history.last.items.single.invoiceId, older.id);
      expect((await helper.getInvoices(limit: 1)).single.items, hasLength(2));
    },
  );
  test(
    'current month remains sellable and appears under near expiry',
    () async {
      final db = await helper.database;
      await db.update('batches', {'expiry_date': month(DateTime.now())});
      expect(await helper.searchPosInventory('R42'), hasLength(1));
      final report = await helper.getExpiryReport();
      expect(report['expired'], isEmpty);
      expect(report['near_expiry'], hasLength(1));
    },
  );
  test('invalid quantities cannot create an invoice', () async {
    for (final quantity in [0.0, -1.0, 0.5, double.nan, double.infinity]) {
      await expectLater(sell([item(quantity: quantity)]), throwsArgumentError);
    }
    expect(await helper.getInvoices(), isEmpty);
  });
  test(
    'number generation tolerates gaps in existing invoice numbers',
    () async {
      final first = await sell([item()]);
      final second = await sell([item()]);
      final db = await helper.database;
      await db.delete('invoices', where: 'id = ?', whereArgs: [first.id]);
      final third = await sell([item()]);
      expect(third.invoiceNo, isNot(second.invoiceNo));
      expect(third.invoiceNo.endsWith('0003'), isTrue);
    },
  );
  test('settings can be saved when the settings row is missing', () async {
    final db = await helper.database;
    await db.delete('settings');
    await helper.updateSettings(PharmacySettings(storeName: 'Saved store'));
    expect((await helper.getSettings()).storeName, 'Saved store');
  });
  test('invalid restore preserves the original usable database', () async {
    final invalid = File('${directory.path}/invalid.db');
    await invalid.writeAsString('not a SQLite database');
    await expectLater(
      BackupService.restoreFromFile(invalid.path),
      throwsA(anything),
    );
    expect((await helper.getMedicines()).single.name, 'Test medicine');
    expect((await helper.getBatches(medicineId)).single.stockQty, 3);
  });
  test('valid restore replaces data and retains a recovery snapshot', () async {
    await helper.saveMedicineScanProfile(
      medicineId,
      const MedicineScanProfile(
        barcode: 'backup-code',
        packageText: 'Test brand 500 mg',
      ),
    );
    final dbPath = await helper.getDbPath();
    await helper.closeDb();
    final backup = await File(dbPath).copy('${directory.path}/backup.db');
    await helper.addMedicine(Medicine(name: 'Added after backup'));
    await helper.saveMedicineScanProfile(
      medicineId,
      const MedicineScanProfile(),
    );
    await BackupService.restoreFromFile(backup.path);
    expect(await helper.getMedicines(), hasLength(1));
    expect((await helper.findMedicineByBarcode('backup-code'))?.id, medicineId);
    expect(
      (await helper.getMedicineScanProfile(medicineId)).packageText,
      'Test brand 500 mg',
    );
    expect(
      directory.listSync().where((f) => f.path.contains('.previous_')),
      hasLength(1),
    );
  });
  test('unrelated SQLite databases are rejected before replacement', () async {
    final path = '${directory.path}/unrelated.db';
    final other = await databaseFactory.openDatabase(path);
    await other.setVersion(2);
    await other.execute('CREATE TABLE unrelated (id INTEGER)');
    await other.close();
    await expectLater(BackupService.restoreFromFile(path), throwsA(anything));
    expect(await helper.getMedicines(), hasLength(1));
  });
  test(
    'version 2 migration preserves invoice schedules and store settings',
    () async {
      await sell([item()]);
      var db = await helper.database;
      await db.execute('ALTER TABLE invoice_items DROP COLUMN category');
      await db.execute('ALTER TABLE invoice_items DROP COLUMN batch_id');
      await db.execute('DROP TABLE medicine_scan_profiles');
      await db.setVersion(2);
      await helper.closeDb();
      db = await helper.database;
      expect(await db.getVersion(), 4);
      expect(
        (await helper.getInvoices()).single.items.single.category,
        'Schedule H1',
      );
      expect((await helper.getSettings()).storeName, isNotEmpty);
    },
  );
  test(
    'saved scan values resolve only their medicine and reject duplicate codes',
    () async {
      await helper.saveMedicineScanProfile(
        medicineId,
        const MedicineScanProfile(
          barcode: '4006381333931',
          packageText: 'Audit Brand 500 mg',
        ),
      );
      expect(
        (await helper.findMedicineByBarcode('(01)04006381333931(10)B2'))?.id,
        medicineId,
      );
      final matcher = MedicinePackageMatcher(
        await helper.getMedicineScanCatalog(),
      );
      final matches = matcher.match(['AUDIT BRAND 500MG']);
      expect(matches.single.id, medicineId);
      final other = await helper.addMedicine(
        Medicine(name: 'Audit Brand 50 mg'),
      );
      expect(await helper.searchPosInventory('', medicineId: other), isEmpty);
      expect(
        (await helper.searchPosInventory(
          '',
          medicineId: medicineId,
        )).single['batch_id'],
        batchId,
      );
      await expectLater(
        helper.saveMedicineScanProfile(
          other,
          const MedicineScanProfile(barcode: '04006381333931'),
        ),
        throwsFormatException,
      );
      expect(
        (await helper.findMedicineByBarcode('4006381333931'))?.id,
        medicineId,
      );
      await helper.deleteMedicine(medicineId);
      expect(await helper.findMedicineByBarcode('4006381333931'), isNull);
    },
  );

  test('version 3 upgrade creates scan setup and retains stock', () async {
    final db = await helper.database;
    await db.execute('DROP TABLE medicine_scan_profiles');
    await db.setVersion(3);
    await helper.closeDb();
    expect((await helper.getMedicineScanProfile(medicineId)).barcode, isNull);
    expect((await helper.getBatches(medicineId)).single.stockQty, 3);
    await helper.saveMedicineScanProfile(
      medicineId,
      const MedicineScanProfile(barcode: 'stock-code'),
    );
    expect((await helper.findMedicineByBarcode('stock-code'))?.id, medicineId);
  });

  test('concurrent callers share one database connection', () async {
    await helper.closeDb();
    final databases = await Future.wait(
      List.generate(8, (_) => helper.database),
    );
    expect(databases.every((db) => identical(db, databases.first)), isTrue);
  });
}
