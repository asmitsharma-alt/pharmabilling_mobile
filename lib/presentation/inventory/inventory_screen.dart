import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/medicine.dart';
import '../scanning/medicine_scan_setup_screen.dart';
import '../widgets/double_bezel_card.dart';
import '../widgets/haptic_pill_button.dart';
import '../widgets/schedule_badge.dart';

class InventoryScreen extends StatefulWidget {
  final bool active;
  const InventoryScreen({super.key, this.active = true});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Medicine> _medicines = [];
  String _selectedCategory = 'ALL';
  String _searchQuery = '';
  bool _isLoading = true;
  int _loadGeneration = 0;
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant InventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _loadMedicines();
  }

  @override
  void initState() {
    super.initState();
    _loadMedicines();
  }

  Future<void> _loadMedicines() async {
    if (!mounted) return;
    _searchDebounce?.cancel();
    final generation = ++_loadGeneration;
    setState(() => _isLoading = true);
    final meds = await DatabaseHelper.instance.getMedicines(
      query: _searchQuery,
      category: _selectedCategory,
    );
    if (mounted && generation == _loadGeneration) {
      setState(() {
        _medicines = meds;
        _isLoading = false;
      });
    }
  }

  bool _isExpired(String exp) {
    try {
      final parts = exp.split('-');
      if (parts.length >= 2) {
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final expiresAt = DateTime(year, month + 1);
        return !DateTime.now().isBefore(expiresAt);
      }
    } catch (_) {}
    return false;
  }

  Future<void> _openScanSetup(Medicine medicine) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MedicineScanSetupScreen(medicine: medicine),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Scan setup saved.')));
    }
  }

  void _confirmDeleteMedicine(Medicine med) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Medicine?"),
        content: Text(
          "Are you sure you want to delete '${med.name}'?\nThis will also remove all its batch and stock records.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              if (med.id != null) {
                await DatabaseHelper.instance.deleteMedicine(med.id!);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Deleted ${med.name}"),
                      backgroundColor: AppColors.accentDanger,
                    ),
                  );
                }
                _loadMedicines();
              }
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  void _openAddMedicineSheet() {
    final nameCtrl = TextEditingController();
    final genericCtrl = TextEditingController();
    final mfgCtrl = TextEditingController();
    final hsnCtrl = TextEditingController(text: '3004');
    final rackCtrl = TextEditingController();
    String category = 'OTC';
    double gstRate = 12.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text("+ Add Medicine to Master", style: AppTypography.title),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: "Brand Name (e.g. Dolo 650)",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: genericCtrl,
                  decoration: InputDecoration(
                    labelText: "Generic Salt Composition",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: mfgCtrl,
                        decoration: InputDecoration(
                          labelText: "Manufacturer",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: hsnCtrl,
                        decoration: InputDecoration(
                          labelText: "HSN Code",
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
                      child: DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: InputDecoration(
                          labelText: "Category",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        items:
                            ['OTC', 'Schedule H', 'Schedule H1', 'Schedule X']
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(
                                      c,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                )
                                .toList(),
                        onChanged: (v) => setSheetState(() => category = v!),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<double>(
                        initialValue: gstRate,
                        decoration: InputDecoration(
                          labelText: "GST %",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        items: [0.0, 5.0, 12.0, 18.0]
                            .map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text("$r%"),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setSheetState(() => gstRate = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                HapticPillButton(
                  label: "Save Medicine",
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final navigator = Navigator.of(ctx);
                    await DatabaseHelper.instance.addMedicine(
                      Medicine(
                        name: nameCtrl.text.trim(),
                        genericName: genericCtrl.text.trim(),
                        manufacturer: mfgCtrl.text.trim(),
                        hsnCode: hsnCtrl.text.trim(),
                        rack: rackCtrl.text.trim(),
                        category: category,
                        defaultGstRate: gstRate,
                      ),
                    );
                    navigator.pop();
                    _loadMedicines();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openAddBatchSheet(Medicine med, [VoidCallback? onBatchAdded]) {
    final batchCtrl = TextEditingController();
    final expiryCtrl = TextEditingController(
      text:
          '${DateTime.now().year + 1}-${DateTime.now().month.toString().padLeft(2, '0')}',
    );
    final mrpCtrl = TextEditingController();
    final rateCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '50');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text("+ Add Batch: ${med.name}", style: AppTypography.title),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: batchCtrl,
                      decoration: InputDecoration(
                        labelText: "Batch Number",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: expiryCtrl,
                      decoration: InputDecoration(
                        labelText: "Expiry (YYYY-MM)",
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
                      controller: mrpCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: "MRP (₹)",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: rateCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: "Sale Rate (₹)",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: "Opening Stock Quantity (${med.unit})",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              HapticPillButton(
                label: "Add Stock Batch",
                onPressed: () async {
                  final navigator = Navigator.of(ctx);
                  try {
                    final mrp = double.tryParse(mrpCtrl.text.trim());
                    final rate = rateCtrl.text.trim().isEmpty
                        ? mrp
                        : double.tryParse(rateCtrl.text.trim());
                    final quantity = int.tryParse(qtyCtrl.text.trim());
                    if (mrp == null || rate == null || quantity == null) {
                      throw ArgumentError(
                        'Enter numeric prices and a whole stock quantity.',
                      );
                    }
                    await DatabaseHelper.instance.addBatch(
                      Batch(
                        medicineId: med.id!,
                        batchNo: batchCtrl.text.trim(),
                        expiryDate: expiryCtrl.text.trim(),
                        mrp: mrp,
                        saleRate: rate,
                        stockQty: quantity,
                      ),
                    );
                    if (!ctx.mounted) return;
                    navigator.pop();
                    onBatchAdded?.call();
                    _loadMedicines();
                  } catch (error) {
                    if (!ctx.mounted) return;
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text('Could not add stock: $error')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openViewBatchesSheet(Medicine med) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => FutureBuilder<List<Batch>>(
          future: DatabaseHelper.instance.getBatches(med.id!),
          builder: (ctx, snapshot) {
            final batches = snapshot.data ?? [];
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Batches: ${med.name}",
                              style: AppTypography.title,
                            ),
                            Text(
                              "${med.genericName} • Total: ${med.totalStock} ${med.unit}",
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          _openAddBatchSheet(med, () {
                            setSheetState(() {});
                          });
                        },
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text(
                          "+ Batch",
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (batches.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 30),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.inventory_2_outlined,
                              size: 44,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              "No batches found for this medicine",
                              style: AppTypography.body,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () {
                                _openAddBatchSheet(med, () {
                                  setSheetState(() {});
                                });
                              },
                              icon: const Icon(Icons.add),
                              label: const Text("Add First Batch"),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: batches.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final b = batches[i];
                          final isExpired = _isExpired(b.expiryDate);

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.cardOuterBezel,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary.withValues(
                                              alpha: 0.1,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            "Batch: ${b.batchNo}",
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          "Exp: ${b.expiryDate}",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isExpired
                                                ? AppColors.accentDanger
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                          tooltip: "Edit Batch",
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () =>
                                              _openEditBatchSheet(med, b, () {
                                                setSheetState(() {});
                                              }),
                                        ),
                                        const SizedBox(width: 12),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: AppColors.accentDanger,
                                          ),
                                          tooltip: "Delete Batch",
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () =>
                                              _confirmDeleteBatch(med, b, () {
                                                setSheetState(() {});
                                              }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      "MRP: ₹${b.mrp.toStringAsFixed(2)}  •  Rate: ₹${b.saleRate.toStringAsFixed(2)}",
                                      style: AppTypography.caption,
                                    ),
                                    Text(
                                      "Stock: ${b.stockQty} ${med.unit}",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: b.stockQty <= 5
                                            ? AppColors.accentDanger
                                            : AppColors.accentSuccess,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openEditBatchSheet(
    Medicine med,
    Batch batch,
    VoidCallback onBatchChanged,
  ) {
    final batchCtrl = TextEditingController(text: batch.batchNo);
    final expiryCtrl = TextEditingController(text: batch.expiryDate);
    final mrpCtrl = TextEditingController(text: batch.mrp.toString());
    final rateCtrl = TextEditingController(text: batch.saleRate.toString());
    final qtyCtrl = TextEditingController(text: batch.stockQty.toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text("Edit Batch: ${batch.batchNo}", style: AppTypography.title),
              Text("Medicine: ${med.name}", style: AppTypography.caption),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: batchCtrl,
                      decoration: InputDecoration(
                        labelText: "Batch Number",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: expiryCtrl,
                      decoration: InputDecoration(
                        labelText: "Expiry (YYYY-MM)",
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
                      controller: mrpCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: "MRP (₹)",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: rateCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: "Sale Rate (₹)",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: "Available Stock (${med.unit})",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              HapticPillButton(
                label: "Save Batch Changes",
                onPressed: () async {
                  final navigator = Navigator.of(ctx);
                  try {
                    final mrp = double.tryParse(mrpCtrl.text.trim());
                    final rate = double.tryParse(rateCtrl.text.trim());
                    final quantity = int.tryParse(qtyCtrl.text.trim());
                    if (mrp == null || rate == null || quantity == null) {
                      throw ArgumentError(
                        'Enter numeric prices and a whole stock quantity.',
                      );
                    }
                    await DatabaseHelper.instance.updateBatch(
                      Batch(
                        id: batch.id,
                        medicineId: med.id!,
                        batchNo: batchCtrl.text.trim(),
                        expiryDate: expiryCtrl.text.trim(),
                        mrp: mrp,
                        purchaseRate: batch.purchaseRate,
                        saleRate: rate,
                        stockQty: quantity,
                      ),
                    );
                    if (!ctx.mounted) return;
                    navigator.pop();
                    onBatchChanged();
                    _loadMedicines();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            "Batch '${batchCtrl.text.trim()}' updated!",
                          ),
                          backgroundColor: AppColors.primary,
                        ),
                      );
                    }
                  } catch (error) {
                    if (!ctx.mounted) return;
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text('Could not update stock: $error')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteBatch(
    Medicine med,
    Batch batch,
    VoidCallback onBatchDeleted,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Batch?"),
        content: Text(
          "Are you sure you want to delete Batch '${batch.batchNo}'?\nThis will remove ${batch.stockQty} ${med.unit} from available stock.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              if (batch.id != null) {
                await DatabaseHelper.instance.deleteBatch(batch.id!);
                onBatchDeleted();
                _loadMedicines();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Deleted Batch '${batch.batchNo}'"),
                      backgroundColor: AppColors.accentDanger,
                    ),
                  );
                }
              }
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text("Medicine & Stock Master", style: AppTypography.title),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddMedicineSheet,
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          "Add Medicine",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: "Search Medicines or Salts...",
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.textMuted,
                ),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                fillColor: AppColors.cardOuterBezel,
                filled: true,
              ),
              onChanged: (q) {
                _searchQuery = q;
                _searchDebounce?.cancel();
                _loadGeneration++;
                _searchDebounce = Timer(
                  const Duration(milliseconds: 150),
                  _loadMedicines,
                );
              },
            ),
          ),
          // Category chips
          Container(
            color: Colors.white,
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: ['ALL', 'OTC', 'Schedule H', 'Schedule H1'].map((cat) {
                final isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() => _selectedCategory = cat);
                      _loadMedicines();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _medicines.isEmpty
                ? Center(
                    child: Text(
                      "No medicines found",
                      style: AppTypography.body,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _medicines.length,
                    itemBuilder: (ctx, i) {
                      final med = _medicines[i];
                      final isLowStock = med.totalStock <= med.minStockAlert;

                      return DoubleBezelCard(
                        margin: const EdgeInsets.only(bottom: 10),
                        onTap: () => _openViewBatchesSheet(med),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    med.name,
                                    style: AppTypography.subtitle,
                                  ),
                                ),
                                ScheduleBadge(category: med.category),
                                const SizedBox(width: 6),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppColors.accentDanger,
                                    size: 20,
                                  ),
                                  tooltip: "Delete Medicine",
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => _confirmDeleteMedicine(med),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "${med.genericName} • Mfg: ${med.manufacturer} • Rack: ${med.rack.isNotEmpty ? med.rack : '-'}",
                              style: AppTypography.caption,
                            ),
                            TextButton.icon(
                              onPressed: () => _openScanSetup(med),
                              icon: const Icon(Icons.qr_code_scanner, size: 18),
                              label: const Text('Scan setup'),
                            ),
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Available Stock",
                                      style: AppTypography.caption,
                                    ),
                                    Text(
                                      "${med.totalStock} ${med.unit}",
                                      style: AppTypography.tabularPrice
                                          .copyWith(
                                            color: isLowStock
                                                ? AppColors.accentDanger
                                                : AppColors.accentSuccess,
                                          ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          _openViewBatchesSheet(med),
                                      icon: const Icon(
                                        Icons.inventory_2_outlined,
                                        size: 14,
                                      ),
                                      label: Text(
                                        "Batches (${med.batchCount})",
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      onPressed: () => _openAddBatchSheet(med),
                                      icon: const Icon(Icons.add, size: 14),
                                      label: const Text(
                                        "+ Batch",
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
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
          ),
        ],
      ),
    );
  }
}
