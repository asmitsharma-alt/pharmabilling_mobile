class PharmacySettings {
  final String storeName;
  final String address;
  final String cityStatePin;
  final String phone;
  final String email;
  final String gstin;
  final String dlNo20b; // Form 20
  final String dlNo21b; // Form 21
  final String registeredPharmacist;
  final String upiId;
  final String terms;
  final String defaultPrintFormat; // '80mm', '58mm', or 'a4'
  final String printerMac;
  final String printerName;
  final String checkoutPrintMode; // 'thermal_auto', 'a4_preview', or 'ask'

  PharmacySettings({
    this.storeName = 'BAMBHOLA MEDICAL',
    this.address = 'Machhli Bhawan, Yashoda Nagar, PO-Sanhuli, PS-Chitragupat Nagar',
    this.cityStatePin = 'Khagaria, Bihar - 851205',
    this.phone = '+91 99737 27697, 7992359542',
    this.email = '',
    this.gstin = '', // Kept empty as requested
    this.dlNo20b = 'BR-KHA-191583', // Form 20 Retail
    this.dlNo21b = 'BR-KHA-191584', // Form 21 Retail
    this.registeredPharmacist = '',
    this.upiId = '9153283014@slc',
    this.terms = '1. Medicines once sold cannot be returned without original bill.\n2. Prescriptions mandatory for Schedule H & H1 drugs.\n3. Wish you speedy recovery!',
    this.defaultPrintFormat = '58mm',
    this.printerMac = '',
    this.printerName = '',
    this.checkoutPrintMode = 'thermal_auto',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': 1,
      'store_name': storeName,
      'address': address,
      'city_state_pin': cityStatePin,
      'phone': phone,
      'email': email,
      'gstin': gstin,
      'dl_no_20b': dlNo20b,
      'dl_no_21b': dlNo21b,
      'upi_id': upiId,
      'terms': terms,
      'default_print_format': defaultPrintFormat,
      'printer_mac': printerMac,
      'printer_name': printerName,
      'checkout_print_mode': checkoutPrintMode,
    };
  }

  factory PharmacySettings.fromMap(Map<String, dynamic> map) {
    return PharmacySettings(
      storeName: map['store_name'] ?? 'BAMBHOLA MEDICAL',
      address: map['address'] ?? 'Machhli Bhawan, Yashoda Nagar, PO-Sanhuli, PS-Chitragupat Nagar',
      cityStatePin: map['city_state_pin'] ?? 'Khagaria, Bihar - 851205',
      phone: map['phone'] ?? '+91 99737 27697, 7992359542',
      email: map['email'] ?? '',
      gstin: map['gstin'] ?? '',
      dlNo20b: map['dl_no_20b'] ?? 'BR-KHA-191583',
      dlNo21b: map['dl_no_21b'] ?? 'BR-KHA-191584',
      registeredPharmacist: map['registered_pharmacist'] ?? '',
      upiId: map['upi_id'] ?? '9153283014@slc',
      terms: map['terms'] ?? '1. Medicines once sold cannot be returned without bill.',
      defaultPrintFormat: map['default_print_format'] ?? '80mm',
      printerMac: map['printer_mac'] ?? '',
      printerName: map['printer_name'] ?? '',
      checkoutPrintMode: map['checkout_print_mode'] ?? 'thermal_auto',
    );
  }
}
