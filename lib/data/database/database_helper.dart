import 'package:sqflite/sqflite.dart' hide Batch;
import 'package:path/path.dart';
import '../models/medicine.dart';
import '../models/invoice.dart';
import '../models/settings.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('pharmacy.db');
    return _database!;
  }

  Future<String> getDbPath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'pharmacy.db');
  }

  Future<void> closeDb() async {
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
      version: 2,
      onCreate: _createDB,
      onOpen: (db) async {
        try {
          await db.execute("ALTER TABLE settings ADD COLUMN printer_mac TEXT DEFAULT ''");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE settings ADD COLUMN printer_name TEXT DEFAULT ''");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE settings ADD COLUMN checkout_print_mode TEXT DEFAULT 'thermal_auto'");
        } catch (_) {}
      },
    );
  }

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
    await db.update('settings', settings.toMap(), where: 'id = ?', whereArgs: [1]);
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
      sql += ' AND (LOWER(m.name) LIKE ? OR LOWER(m.generic_name) LIKE ?)';
      args.addAll(['%${query.toLowerCase()}%', '%${query.toLowerCase()}%']);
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
    await db.delete('batches', where: 'medicine_id = ?', whereArgs: [id]);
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
    final db = await instance.database;
    return await db.insert('batches', batch.toMap());
  }

  Future<int> updateBatch(Batch batch) async {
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

  // POS Search (FEFO sorted)
  Future<List<Map<String, dynamic>>> searchPosInventory(String query) async {
    final db = await instance.database;
    final cleanQ = '%${query.toLowerCase().trim()}%';

    final sql = '''
      SELECT m.id as medicine_id, m.name, m.generic_name, m.manufacturer, m.hsn_code,
             m.rack, m.category, m.default_gst_rate, m.unit, m.pack_size,
             b.id as batch_id, b.batch_no, b.expiry_date, b.mrp, b.sale_rate, b.stock_qty
      FROM medicines m
      JOIN batches b ON m.id = b.medicine_id
      WHERE b.stock_qty > 0 
        AND (LOWER(m.name) LIKE ? OR LOWER(m.generic_name) LIKE ? OR LOWER(b.batch_no) LIKE ?)
      ORDER BY m.name ASC, b.expiry_date ASC
    ''';

    return await db.rawQuery(sql, [cleanQ, cleanQ, cleanQ]);
  }

  // Create Invoice & Deduct Stock
  Future<Invoice> createInvoice(Invoice invoice, List<InvoiceItem> items) async {
    final db = await instance.database;

    return await db.transaction((txn) async {
      // 1. Generate Invoice Number: INV-YYYYMMDD-XXXX
      final now = DateTime.now();
      final dateStr = "${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}";
      final countResult = await txn.rawQuery(
        "SELECT COUNT(*) as count FROM invoices WHERE invoice_no LIKE ?",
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
        await txn.insert('invoice_items', item.toMap(invoiceId));

        if (item.batchId != null) {
          await txn.rawUpdate('''
            UPDATE batches 
            SET stock_qty = MAX(0, stock_qty - ?)
            WHERE id = ?
          ''', [item.quantity, item.batchId]);
        }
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
    final results = await db.query(
      'invoices',
      orderBy: 'id DESC',
      limit: limit,
    );

    List<Invoice> list = [];
    for (var row in results) {
      final invId = row['id'] as int;
      final itemRows = await db.query('invoice_items', where: 'invoice_id = ?', whereArgs: [invId]);
      final items = itemRows.map((it) => InvoiceItem.fromMap(it)).toList();
      list.add(Invoice.fromMap(row, items));
    }
    return list;
  }

  // Statutory Registers
  Future<List<Map<String, dynamic>>> getScheduleHReport() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT i.invoice_no, i.invoice_date, i.customer_name, i.customer_phone,
             i.doctor_name, i.doctor_reg_no,
             it.medicine_name, it.batch_no, it.expiry_date, it.quantity, it.unit, m.category
      FROM invoice_items it
      JOIN invoices i ON it.invoice_id = i.id
      JOIN medicines m ON it.medicine_id = m.id
      WHERE m.category IN ('Schedule H', 'Schedule H1', 'Schedule X')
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
    final in90Str = "${in90Days.year}-${in90Days.month.toString().padLeft(2, '0')}";

    final sql = '''
      SELECT b.*, m.name as medicine_name, m.generic_name, m.rack, m.category
      FROM batches b
      JOIN medicines m ON b.medicine_id = m.id
      WHERE b.stock_qty > 0
      ORDER BY b.expiry_date ASC
    ''';
    final rows = await db.rawQuery(sql);

    final expired = rows.where((r) => (r['expiry_date'] as String).compareTo(nowStr) <= 0).toList();
    final nearExpiry = rows.where((r) {
      final exp = r['expiry_date'] as String;
      return exp.compareTo(nowStr) > 0 && exp.compareTo(in90Str) <= 0;
    }).toList();

    return {'expired': expired, 'near_expiry': nearExpiry};
  }
}

