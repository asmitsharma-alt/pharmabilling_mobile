import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/settings.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/thermal_printer_service.dart';
import '../widgets/double_bezel_card.dart';
import '../widgets/haptic_pill_button.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback? onDatabaseRestored;
  const SettingsScreen({super.key, this.onDatabaseRestored});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _storeNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _dl20bCtrl = TextEditingController();
  final _dl21bCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  final _termsCtrl = TextEditingController();
  String _format = '58mm'; // '58mm', '80mm', 'a4'
  String _printerMac = '';
  String _printerName = '';
  String _checkoutMode = 'thermal_auto'; // 'thermal_auto', 'a4_preview', 'ask'
  bool _isLoading = true;

  @override
  void dispose() {
    for (final controller in [
      _storeNameCtrl,
      _addressCtrl,
      _cityCtrl,
      _phoneCtrl,
      _emailCtrl,
      _gstinCtrl,
      _dl20bCtrl,
      _dl21bCtrl,
      _upiCtrl,
      _termsCtrl,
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
        _storeNameCtrl.text = s.storeName;
        _addressCtrl.text = s.address;
        _cityCtrl.text = s.cityStatePin;
        _phoneCtrl.text = s.phone;
        _emailCtrl.text = s.email;
        _gstinCtrl.text = s.gstin;
        _dl20bCtrl.text = s.dlNo20b;
        _dl21bCtrl.text = s.dlNo21b;
        _upiCtrl.text = s.upiId;
        _termsCtrl.text = s.terms;
        _format = s.defaultPrintFormat;
        _printerMac = s.printerMac;
        _printerName = s.printerName;
        _checkoutMode = s.checkoutPrintMode;
        _isLoading = false;
      });
    }
  }

  Future<void> _saveSettings() async {
    final updated = PharmacySettings(
      storeName: _storeNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      cityStatePin: _cityCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      gstin: _gstinCtrl.text.trim(),
      dlNo20b: _dl20bCtrl.text.trim(),
      dlNo21b: _dl21bCtrl.text.trim(),
      upiId: _upiCtrl.text.trim(),
      terms: _termsCtrl.text.trim(),
      defaultPrintFormat: _format,
      printerMac: _printerMac,
      printerName: _printerName,
      checkoutPrintMode: _checkoutMode,
    );

    await DatabaseHelper.instance.updateSettings(updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Pharmacy configuration updated successfully!"),
          backgroundColor: AppColors.accentSuccess,
        ),
      );
    }
  }

  void _showManualMacEntryDialog() {
    final macCtrl = TextEditingController(text: _printerMac);
    final nameCtrl = TextEditingController(
      text: _printerName.isNotEmpty ? _printerName : "Thermal Printer",
    );
    bool isConnecting = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: const [
              Icon(Icons.edit_note, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                "Enter Printer MAC",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Directly enter the Bluetooth MAC address of your paired printer to bypass system scanning filters.",
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: "Printer Name / Model",
                    hintText: "e.g. MPT-II / Thermal POS",
                    prefixIcon: const Icon(Icons.print_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: macCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: "Bluetooth MAC Address *",
                    hintText: "e.g. 66:02:BD:06:18:7B",
                    prefixIcon: const Icon(Icons.bluetooth),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "Tip: Turn off printer, press & hold FEED button, and turn ON to print the self-test receipt. The MAC address is printed on it.",
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text("Cancel"),
            ),
            OutlinedButton(
              onPressed: () async {
                final enteredMac = macCtrl.text.trim();
                if (enteredMac.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Please enter a MAC address"),
                      backgroundColor: AppColors.accentWarning,
                    ),
                  );
                  return;
                }
                final enteredName = nameCtrl.text.trim().isEmpty
                    ? "Thermal Printer ($enteredMac)"
                    : nameCtrl.text.trim();
                setState(() {
                  _printerMac = enteredMac;
                  _printerName = enteredName;
                });
                await _saveSettings();
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              },
              child: const Text("Save Only"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: isConnecting
                  ? null
                  : () async {
                      final enteredMac = macCtrl.text.trim();
                      if (enteredMac.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Please enter a valid MAC address"),
                            backgroundColor: AppColors.accentWarning,
                          ),
                        );
                        return;
                      }

                      setDialogState(() => isConnecting = true);
                      final enteredName = nameCtrl.text.trim().isEmpty
                          ? "Thermal Printer ($enteredMac)"
                          : nameCtrl.text.trim();

                      final ok = await ThermalPrinterService.connect(
                        enteredMac,
                      );
                      setDialogState(() => isConnecting = false);

                      setState(() {
                        _printerMac = enteredMac;
                        _printerName = enteredName;
                      });
                      await _saveSettings();
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);

                      if (ok && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              "Connected to $enteredName successfully!",
                            ),
                            backgroundColor: AppColors.accentSuccess,
                          ),
                        );
                      } else if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              "Saved MAC: $enteredMac. Check printer power & pairing if print fails.",
                            ),
                            backgroundColor: AppColors.accentWarning,
                          ),
                        );
                      }
                    },
              child: isConnecting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text("Test & Save"),
            ),
          ],
        ),
      ),
    );
  }

  void _showBluetoothPrinterPickerSheet() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => FutureBuilder<Map<String, dynamic>>(
          future:
              Future.wait([
                ThermalPrinterService.isBluetoothAvailable(),
                ThermalPrinterService.isPermissionGranted(),
                ThermalPrinterService.getPairedPrinters(),
              ]).then(
                (results) => {
                  'btOn': results[0] as bool,
                  'permGranted': results[1] as bool,
                  'printers': results[2] as List<BluetoothInfo>,
                },
              ),
          builder: (ctx, snapshot) {
            final data = snapshot.data;
            final btOn = data?['btOn'] as bool? ?? true;
            final permGranted = data?['permGranted'] as bool? ?? true;
            final printers = (data?['printers'] as List<BluetoothInfo>?) ?? [];

            return Container(
              padding: const EdgeInsets.all(20),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Select Bluetooth Printer",
                            style: AppTypography.title,
                          ),
                          Text(
                            "Paired Bluetooth Devices",
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () => setSheetState(() {}),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Diagnostics status badges
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: btOn
                              ? AppColors.accentSuccess.withValues(alpha: 0.1)
                              : AppColors.accentDanger.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              btOn ? Icons.bluetooth : Icons.bluetooth_disabled,
                              size: 14,
                              color: btOn
                                  ? AppColors.accentSuccess
                                  : AppColors.accentDanger,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              btOn ? "Bluetooth ON" : "Bluetooth OFF",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: btOn
                                    ? AppColors.accentSuccess
                                    : AppColors.accentDanger,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!permGranted)
                        InkWell(
                          onTap: () async {
                            await ThermalPrinterService.requestBluetoothPermissions();
                            setSheetState(() {});
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentWarning.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.security,
                                  size: 14,
                                  color: AppColors.accentWarning,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  "Grant Permission",
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.accentWarning,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const Spacer(),
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _showManualMacEntryDialog();
                        },
                        icon: const Icon(Icons.keyboard_alt_outlined, size: 16),
                        label: const Text(
                          "Enter MAC",
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),

                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (printers.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.bluetooth_searching,
                              size: 48,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              "No paired Bluetooth printers found",
                              style: AppTypography.subtitle,
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Text(
                                "1. Ensure printer is paired in phone Settings -> Bluetooth.\n2. Or enter the printer MAC address directly below.",
                                textAlign: TextAlign.center,
                                style: AppTypography.caption,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _showManualMacEntryDialog();
                                  },
                                  icon: const Icon(Icons.edit, size: 16),
                                  label: const Text("Enter MAC Manually"),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    await ThermalPrinterService.requestBluetoothPermissions();
                                    setSheetState(() {});
                                  },
                                  icon: const Icon(Icons.refresh, size: 16),
                                  label: const Text("Grant / Scan Again"),
                                ),
                                TextButton.icon(
                                  onPressed: () =>
                                      ThermalPrinterService.openSettings(),
                                  icon: const Icon(Icons.settings, size: 16),
                                  label: const Text("App Permissions"),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: printers.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final p = printers[i];
                          final isSelected = p.macAdress == _printerMac;

                          return ListTile(
                            tileColor: isSelected
                                ? AppColors.primary.withValues(alpha: 0.1)
                                : AppColors.cardOuterBezel,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.primary
                                    : Colors.transparent,
                              ),
                            ),
                            leading: Icon(
                              Icons.print,
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                            ),
                            title: Text(
                              p.name.isNotEmpty ? p.name : "Thermal Printer",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              "MAC: ${p.macAdress}",
                              style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'monospace',
                              ),
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle,
                                    color: AppColors.primary,
                                  )
                                : const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 14,
                                    color: AppColors.textMuted,
                                  ),
                            onTap: () async {
                              setState(() {
                                _printerMac = p.macAdress;
                                _printerName = p.name.isNotEmpty
                                    ? p.name
                                    : "Thermal Printer";
                              });
                              Navigator.pop(ctx);
                              await _saveSettings();
                            },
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

  Future<void> _testThermalPrint() async {
    if (_printerMac.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Please select or enter a Bluetooth printer MAC first.",
          ),
          backgroundColor: AppColors.accentWarning,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Connecting & sending test receipt..."),
        duration: Duration(seconds: 2),
      ),
    );

    final s = PharmacySettings(
      storeName: _storeNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      cityStatePin: _cityCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      dlNo20b: _dl20bCtrl.text.trim(),
      dlNo21b: _dl21bCtrl.text.trim(),
      registeredPharmacist: '',
      upiId: _upiCtrl.text.trim(),
      defaultPrintFormat: _format,
      printerMac: _printerMac,
      printerName: _printerName,
      checkoutPrintMode: _checkoutMode,
    );

    final res = await ThermalPrinterService.testPrintReceipt(s);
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
  }

  void _showBackupOptionsSheet() {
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
            const SizedBox(height: 16),
            Text("Backup Pharmacy Database", style: AppTypography.title),
            const SizedBox(height: 6),
            Text(
              "Choose how you would like to export your store data:",
              style: AppTypography.caption,
            ),
            const SizedBox(height: 20),

            // Option 1: Share via WhatsApp / Drive
            DoubleBezelCard(
              padding: const EdgeInsets.all(12),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await BackupService.shareBackup();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Share failed: $e"),
                        backgroundColor: AppColors.accentDanger,
                      ),
                    );
                  }
                }
              },
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.share_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Share Database File",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          "Send .db file directly via WhatsApp, Email, or Google Drive",
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Option 2: Save to Downloads folder
            DoubleBezelCard(
              padding: const EdgeInsets.all(12),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  final savedPath = await BackupService.downloadBackupLocally();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Backup saved to: $savedPath"),
                        backgroundColor: AppColors.accentSuccess,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Save failed: $e"),
                        backgroundColor: AppColors.accentDanger,
                      ),
                    );
                  }
                }
              },
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accentSuccess.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.download_outlined,
                      color: AppColors.accentSuccess,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Save to Phone Storage",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          "Creates a stamped file in your Downloads folder",
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleRestore() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.accentWarning),
            SizedBox(width: 8),
            Text("Restore Database?"),
          ],
        ),
        content: const Text(
          "Restoring from a backup file will replace your current store inventory, batches, and invoice history with the backup file's data.\n\nMake sure to back up your current data first if needed.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentWarning,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Select File to Restore"),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final success = await BackupService.restoreBackup();
      if (success && mounted) {
        widget.onDatabaseRestored?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Database restored successfully! All medicines & invoices reloaded.",
            ),
            backgroundColor: AppColors.accentSuccess,
          ),
        );
        _loadSettings();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Restore failed: $e"),
            backgroundColor: AppColors.accentDanger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text("Store & Printer Settings", style: AppTypography.title),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Thermal Printer & Output Card (Requested Feature)
            DoubleBezelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.print_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "Thermal Printer & Output",
                        style: AppTypography.subtitle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Set up your Bluetooth thermal printer once for automatic receipt printing upon checkout.",
                    style: AppTypography.caption,
                  ),
                  const Divider(height: 20),

                  // Selected Bluetooth Printer Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.cardOuterBezel,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(
                              _printerMac.isNotEmpty
                                  ? Icons.bluetooth_connected
                                  : Icons.bluetooth_disabled,
                              color: _printerMac.isNotEmpty
                                  ? AppColors.accentSuccess
                                  : AppColors.textMuted,
                              size: 26,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _printerName.isNotEmpty
                                        ? _printerName
                                        : "No Printer Configured",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    _printerMac.isNotEmpty
                                        ? "MAC: $_printerMac"
                                        : "Tap 'Select' or 'Enter MAC' to connect",
                                    style: AppTypography.caption,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _showBluetoothPrinterPickerSheet,
                                icon: const Icon(
                                  Icons.bluetooth_searching,
                                  size: 16,
                                ),
                                label: Text(
                                  _printerMac.isNotEmpty
                                      ? "Rescan"
                                      : "Select Paired",
                                  style: const TextStyle(fontSize: 12),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _showManualMacEntryDialog,
                                icon: const Icon(Icons.edit, size: 16),
                                label: const Text(
                                  "Enter MAC",
                                  style: TextStyle(fontSize: 12),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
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

                  if (_printerMac.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _testThermalPrint,
                          icon: const Icon(Icons.receipt_long, size: 16),
                          label: const Text(
                            "Test Thermal Print",
                            style: TextStyle(fontSize: 12),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _printerMac = '';
                              _printerName = '';
                            });
                            _saveSettings();
                          },
                          icon: const Icon(
                            Icons.link_off,
                            size: 16,
                            color: AppColors.accentDanger,
                          ),
                          label: const Text(
                            "Disconnect",
                            style: TextStyle(
                              color: AppColors.accentDanger,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 16),
                  Text(
                    "Paper Width / Roll Size:",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text(
                              "2-inch (58mm)",
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          selected: _format == '58mm',
                          onSelected: (val) {
                            if (val) setState(() => _format = '58mm');
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text(
                              "3-inch (80mm)",
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          selected: _format == '80mm',
                          onSelected: (val) {
                            if (val) setState(() => _format = '80mm');
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text(
                              "A4 Sheet",
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          selected: _format == 'a4',
                          onSelected: (val) {
                            if (val) setState(() => _format = 'a4');
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  Text(
                    "Checkout Action Preference:",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: RadioGroup<String>(
                      groupValue: _checkoutMode,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _checkoutMode = value);
                        }
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            dense: true,
                            value: 'thermal_auto',
                            title: const Text(
                              "Direct Auto-Print (Thermal)",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: const Text(
                              "Automatically prints receipt to Bluetooth printer with 0 extra taps",
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                          const Divider(height: 1),
                          RadioListTile<String>(
                            dense: true,
                            value: 'a4_preview',
                            title: const Text(
                              "Open A4 Preview & Share",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: const Text(
                              "Always opens full PDF preview with printer selection & WhatsApp sharing",
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                          const Divider(height: 1),
                          RadioListTile<String>(
                            dense: true,
                            value: 'ask',
                            title: const Text(
                              "Ask on Every Checkout",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: const Text(
                              "Prompts you with 'Thermal Print' or 'A4 Share' upon each bill",
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Database Backup & Restore Card
            DoubleBezelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.cloud_sync_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "Database Backup & Restore",
                        style: AppTypography.subtitle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Export your store inventory, medicines, and invoices to prevent data loss, or restore from an earlier backup file.",
                    style: AppTypography.caption,
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showBackupOptionsSheet,
                          icon: const Icon(Icons.backup_outlined, size: 16),
                          label: const Text(
                            "Backup Data",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _handleRestore,
                          icon: const Icon(Icons.restore_outlined, size: 16),
                          label: const Text(
                            "Restore Data",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textSecondary,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            DoubleBezelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Pharmacy Profile", style: AppTypography.subtitle),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _storeNameCtrl,
                    decoration: InputDecoration(
                      labelText: "Pharmacy Name",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _addressCtrl,
                    decoration: InputDecoration(
                      labelText: "Store Address",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _cityCtrl,
                    decoration: InputDecoration(
                      labelText: "City, State & Pincode",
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
                          controller: _phoneCtrl,
                          decoration: InputDecoration(
                            labelText: "Contact Phone",
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _emailCtrl,
                          decoration: InputDecoration(
                            labelText: "Email",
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

            DoubleBezelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Tax & Drug License Compliance",
                    style: AppTypography.subtitle,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _gstinCtrl,
                    decoration: InputDecoration(
                      labelText: "GSTIN (Goods & Services Tax ID)",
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
                          controller: _dl20bCtrl,
                          decoration: InputDecoration(
                            labelText: "DL No. 20 (Retail)",
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _dl21bCtrl,
                          decoration: InputDecoration(
                            labelText: "DL No. 21 (Retail)",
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
                    controller: _upiCtrl,
                    decoration: InputDecoration(
                      labelText: "UPI ID (For On-Screen QR Codes)",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _termsCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: "Invoice Terms & Disclaimers",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            HapticPillButton(
              label: "Save Settings",
              trailingIcon: Icons.check,
              onPressed: _saveSettings,
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
