class Medicine {
  final int? id;
  final String name;
  final String genericName;
  final String manufacturer;
  final String hsnCode;
  final String rack;
  final String category; // OTC, Schedule H, Schedule H1, Schedule X
  final double defaultGstRate;
  final String unit; // Strip, Bottle, Tube
  final int packSize; // e.g. 10 tabs per strip
  final int minStockAlert;
  final int totalStock;
  final int batchCount;

  Medicine({
    this.id,
    required this.name,
    this.genericName = '',
    this.manufacturer = '',
    this.hsnCode = '3004',
    this.rack = '',
    this.category = 'OTC',
    this.defaultGstRate = 12.0,
    this.unit = 'Strip',
    this.packSize = 10,
    this.minStockAlert = 10,
    this.totalStock = 0,
    this.batchCount = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'generic_name': genericName,
      'manufacturer': manufacturer,
      'hsn_code': hsnCode,
      'rack': rack,
      'category': category,
      'default_gst_rate': defaultGstRate,
      'unit': unit,
      'pack_size': packSize,
      'min_stock_alert': minStockAlert,
    };
  }

  factory Medicine.fromMap(Map<String, dynamic> map) {
    return Medicine(
      id: map['id'],
      name: map['name'] ?? '',
      genericName: map['generic_name'] ?? '',
      manufacturer: map['manufacturer'] ?? '',
      hsnCode: map['hsn_code'] ?? '3004',
      rack: map['rack'] ?? '',
      category: map['category'] ?? 'OTC',
      defaultGstRate: (map['default_gst_rate'] as num?)?.toDouble() ?? 12.0,
      unit: map['unit'] ?? 'Strip',
      packSize: (map['pack_size'] as num?)?.toInt() ?? 10,
      minStockAlert: (map['min_stock_alert'] as num?)?.toInt() ?? 10,
      totalStock: (map['total_stock'] as num?)?.toInt() ?? 0,
      batchCount: (map['batch_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class Batch {
  final int? id;
  final int medicineId;
  final String batchNo;
  final String expiryDate; // YYYY-MM
  final double mrp;
  final double purchaseRate;
  final double saleRate;
  final int stockQty;
  final String? medicineName;
  final String? category;
  final String? unit;

  Batch({
    this.id,
    required this.medicineId,
    required this.batchNo,
    required this.expiryDate,
    required this.mrp,
    this.purchaseRate = 0.0,
    required this.saleRate,
    required this.stockQty,
    this.medicineName,
    this.category,
    this.unit,
  });

  void validate() {
    if (batchNo.trim().isEmpty ||
        !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(expiryDate)) {
      throw ArgumentError('Enter a batch number and expiry in YYYY-MM format.');
    }
    if (!mrp.isFinite ||
        !saleRate.isFinite ||
        !purchaseRate.isFinite ||
        mrp <= 0 ||
        saleRate < 0 ||
        purchaseRate < 0 ||
        saleRate > mrp ||
        stockQty < 0) {
      throw ArgumentError(
        'Enter valid non-negative stock and prices; sale rate cannot exceed MRP.',
      );
    }
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'medicine_id': medicineId,
      'batch_no': batchNo,
      'expiry_date': expiryDate,
      'mrp': mrp,
      'purchase_rate': purchaseRate,
      'sale_rate': saleRate,
      'stock_qty': stockQty,
    };
  }

  factory Batch.fromMap(Map<String, dynamic> map) {
    return Batch(
      id: map['id'],
      medicineId: map['medicine_id'] ?? 0,
      batchNo: map['batch_no'] ?? '',
      expiryDate: map['expiry_date'] ?? '',
      mrp: (map['mrp'] as num?)?.toDouble() ?? 0.0,
      purchaseRate: (map['purchase_rate'] as num?)?.toDouble() ?? 0.0,
      saleRate: (map['sale_rate'] as num?)?.toDouble() ?? 0.0,
      stockQty: (map['stock_qty'] as num?)?.toInt() ?? 0,
      medicineName: map['medicine_name'],
      category: map['category'],
      unit: map['unit'],
    );
  }
}
