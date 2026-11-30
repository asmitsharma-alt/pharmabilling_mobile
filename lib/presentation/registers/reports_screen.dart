import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database/database_helper.dart';
import '../widgets/double_bezel_card.dart';
import '../widgets/schedule_badge.dart';

class ReportsScreen extends StatefulWidget {
  final bool active;
  const ReportsScreen({super.key, this.active = true});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic> _expiryData = {'expired': [], 'near_expiry': []};
  List<Map<String, dynamic>> _scheduleHData = [];
  List<Map<String, dynamic>> _gstData = [];
  bool _isLoading = true;

  @override
  void didUpdateWidget(covariant ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _loadReports();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _isLoading = true);
    final exp = await DatabaseHelper.instance.getExpiryReport();
    final schedH = await DatabaseHelper.instance.getScheduleHReport();
    final gst = await DatabaseHelper.instance.getGstReport();

    if (mounted) {
      setState(() {
        _expiryData = exp;
        _scheduleHData = schedH;
        _gstData = gst;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          "Statutory Registers & Reports",
          style: AppTypography.title,
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textMuted,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: "⚠️ Expiry Radar"),
            Tab(text: "📋 Schedule H/H1"),
            Tab(text: "📑 GSTR-1 Tax"),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildExpiryTab(),
                _buildScheduleHTab(),
                _buildGstTab(),
              ],
            ),
    );
  }

  Widget _buildExpiryTab() {
    final expired = _expiryData['expired'] as List;
    final nearExpiry = _expiryData['near_expiry'] as List;
    final all = [
      ...expired.map((x) => {...x, 'is_expired': true}),
      ...nearExpiry.map((x) => {...x, 'is_expired': false}),
    ];

    if (all.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 48,
              color: AppColors.accentSuccess,
            ),
            const SizedBox(height: 8),
            Text("All Stock is Fresh!", style: AppTypography.subtitle),
            const SizedBox(height: 4),
            Text(
              "No batches expiring within the next 90 days.",
              style: AppTypography.caption,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: all.length,
      itemBuilder: (ctx, i) {
        final b = all[i];
        final isExp = b['is_expired'] == true;

        return DoubleBezelCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 50,
                decoration: BoxDecoration(
                  color: isExp
                      ? AppColors.accentDanger
                      : AppColors.accentWarning,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b['medicine_name'],
                      style: AppTypography.subtitle.copyWith(fontSize: 14),
                    ),
                    Text(
                      "Batch: ${b['batch_no']} • Rack: ${b['rack'] ?? '-'}",
                      style: AppTypography.caption,
                    ),
                    Text(
                      isExp
                          ? "EXPIRED on ${b['expiry_date']}"
                          : "Expires soon: ${b['expiry_date']}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isExp
                            ? AppColors.accentDanger
                            : AppColors.accentWarning,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text("Stock Remaining", style: AppTypography.caption),
                  Text(
                    "${b['stock_qty']} units",
                    style: AppTypography.tabularPrice,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScheduleHTab() {
    if (_scheduleHData.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.assignment_outlined,
              size: 48,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 8),
            Text(
              "No Schedule H/H1 Dispensed Yet",
              style: AppTypography.subtitle,
            ),
            const SizedBox(height: 4),
            Text(
              "Prescription sales will automatically record here for drug inspections.",
              style: AppTypography.caption,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _scheduleHData.length,
      itemBuilder: (ctx, i) {
        final r = _scheduleHData[i];
        return DoubleBezelCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Inv: ${r['invoice_no']} • Date: ${r['invoice_date'].toString().split(' ')[0]}",
                    style: AppTypography.caption,
                  ),
                  ScheduleBadge(category: r['category'] ?? 'Schedule H'),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                r['medicine_name'],
                style: AppTypography.subtitle.copyWith(fontSize: 14),
              ),
              Text(
                "Batch No: ${r['batch_no']}  |  Quantity Dispensed: ${r['quantity']} ${r['unit']}",
                style: AppTypography.caption,
              ),
              const Divider(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Patient: ${r['customer_name']}",
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    "Doctor: Dr. ${r['doctor_name'].toString().isNotEmpty ? r['doctor_name'] : 'Not Recorded'}",
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGstTab() {
    if (_gstData.isEmpty) {
      return Center(
        child: Text(
          "No sales data recorded for GSTR-1 summary yet.",
          style: AppTypography.body,
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _gstData.length,
      itemBuilder: (ctx, i) {
        final g = _gstData[i];
        return DoubleBezelCard(
          margin: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "HSN Code: ${g['hsn_code']}",
                    style: AppTypography.subtitle,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x1A0284C7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      "GST ${g['gst_rate']}%",
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Taxable Turnover", style: AppTypography.body),
                  Text(
                    "₹${(g['total_taxable'] as num).toStringAsFixed(2)}",
                    style: AppTypography.tabularPrice,
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("CGST (Central)", style: AppTypography.caption),
                  Text(
                    "₹${(g['total_cgst'] as num).toStringAsFixed(2)}",
                    style: AppTypography.caption,
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("SGST (State)", style: AppTypography.caption),
                  Text(
                    "₹${(g['total_sgst'] as num).toStringAsFixed(2)}",
                    style: AppTypography.caption,
                  ),
                ],
              ),
              const Divider(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Total Invoiced Value",
                    style: AppTypography.subtitle.copyWith(fontSize: 13),
                  ),
                  Text(
                    "₹${(g['total_value'] as num).toStringAsFixed(2)}",
                    style: AppTypography.tabularLarge.copyWith(fontSize: 18),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
