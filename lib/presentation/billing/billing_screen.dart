import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/invoice.dart';
import '../../data/models/settings.dart';
import '../../data/services/pdf_invoice_service.dart';
import '../../data/services/thermal_printer_service.dart';
import '../scanning/medicine_scanner_screen.dart';
import '../widgets/double_bezel_card.dart';
import '../widgets/haptic_pill_button.dart';
import '../widgets/schedule_badge.dart';

class BillingScreen extends StatefulWidget {
  final bool active;
  const BillingScreen({super.key, this.active = true});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final TextEditingController _custNameCtrl = TextEditingController();
  final TextEditingController _custPhoneCtrl = TextEditingController();
  final TextEditingController _docNameCtrl = TextEditingController();
  final TextEditingController _docRegCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController(text: '0');

  List<InvoiceItem> _cartItems = [];
  String _selectedPaymentMode = 'Cash';
  PharmacySettings _settings = PharmacySettings();
  bool _isLoading = true;
  bool _checkingOut = false;

  @override
  void dispose() {
    for (final controller in [
      _custNameCtrl,
      _custPhoneCtrl,
      _docNameCtrl,
      _docRegCtrl,
      _discountCtrl,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final s = await DatabaseHelper.instance.getSettings();
    if (mounted) {
      setState(() {
        _settings = s;
        _isLoading = false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant BillingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _loadSettings();
  }

  bool get _hasScheduleHDrug => _cartItems.any(
    (item) =>
        item.category == 'Schedule H' ||
        item.category == 'Schedule H1' ||
        item.category == 'Schedule X',
  );

  double get _subtotal =>
      _cartItems.fold(0.0, (sum, it) => sum + (it.quantity * it.rate));
  double get _taxableTotal =>
      _cartItems.fold(0.0, (sum, it) => sum + it.taxableValue);
  double get _cgstTotal =>
      _cartItems.fold(0.0, (sum, it) => sum + it.cgstAmount);
  double get _sgstTotal =>
      _cartItems.fold(0.0, (sum, it) => sum + it.sgstAmount);
  double get _billDiscount {
    final value = double.tryParse(_discountCtrl.text) ?? 0.0;
    return value.isFinite
        ? value.clamp(0.0, _taxableTotal + _cgstTotal + _sgstTotal).toDouble()
        : 0.0;
  }

  double get _rawGrandTotal =>
      _taxableTotal + _cgstTotal + _sgstTotal - _billDiscount;
  double get _netTotal =>
      _rawGrandTotal > 0 ? _rawGrandTotal.roundToDouble() : 0.0;
  double get _roundOff =>
      double.parse((_netTotal - _rawGrandTotal).toStringAsFixed(2));

  Future<void> _openMedicineScanner() async {
    if (_checkingOut) return;
    final scan = await Navigator.of(context).push<MedicineScanResult>(
      MaterialPageRoute(builder: (_) => const MedicineScannerScreen()),
    );
    if (!mounted || scan?.medicine == null) return;
    final medicine = scan!.medicine!;
    _openSearchMedicineModal(
      medicineId: medicine.id,
      medicineName: medicine.name,
    );
  }

  void _openSearchMedicineModal({int? medicineId, String? medicineName}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _MedicineSearchSheet(
        medicineId: medicineId,
        medicineName: medicineName,
        onItemSelected: (item) {
          setState(() {
            final existingIdx = _cartItems.indexWhere(
              (x) => x.batchId == item.batchId,
            );
            if (existingIdx != -1) {
              final curr = _cartItems[existingIdx];
              _updateCartItemQty(existingIdx, curr.quantity + 1);
            } else {
              _cartItems.add(item);
            }
          });
        },
      ),
    );
  }

  void _updateCartItemQty(int index, double newQty) {
    if (newQty <= 0) {
      setState(() => _cartItems.removeAt(index));
      return;
    }
    final it = _cartItems[index];
    final sub = newQty * it.rate;
    final disc = (sub * it.discountPercent) / 100.0;
    final taxable = sub - disc;
    final cgst = (taxable * (it.gstRate / 2.0)) / 100.0;
    final sgst = (taxable * (it.gstRate / 2.0)) / 100.0;
    final tot = taxable + cgst + sgst;

    setState(() {
      _cartItems[index] = InvoiceItem(
        medicineId: it.medicineId,
        batchId: it.batchId,
        medicineName: it.medicineName,
        genericName: it.genericName,
        category: it.category,
        batchNo: it.batchNo,
        expiryDate: it.expiryDate,
        hsnCode: it.hsnCode,
        quantity: newQty,
        unit: it.unit,
        packSize: it.packSize,
        mrp: it.mrp,
        rate: it.rate,
        discountPercent: it.discountPercent,
        taxableValue: double.parse(taxable.toStringAsFixed(2)),
        gstRate: it.gstRate,
        cgstAmount: double.parse(cgst.toStringAsFixed(2)),
        sgstAmount: double.parse(sgst.toStringAsFixed(2)),
        total: double.parse(tot.toStringAsFixed(2)),
      );
    });
  }

  void _showUpiQrSheet() {
    if (_checkingOut || _cartItems.isEmpty) return;
    if (_settings.upiId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Set your UPI ID in Settings before collecting UPI payment.',
          ),
        ),
      );
      return;
    }
    final upiUrl =
        "upi://pay?pa=${_settings.upiId}&pn=${Uri.encodeComponent(_settings.storeName)}&am=${_netTotal.toStringAsFixed(2)}&cu=INR";

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text("Scan to Pay with Any UPI App", style: AppTypography.title),
            const SizedBox(height: 4),
            Text("GPay • PhonePe • Paytm • BHIM", style: AppTypography.caption),
            const SizedBox(height: 16),
            QrImageView(data: upiUrl, version: QrVersions.auto, size: 200.0),
            const SizedBox(height: 12),
            Text(
              "₹${_netTotal.toStringAsFixed(2)}",
              style: AppTypography.tabularLarge,
            ),
            const SizedBox(height: 8),
            Text("UPI ID: ${_settings.upiId}", style: AppTypography.caption),
            const SizedBox(height: 16),
            HapticPillButton(
              label: "Payment Received",
              onPressed: () {
                Navigator.pop(ctx);
                _processCheckout();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processCheckout() async {
    if (_checkingOut) return;
    if (_cartItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cart is empty. Add medicines first.')),
      );
      return;
    }

    setState(() => _checkingOut = true);
    try {
      if (_hasScheduleHDrug && _docNameCtrl.text.trim().isEmpty) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('⚠️ Prescribing Doctor Required'),
            content: const Text(
              'This bill contains Schedule H / H1 drugs without a recorded Doctor Name. Proceeding violates drug compliance records. Continue anyway?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Proceed'),
              ),
            ],
          ),
        );
        if (proceed != true) return;
      }
      if (!mounted) return;

      final invoice = Invoice(
        invoiceNo: '',
        invoiceDate: DateTime.now().toString().substring(0, 19),
        customerName: _custNameCtrl.text.trim().isNotEmpty
            ? _custNameCtrl.text.trim()
            : 'Counter Customer',
        customerPhone: _custPhoneCtrl.text.trim(),
        doctorName: _docNameCtrl.text.trim(),
        doctorRegNo: _docRegCtrl.text.trim(),
        paymentMode: _selectedPaymentMode,
        subtotal: _subtotal,
        discountAmount: _billDiscount,
        taxableAmount: _taxableTotal,
        cgstAmount: _cgstTotal,
        sgstAmount: _sgstTotal,
        roundOff: _roundOff,
        netTotal: _netTotal,
        items: _cartItems,
      );

      final savedInvoice = await DatabaseHelper.instance.createInvoice(
        invoice,
        _cartItems,
      );
      if (!mounted) return;
      HapticFeedback.heavyImpact();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Invoice ${savedInvoice.invoiceNo} saved!"),
            backgroundColor: AppColors.accentSuccess,
          ),
        );
      }

      // Reset cart
      setState(() {
        _cartItems = [];
        _custNameCtrl.clear();
        _custPhoneCtrl.clear();
        _docNameCtrl.clear();
        _docRegCtrl.clear();
        _discountCtrl.text = '0';
      });

      // Reload fresh settings before printing
      _settings = await DatabaseHelper.instance.getSettings();
      if (!mounted) return;

      // Dispatch printing based on user preference
      if (_settings.checkoutPrintMode == 'thermal_auto' &&
          _settings.printerMac.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 12),
                  Text("Auto-printing thermal receipt..."),
                ],
              ),
              duration: Duration(seconds: 2),
            ),
          );
        }

        final result = await ThermalPrinterService.printInvoice(
          savedInvoice,
          _settings,
        );
        if (mounted) {
          if (result.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(result.message),
                backgroundColor: AppColors.accentSuccess,
              ),
            );
          } else {
            _showPrintFallbackDialog(savedInvoice, result.message);
          }
        }
      } else if (_settings.checkoutPrintMode == 'ask') {
        _showPrintChoiceDialog(savedInvoice);
      } else {
        // Default A4 PDF preview & share
        await PdfInvoiceService.printOrShareInvoice(savedInvoice, _settings);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _cartItems.isEmpty
                  ? 'Invoice saved, but printing failed. Reprint it from Invoices. $e'
                  : 'Invoice could not be saved: $e',
            ),
            backgroundColor: AppColors.accentDanger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  void _showPrintFallbackDialog(Invoice invoice, String errorMsg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.print_disabled, color: AppColors.accentWarning),
            SizedBox(width: 8),
            Text("Thermal Print Issue"),
          ],
        ),
        content: Text(
          "$errorMsg\n\nWould you like to retry printing, or open the A4 PDF preview to print/share?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Dismiss"),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ThermalPrinterService.printInvoice(
                invoice,
                _settings,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.message),
                    backgroundColor: res.success
                        ? AppColors.accentSuccess
                        : AppColors.accentDanger,
                  ),
                );
              }
            },
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text("Retry Thermal"),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await PdfInvoiceService.printOrShareInvoice(invoice, _settings);
            },
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text("Open A4 PDF"),
          ),
        ],
      ),
    );
  }

  void _showPrintChoiceDialog(Invoice invoice) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Invoice Saved - Print Option"),
        content: Text(
          "Invoice ${invoice.invoiceNo} saved successfully. Select printing method:",
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ThermalPrinterService.printInvoice(
                invoice,
                _settings,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.message),
                    backgroundColor: res.success
                        ? AppColors.accentSuccess
                        : AppColors.accentDanger,
                  ),
                );
              }
            },
            icon: const Icon(Icons.receipt_long, size: 16),
            label: Text("Thermal (${_settings.defaultPrintFormat})"),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await PdfInvoiceService.printOrShareInvoice(invoice, _settings);
            },
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text("A4 PDF Preview"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _settings.storeName,
              style: AppTypography.title.copyWith(fontSize: 18),
            ),
            Text(
              "DL: ${_settings.dlNo20b} | GSTIN: ${_settings.gstin}",
              style: AppTypography.caption.copyWith(fontSize: 10),
            ),
          ],
        ),
        actions: [
          if (MedicineScannerScreen.supported)
            IconButton(
              icon: const Icon(Icons.qr_code_scanner, color: AppColors.primary),
              tooltip: 'Scan medicine',
              onPressed: _openMedicineScanner,
            ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _checkingOut,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Regulatory Schedule Alert
              if (_hasScheduleHDrug && _docNameCtrl.text.trim().isEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.accentDanger,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "Schedule H/H1 drugs in cart. Doctor Name & Reg. No. required.",
                          style: TextStyle(
                            color: AppColors.accentDanger,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Patient & Doctor Information Card
              DoubleBezelCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _custNameCtrl,
                            style: AppTypography.body,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: "Patient / Customer Name",
                              labelStyle: AppTypography.caption,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _custPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: AppTypography.body,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: "Mobile Number",
                              labelStyle: AppTypography.caption,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _docNameCtrl,
                            style: AppTypography.body,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: "Doctor Name",
                              labelStyle: AppTypography.caption,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _docRegCtrl,
                            style: AppTypography.body,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: "Doctor Reg. No.",
                              labelStyle: AppTypography.caption,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Cart Header with Search Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Billed Items (${_cartItems.length})",
                    style: AppTypography.subtitle,
                  ),
                  ElevatedButton.icon(
                    onPressed: _openSearchMedicineModal,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text("Add Medicine"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Cart Items List
              if (_cartItems.isEmpty)
                DoubleBezelCard(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.medication_liquid_outlined,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Cart is Empty",
                          style: AppTypography.subtitle.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Search by name or use Scan to read a barcode or medicine pack.",
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ..._cartItems.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  return DoubleBezelCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.medicineName,
                                      style: AppTypography.subtitle.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  ScheduleBadge(category: item.category),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Batch: ${item.batchNo} • Exp: ${item.expiryDate} • GST ${item.gstRate}%",
                                style: AppTypography.caption,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Rate: ₹${item.rate.toStringAsFixed(2)} / ${item.unit}",
                                style: AppTypography.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Quantity selector
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                size: 22,
                                color: AppColors.textMuted,
                              ),
                              onPressed: () =>
                                  _updateCartItemQty(idx, item.quantity - 1),
                            ),
                            Text(
                              "${item.quantity}",
                              style: AppTypography.tabularPrice,
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.add_circle_outline,
                                size: 22,
                                color: AppColors.primary,
                              ),
                              onPressed: () =>
                                  _updateCartItemQty(idx, item.quantity + 1),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "₹${item.total.toStringAsFixed(2)}",
                          style: AppTypography.tabularPrice,
                        ),
                      ],
                    ),
                  );
                }),

              const SizedBox(height: 16),

              // Summary Totals Card
              DoubleBezelCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _summaryRow(
                      "Gross Subtotal",
                      "₹${_subtotal.toStringAsFixed(2)}",
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      "Taxable Value",
                      "₹${_taxableTotal.toStringAsFixed(2)}",
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      "CGST (Central)",
                      "₹${_cgstTotal.toStringAsFixed(2)}",
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      "SGST (State)",
                      "₹${_sgstTotal.toStringAsFixed(2)}",
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      "Round Off",
                      "₹${_roundOff.toStringAsFixed(2)}",
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Net Payable", style: AppTypography.title),
                        Text(
                          "₹${_netTotal.toStringAsFixed(2)}",
                          style: AppTypography.tabularLarge,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Payment Mode Selector
              Text(
                "Payment Method",
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: ['Cash', 'UPI', 'Card', 'Due'].map((mode) {
                  final isSelected = _selectedPaymentMode == mode;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: isSelected
                              ? AppColors.primary
                              : Colors.white,
                          foregroundColor: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: () {
                          setState(() => _selectedPaymentMode = mode);
                          if (mode == 'UPI' && _cartItems.isNotEmpty) {
                            _showUpiQrSheet();
                          }
                        },
                        child: Text(
                          mode,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Primary Checkout Button
              HapticPillButton(
                label: _checkingOut
                    ? 'Saving invoice...'
                    : "Checkout & Print Invoice (₹${_netTotal.toStringAsFixed(0)})",
                trailingIcon: Icons.arrow_forward_rounded,
                onPressed: () {
                  if (_selectedPaymentMode == 'UPI') {
                    _showUpiQrSheet();
                  } else {
                    _processCheckout();
                  }
                },
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.body.copyWith(fontSize: 12)),
        Text(
          value,
          style: AppTypography.tabularPrice.copyWith(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

// Medicine Search Bottom Sheet
class _MedicineSearchSheet extends StatefulWidget {
  final ValueChanged<InvoiceItem> onItemSelected;
  final int? medicineId;
  final String? medicineName;

  const _MedicineSearchSheet({
    required this.onItemSelected,
    this.medicineId,
    this.medicineName,
  });

  @override
  State<_MedicineSearchSheet> createState() => _MedicineSearchSheetState();
}

class _MedicineSearchSheetState extends State<_MedicineSearchSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;
  bool _loadFailed = false;
  int _searchGeneration = 0;
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _doSearch('');
  }

  Future<void> _doSearch(String q) async {
    final generation = ++_searchGeneration;
    setState(() {
      _searching = true;
      _loadFailed = false;
    });
    try {
      final res = await DatabaseHelper.instance.searchPosInventory(
        q,
        medicineId: widget.medicineId,
      );
      if (mounted && generation == _searchGeneration) {
        setState(() {
          _results = res;
          _searching = false;
        });
      }
    } catch (_) {
      if (mounted && generation == _searchGeneration) {
        setState(() {
          _searching = false;
          _loadFailed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          if (widget.medicineId != null) ...[
            Text(
              widget.medicineName ?? 'Scanned medicine',
              style: AppTypography.title,
            ),
            const SizedBox(height: 4),
            const Text('Confirm the medicine and select its batch.'),
          ] else
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              style: AppTypography.body,
              decoration: InputDecoration(
                hintText: "Search Brand, Salt (Paracetamol), or Batch...",
                prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: AppColors.cardOuterBezel,
              ),
              onChanged: (query) {
                _searchDebounce?.cancel();
                _searchGeneration++;
                _searchDebounce = Timer(
                  const Duration(milliseconds: 150),
                  () => _doSearch(query),
                );
              },
            ),
          const SizedBox(height: 14),
          Expanded(
            child: _searching
                ? const Center(child: CircularProgressIndicator())
                : _loadFailed
                ? Center(
                    child: TextButton(
                      onPressed: () => _doSearch(_searchCtrl.text),
                      child: const Text('Could not load stock. Retry.'),
                    ),
                  )
                : _results.isEmpty
                ? Center(
                    child: Text(
                      widget.medicineId == null
                          ? 'No medicines found in stock'
                          : 'No unexpired batches in stock for this medicine.',
                      style: AppTypography.body,
                    ),
                  )
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (ctx, i) {
                      final item = _results[i];
                      final cat = item['category'] as String? ?? 'OTC';
                      final rate = (item['sale_rate'] as num).toDouble();
                      final mrp = (item['mrp'] as num).toDouble();
                      final gst = (item['default_gst_rate'] as num).toDouble();

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item['name'],
                                style: AppTypography.subtitle,
                              ),
                            ),
                            ScheduleBadge(category: cat),
                          ],
                        ),
                        subtitle: Text(
                          "${item['generic_name'] ?? ''}\nBatch: ${item['batch_no']} • Exp: ${item['expiry_date']} • Stock: ${item['stock_qty']} ${item['unit']}",
                          style: AppTypography.caption,
                        ),
                        trailing: Text(
                          "₹${rate.toStringAsFixed(2)}",
                          style: AppTypography.tabularPrice,
                        ),
                        onTap: () {
                          final sub = 1.0 * rate;
                          final cgst = (sub * (gst / 2.0)) / 100.0;
                          final sgst = (sub * (gst / 2.0)) / 100.0;
                          final tot = sub + cgst + sgst;

                          widget.onItemSelected(
                            InvoiceItem(
                              medicineId: item['medicine_id'],
                              batchId: item['batch_id'],
                              medicineName: item['name'],
                              genericName: item['generic_name'] ?? '',
                              category: cat,
                              batchNo: item['batch_no'],
                              expiryDate: item['expiry_date'],
                              hsnCode: item['hsn_code'] ?? '3004',
                              quantity: 1.0,
                              unit: item['unit'] ?? 'Strip',
                              packSize:
                                  (item['pack_size'] as num?)?.toInt() ?? 10,
                              mrp: mrp,
                              rate: rate,
                              taxableValue: double.parse(
                                sub.toStringAsFixed(2),
                              ),
                              gstRate: gst,
                              cgstAmount: double.parse(cgst.toStringAsFixed(2)),
                              sgstAmount: double.parse(sgst.toStringAsFixed(2)),
                              total: double.parse(tot.toStringAsFixed(2)),
                            ),
                          );
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
