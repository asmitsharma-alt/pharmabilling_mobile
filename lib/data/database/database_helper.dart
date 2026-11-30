import 'package:sqflite/sqflite.dart' hide Batch;
import 'package:path/path.dart';
import '../models/medicine.dart';
import '../models/medicine_scan_profile.dart';
import '../models/invoice.dart';
import '../models/settings.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  static Future<Database>? _opening;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    final opening = _opening ??= _initDB('pharmacy.db');
    try {
      return _database = await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<String> getDbPath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'pharmacy.db');
  }

  Future<void> closeDb() async {
    if (_opening != null) await _opening;
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 4,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          final settingsColumns = (await db.rawQuery(
            'PRAGMA table_info(settings)',
          )).map((row) => row['name']).toSet();
          for (final column in {
            'printer_mac': "TEXT DEFAULT ''",
            'printer_name': "TEXT DEFAULT ''",
            'checkout_print_mode': "TEXT DEFAULT 'thermal_auto'",
          }.entries) {
            if (!settingsColumns.contains(column.key)) {
              await db.execute(
                'ALTER TABLE settings ADD COLUMN ${column.key} ${column.value}',
              );
            }
          }
          await db.execute(
            "ALTER TABLE invoice_items ADD COLUMN category TEXT DEFAULT 'OTC'",
          );
          await db.execute(
            'ALTER TABLE invoice_items ADD COLUMN batch_id INTEGER',
          );
          await db.execute(
            '''UPDATE invoice_items SET category = COALESCE(
          (SELECT category FROM medicines WHERE medicines.id = invoice_items.medicine_id), 'OTC')''',
          );
        }
        await _createScanProfiles(db);
      },
    );
  }

  Future<void> _createScanProfiles(Database db) => db.execute('''
    CREATE TABLE IF NOT EXISTS medicine_scan_profiles (
      medicine_id INTEGER PRIMARY KEY REFERENCES medicines(id) ON DELETE CASCADE,
      barcode TEXT,
      barcode_key TEXT UNIQUE,
      package_text TEXT
    )
  ''');

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE settings (
        id INTEGER PRIMARY KEY,
        store_name TEXT,
        address TEXT,
        city_state_pin TEXT,
        phone TEXT,
        email TEXT,
        gstin TEXT,
        dl_no_20b TEXT,
        dl_no_21b TEXT,
        upi_id TEXT,
        terms TEXT,
        default_print_format TEXT,
        printer_mac TEXT,
        printer_name TEXT,
        checkout_print_mode TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE medicines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        generic_name TEXT,
        manufacturer TEXT,
        hsn_code TEXT DEFAULT '3004',
        rack TEXT,
        category TEXT DEFAULT 'OTC',
        default_gst_rate REAL DEFAULT 12.0,
        unit TEXT DEFAULT 'Strip',
        pack_size INTEGER DEFAULT 10,
        min_stock_alert INTEGER DEFAULT 10
      )
    ''');

    await db.execute('''
      CREATE TABLE batches (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL,
        batch_no TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        mrp REAL NOT NULL,
        purchase_rate REAL DEFAULT 0.0,
        sale_rate REAL NOT NULL,
        stock_qty INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (medicine_id) REFERENCES medicines (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_no TEXT UNIQUE NOT NULL,
        invoice_date TEXT NOT NULL,
        customer_name TEXT,
        customer_phone TEXT,
        doctor_name TEXT,
        doctor_reg_no TEXT,
        payment_mode TEXT DEFAULT 'Cash',
        subtotal REAL NOT NULL,
        discount_amount REAL DEFAULT 0.0,
        taxable_amount REAL NOT NULL,
        cgst_amount REAL NOT NULL,
        sgst_amount REAL NOT NULL,
        round_off REAL DEFAULT 0.0,
        net_total REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        medicine_id INTEGER NOT NULL,
        medicine_name TEXT NOT NULL,
        generic_name TEXT,
        category TEXT DEFAULT 'OTC',
        batch_id INTEGER,
        batch_no TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        hsn_code TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit TEXT NOT NULL,
        pack_size INTEGER DEFAULT 10,
        mrp REAL NOT NULL,
        rate REAL NOT NULL,
        discount_percent REAL DEFAULT 0.0,
        taxable_value REAL NOT NULL,
        gst_rate REAL NOT NULL,
        cgst_amount REAL NOT NULL,
        sgst_amount REAL NOT NULL,
        total REAL NOT NULL,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE CASCADE
      )
    ''');

    await _createScanProfiles(db);

    // Insert Default Settings
    await db.insert('settings', PharmacySettings().toMap());
  }

  // Settings
  Future<PharmacySettings> getSettings() async {
    final db = await instance.database;
    final result = await db.query('settings', where: 'id = ?', whereArgs: [1]);
    if (result.isNotEmpty) {
      return PharmacySettings.fromMap(result.first);
    }
    return PharmacySettings();
  }

  Future<void> updateSettings(PharmacySettings settings) async {
    final db = await instance.database;
    await db.insert(
      'settings',
      settings.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Medicines & Inventory
  Future<List<Medicine>> getMedicines({String? query, String? category}) async {
    final db = await instance.database;
    String sql = '''
      SELECT m.*, 
             COALESCE(SUM(b.stock_qty), 0) as total_stock,
             COUNT(b.id) as batch_count
      FROM medicines m
      LEFT JOIN batches b ON m.id = b.medicine_id
      WHERE 1=1
    ''';
    List<dynamic> args = [];

    if (query != null && query.trim().isNotEmpty) {
      sql +=
          ' AND (LOWER(m.name) LIKE ? OR LOWER(m.generic_name) LIKE ? OR LOWER(m.rack) LIKE ?)';
      args.addAll(List.filled(3, '%${query.trim().toLowerCase()}%'));
    }

    if (category != null && category != 'ALL') {
      sql += ' AND m.category = ?';
      args.add(category);
    }

    sql += ' GROUP BY m.id ORDER BY m.name ASC';

    final result = await db.rawQuery(sql, args);
    return result.map((json) => Medicine.fromMap(json)).toList();
  }

  Future<int> addMedicine(Medicine med) async {
    final db = await instance.database;
    return await db.insert('medicines', med.toMap());
  }

  Future<int> deleteMedicine(int id) async {
    final db = await instance.database;
    return await db.delete('medicines', where: 'id = ?', whereArgs: [id]);
  }

  // Batches
  Future<List<Batch>> getBatches(int medicineId) async {
    final db = await instance.database;
    // FEFO: sorted by earliest expiry date first
    final result = await db.query(
      'batches',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
      orderBy: 'expiry_date ASC',
    );
    return result.map((json) => Batch.fromMap(json)).toList();
  }

  Future<int> addBatch(Batch batch) async {
    batch.validate();
    final db = await instance.database;
    return await db.insert('batches', batch.toMap());
  }

  Future<int> updateBatch(Batch batch) async {
    batch.validate();
    final db = await instance.database;
    return await db.update(
      'batches',
      batch.toMap(),
      where: 'id = ?',
      whereArgs: [batch.id],
    );
  }

  Future<int> deleteBatch(int id) async {
    final db = await instance.database;
    return await db.delete('batches', where: 'id = ?', whereArgs: [id]);
  }

  Future<MedicineScanProfile> getMedicineScanProfile(int medicineId) async {
    final db = await database;
    final rows = await db.query(
      'medicine_scan_profiles',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
    );
    if (rows.isEmpty) return const MedicineScanProfile();
    return MedicineScanProfile(
      barcode: rows.single['barcode'] as String?,
      packageText: rows.single['package_text'] as String?,
    );
  }

  Future<void> saveMedicineScanProfile(
    int medicineId,
    MedicineScanProfile profile,
  ) async {
    final rawCode = profile.barcode?.trim() ?? '';
    final label = profile.packageText?.trim() ?? '';
    final key = medicineBarcodeKey(rawCode);
    if (rawCode.isNotEmpty && key == null) {
      throw const FormatException(
        'This barcode is too long or has an unsupported format.',
      );
    }
    final normalized = normalizePackageText(label);
    if (label.isNotEmpty &&
        (label.length > 120 ||
            normalized.length < 3 ||
            !RegExp('[a-z]').hasMatch(normalized))) {
      throw const FormatException(
        'Enter the printed brand and strength, up to 120 characters.',
      );
    }
    final db = await database;
    await db.transaction((txn) async {
      if (key != null) {
        final existing = await txn.query(
          'medicine_scan_profiles',
          columns: ['medicine_id'],
          where: 'barcode_key = ? AND medicine_id <> ?',
          whereArgs: [key, medicineId],
        );
        if (existing.isNotEmpty) {
          throw const FormatException(
            'This barcode is already linked to another medicine.',
          );
        }
      }
      const table = 'medicine_scan_profiles';
      if (key == null && label.isEmpty) {
        await txn.delete(
          table,
          where: 'medicine_id = ?',
          whereArgs: [medicineId],
        );
        return;
      }
      await txn.insert(table, {
        'medicine_id': medicineId,
        'barcode': rawCode.isEmpty ? null : rawCode,
        'barcode_key': key,
        'package_text': label.isEmpty ? null : label,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<MedicineScanCandidate>> getMedicineScanCatalog() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT m.id, m.name, m.generic_name, s.package_text
      FROM medicines m LEFT JOIN medicine_scan_profiles s ON s.medicine_id = m.id
      ORDER BY m.name COLLATE NOCASE, m.id
    ''');
    return [for (final row in rows) _scanCandidate(row)];
  }

  Future<MedicineScanCandidate?> findMedicineByBarcode(String barcode) async {
    final key = medicineBarcodeKey(barcode);
    if (key == null) return null;
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT m.id, m.name, m.generic_name, s.package_text
      FROM medicine_scan_profiles s JOIN medicines m ON m.id = s.medicine_id
      WHERE s.barcode_key = ?
    ''',
      [key],
    );
    return rows.isEmpty ? null : _scanCandidate(rows.single);
  }

  MedicineScanCandidate _scanCandidate(Map<String, Object?> row) =>
      MedicineScanCandidate(
        id: row['id'] as int,
        name: row['name'] as String,
        genericName: row['generic_name'] as String? ?? '',
        packageText: row['package_text'] as String?,
      );

  // POS Search (FEFO sorted)
  Future<List<Map<String, dynamic>>> searchPosInventory(
    String query, {
    int? medicineId,
  }) async {
    final db = await instance.database;
    final cleanQ = '%${query.toLowerCase().trim()}%';

    final filter = medicineId != null
        ? 'm.id = ?'
        : '(LOWER(m.name) LIKE ? OR LOWER(m.generic_name) LIKE ? OR LOWER(b.batch_no) LIKE ? OR LOWER(m.rack) LIKE ?)';
    final sql =
        '''
      SELECT m.id as medicine_id, m.name, m.generic_name, m.manufacturer, m.hsn_code,
             m.rack, m.category, m.default_gst_rate, m.unit, m.pack_size,
             b.id as batch_id, b.batch_no, b.expiry_date, b.mrp, b.sale_rate, b.stock_qty
      FROM medicines m
      JOIN batches b ON m.id = b.medicine_id
      WHERE b.stock_qty > 0 
        AND b.expiry_date >= ?
        AND $filter
      ORDER BY m.name ASC, b.expiry_date ASC, b.id ASC
    ''';

    final now = DateTime.now();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    return db.rawQuery(sql, [
      month,
      if (medicineId != null)
        medicineId
      else ...[
        cleanQ,
        cleanQ,
        cleanQ,
        cleanQ,
      ],
    ]);
  }

  // Create Invoice & Deduct Stock
  Future<Invoice> createInvoice(
    Invoice invoice,
    List<InvoiceItem> items,
  ) async {
    if (items.isEmpty) throw ArgumentError('Cannot save an empty invoice.');
    if (!invoice.discountAmount.isFinite ||
        invoice.discountAmount < 0 ||
        !invoice.netTotal.isFinite ||
        invoice.netTotal < 0) {
      throw ArgumentError('Invalid invoice totals or discount.');
    }
    final db = await instance.database;

    return await db.transaction((txn) async {
      // 1. Generate Invoice Number: INV-YYYYMMDD-XXXX
      final now = DateTime.now();
      final dateStr =
          "${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}";
      final countResult = await txn.rawQuery(
        "SELECT COALESCE(MAX(CAST(SUBSTR(invoice_no, 14) AS INTEGER)), 0) as count FROM invoices WHERE invoice_no LIKE ?",
        ['INV-$dateStr-%'],
      );
      final count = (countResult.first['count'] as int) + 1;
      final finalInvoiceNo = "INV-$dateStr-${count.toString().padLeft(4, '0')}";

      // 2. Insert Invoice
      final invMap = invoice.toMap();
      invMap['invoice_no'] = finalInvoiceNo;
      final invoiceId = await txn.insert('invoices', invMap);

      // 3. Insert Items & Decrement Batch Inventory
      for (var item in items) {
        if (item.batchId == null ||
            !item.quantity.isFinite ||
            item.quantity <= 0 ||
            item.quantity != item.quantity.roundToDouble()) {
          throw ArgumentError(
            'Select a batch and a positive whole stock quantity.',
          );
        }
        final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        final updated = await txn.rawUpdate(
          '''
            UPDATE batches 
            SET stock_qty = stock_qty - ?
            WHERE id = ? AND medicine_id = ? AND batch_no = ?
              AND stock_qty >= ? AND expiry_date >= ?
          ''',
          [
            item.quantity.toInt(),
            item.batchId,
            item.medicineId,
            item.batchNo,
            item.quantity,
            month,
          ],
        );
        if (updated != 1) {
          throw StateError(
            '${item.medicineName}: batch expired, removed, or insufficient stock. Refresh the cart.',
          );
        }
        await txn.insert('invoice_items', item.toMap(invoiceId));
      }

      // Return full completed invoice
      return Invoice(
        id: invoiceId,
        invoiceNo: finalInvoiceNo,
        invoiceDate: invoice.invoiceDate,
        customerName: invoice.customerName,
        customerPhone: invoice.customerPhone,
        doctorName: invoice.doctorName,
        doctorRegNo: invoice.doctorRegNo,
        paymentMode: invoice.paymentMode,
        subtotal: invoice.subtotal,
        discountAmount: invoice.discountAmount,
        taxableAmount: invoice.taxableAmount,
        cgstAmount: invoice.cgstAmount,
        sgstAmount: invoice.sgstAmount,
        roundOff: invoice.roundOff,
        netTotal: invoice.netTotal,
        items: items,
      );
    });
  }

  // Invoice History
  Future<List<Invoice>> getInvoices({int limit = 50}) async {
    final db = await instance.database;
    return db.transaction((txn) async {
      final invoices = await txn.query(
        'invoices',
        orderBy: 'id DESC',
        limit: limit,
      );
      if (invoices.isEmpty) return <Invoice>[];

      final rows = await txn.rawQuery(
        '''
        SELECT * FROM invoice_items
        WHERE invoice_id IN (SELECT id FROM invoices ORDER BY id DESC LIMIT ?)
        ORDER BY id ASC
      ''',
        [limit],
      );
      final itemsByInvoice = <int, List<InvoiceItem>>{};
      for (final row in rows) {
        final invoiceId = row['invoice_id'] as int;
        (itemsByInvoice[invoiceId] ??= []).add(InvoiceItem.fromMap(row));
      }
      return [
        for (final invoice in invoices)
          Invoice.fromMap(invoice, itemsByInvoice[invoice['id']] ?? const []),
      ];
    });
  }

  // Statutory Registers
  Future<List<Map<String, dynamic>>> getScheduleHReport() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT i.invoice_no, i.invoice_date, i.customer_name, i.customer_phone,
             i.doctor_name, i.doctor_reg_no,
             it.medicine_name, it.batch_no, it.expiry_date, it.quantity, it.unit, it.category
      FROM invoice_items it
      JOIN invoices i ON it.invoice_id = i.id
      WHERE it.category IN ('Schedule H', 'Schedule H1', 'Schedule X')
      ORDER BY i.id DESC LIMIT 200
    ''');
  }

  Future<List<Map<String, dynamic>>> getGstReport() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT it.hsn_code, it.gst_rate,
             SUM(it.taxable_value) as total_taxable,
             SUM(it.cgst_amount) as total_cgst,
             SUM(it.sgst_amount) as total_sgst,
             SUM(it.total) as total_value,
             COUNT(it.id) as item_count
      FROM invoice_items it
      GROUP BY it.hsn_code, it.gst_rate
      ORDER BY it.hsn_code ASC
    ''');
  }

  Future<Map<String, dynamic>> getExpiryReport() async {
    final db = await instance.database;
    final now = DateTime.now();
    final nowStr = "${now.year}-${now.month.toString().padLeft(2, '0')}";
    final in90Days = now.add(const Duration(days: 90));
    final in90Str =
        "${in90Days.year}-${in90Days.month.toString().padLeft(2, '0')}";

    final sql = '''
      SELECT b.*, m.name as medicine_name, m.generic_name, m.rack, m.category
      FROM batches b
      JOIN medicines m ON b.medicine_id = m.id
      WHERE b.stock_qty > 0
      ORDER BY b.expiry_date ASC
    ''';
    final rows = await db.rawQuery(sql);

    final expired = rows
        .where((r) => (r['expiry_date'] as String).compareTo(nowStr) < 0)
        .toList();
    final nearExpiry = rows.where((r) {
      final exp = r['expiry_date'] as String;
      return exp.compareTo(nowStr) >= 0 && exp.compareTo(in90Str) <= 0;
    }).toList();

    return {'expired': expired, 'near_expiry': nearExpiry};
  }
}
