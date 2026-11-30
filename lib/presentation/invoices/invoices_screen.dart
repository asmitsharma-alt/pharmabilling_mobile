import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/invoice.dart';
import '../../data/models/settings.dart';
import '../../data/services/pdf_invoice_service.dart';
import '../../data/services/thermal_printer_service.dart';
import '../widgets/double_bezel_card.dart';

class InvoicesScreen extends StatefulWidget {
  final bool active;
  const InvoicesScreen({super.key, this.active = true});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  List<Invoice> _invoices = [];
  PharmacySettings _settings = PharmacySettings();
  bool _isLoading = true;

  @override
  void didUpdateWidget(covariant InvoicesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _loadData();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final invs = await DatabaseHelper.instance.getInvoices();
    final s = await DatabaseHelper.instance.getSettings();
    if (mounted) {
      setState(() {
        _invoices = invs;
        _settings = s;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text("Invoice Ledger & History", style: AppTypography.title),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _invoices.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 54,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "No Invoices Recorded Yet",
                    style: AppTypography.subtitle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Completed sales will appear here for reprint and audit.",
                    style: AppTypography.caption,
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _invoices.length,
              itemBuilder: (ctx, i) {
                final inv = _invoices[i];
                return DoubleBezelCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            inv.invoiceNo,
                            style: AppTypography.subtitle.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cardOuterBezel,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              inv.paymentMode,
                              style: AppTypography.caption.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Date: ${inv.invoiceDate}",
                        style: AppTypography.caption,
                      ),
                      Text(
                        "Patient: ${inv.customerName} (${inv.customerPhone.isNotEmpty ? inv.customerPhone : 'OTC'})",
                        style: AppTypography.body,
                      ),
                      if (inv.doctorName.isNotEmpty)
                        Text(
                          "Prescribed By: Dr. ${inv.doctorName}",
                          style: AppTypography.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Total Amount",
                                style: AppTypography.caption,
                              ),
                              Text(
                                "₹${inv.netTotal.toStringAsFixed(2)}",
                                style: AppTypography.tabularLarge.copyWith(
                                  fontSize: 20,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              if (_settings.printerMac.isNotEmpty) ...[
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final res =
                                        await ThermalPrinterService.printInvoice(
                                          inv,
                                          _settings,
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(res.message),
                                          backgroundColor: res.success
                                              ? AppColors.accentSuccess
                                              : AppColors.accentDanger,
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.receipt_long,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    "Thermal",
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              ElevatedButton.icon(
                                onPressed: () =>
                                    PdfInvoiceService.printOrShareInvoice(
                                      inv,
                                      _settings,
                                    ),
                                icon: const Icon(
                                  Icons.picture_as_pdf,
                                  size: 15,
                                ),
                                label: const Text(
                                  "A4 PDF",
                                  style: TextStyle(fontSize: 12),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.accentSuccess,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  elevation: 0,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
