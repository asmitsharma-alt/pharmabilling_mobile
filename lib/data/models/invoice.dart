class Invoice {
  final int? id;
  final String invoiceNo;
  final String invoiceDate;
  final String customerName;
  final String customerPhone;
  final String doctorName;
  final String doctorRegNo;
  final String paymentMode; // Cash, UPI, Card, Due
  final double subtotal;
  final double discountAmount;
  final double taxableAmount;
  final double cgstAmount;
  final double sgstAmount;
  final double roundOff;
  final double netTotal;
  final List<InvoiceItem> items;

  Invoice({
    this.id,
    required this.invoiceNo,
    required this.invoiceDate,
    this.customerName = 'Counter Customer',
    this.customerPhone = '',
    this.doctorName = '',
    this.doctorRegNo = '',
    this.paymentMode = 'Cash',
    required this.subtotal,
    this.discountAmount = 0.0,
    required this.taxableAmount,
    required this.cgstAmount,
    required this.sgstAmount,
    this.roundOff = 0.0,
    required this.netTotal,
    this.items = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'invoice_no': invoiceNo,
      'invoice_date': invoiceDate,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'doctor_name': doctorName,
      'doctor_reg_no': doctorRegNo,
      'payment_mode': paymentMode,
      'subtotal': subtotal,
      'discount_amount': discountAmount,
      'taxable_amount': taxableAmount,
      'cgst_amount': cgstAmount,
      'sgst_amount': sgstAmount,
      'round_off': roundOff,
      'net_total': netTotal,
    };
  }

  factory Invoice.fromMap(
    Map<String, dynamic> map, [
    List<InvoiceItem> items = const [],
  ]) {
    return Invoice(
      id: map['id'],
      invoiceNo: map['invoice_no'] ?? '',
      invoiceDate: map['invoice_date'] ?? '',
      customerName: map['customer_name'] ?? 'Counter Customer',
      customerPhone: map['customer_phone'] ?? '',
      doctorName: map['doctor_name'] ?? '',
      doctorRegNo: map['doctor_reg_no'] ?? '',
      paymentMode: map['payment_mode'] ?? 'Cash',
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (map['discount_amount'] as num?)?.toDouble() ?? 0.0,
      taxableAmount: (map['taxable_amount'] as num?)?.toDouble() ?? 0.0,
      cgstAmount: (map['cgst_amount'] as num?)?.toDouble() ?? 0.0,
      sgstAmount: (map['sgst_amount'] as num?)?.toDouble() ?? 0.0,
      roundOff: (map['round_off'] as num?)?.toDouble() ?? 0.0,
      netTotal: (map['net_total'] as num?)?.toDouble() ?? 0.0,
      items: items,
    );
  }
}

class InvoiceItem {
  final int? id;
  final int? invoiceId;
  final int medicineId;
  final int? batchId;
  final String medicineName;
  final String genericName;
  final String category;
  final String batchNo;
  final String expiryDate;
  final String hsnCode;
  final double quantity; // Supports fractions for loose tablets
  final String unit;
  final int packSize;
  final double mrp;
  final double rate;
  final double discountPercent;
  final double taxableValue;
  final double gstRate;
  final double cgstAmount;
  final double sgstAmount;
  final double total;

  InvoiceItem({
    this.id,
    this.invoiceId,
    required this.medicineId,
    this.batchId,
    required this.medicineName,
    this.genericName = '',
    this.category = 'OTC',
    required this.batchNo,
    required this.expiryDate,
    this.hsnCode = '3004',
    required this.quantity,
    this.unit = 'Strip',
    this.packSize = 10,
    required this.mrp,
    required this.rate,
    this.discountPercent = 0.0,
    required this.taxableValue,
    required this.gstRate,
    required this.cgstAmount,
    required this.sgstAmount,
    required this.total,
  });

  Map<String, dynamic> toMap(int parentInvoiceId) {
    return {
      if (id != null) 'id': id,
      'invoice_id': parentInvoiceId,
      'medicine_id': medicineId,
      'medicine_name': medicineName,
      'generic_name': genericName,
      'category': category,
      'batch_id': batchId,
      'batch_no': batchNo,
      'expiry_date': expiryDate,
      'hsn_code': hsnCode,
      'quantity': quantity,
      'unit': unit,
      'pack_size': packSize,
      'mrp': mrp,
      'rate': rate,
      'discount_percent': discountPercent,
      'taxable_value': taxableValue,
      'gst_rate': gstRate,
      'cgst_amount': cgstAmount,
      'sgst_amount': sgstAmount,
      'total': total,
    };
  }

  factory InvoiceItem.fromMap(Map<String, dynamic> map) {
    return InvoiceItem(
      id: map['id'],
      invoiceId: map['invoice_id'],
      batchId: map['batch_id'],
      medicineId: map['medicine_id'] ?? 0,
      medicineName: map['medicine_name'] ?? '',
      genericName: map['generic_name'] ?? '',
      category: map['category'] ?? 'OTC',
      batchNo: map['batch_no'] ?? '',
      expiryDate: map['expiry_date'] ?? '',
      hsnCode: map['hsn_code'] ?? '3004',
      quantity: (map['quantity'] as num?)?.toDouble() ?? 1.0,
      unit: map['unit'] ?? 'Strip',
      packSize: (map['pack_size'] as num?)?.toInt() ?? 10,
      mrp: (map['mrp'] as num?)?.toDouble() ?? 0.0,
      rate: (map['rate'] as num?)?.toDouble() ?? 0.0,
      discountPercent: (map['discount_percent'] as num?)?.toDouble() ?? 0.0,
      taxableValue: (map['taxable_value'] as num?)?.toDouble() ?? 0.0,
      gstRate: (map['gst_rate'] as num?)?.toDouble() ?? 12.0,
      cgstAmount: (map['cgst_amount'] as num?)?.toDouble() ?? 0.0,
      sgstAmount: (map['sgst_amount'] as num?)?.toDouble() ?? 0.0,
      total: (map['total'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
