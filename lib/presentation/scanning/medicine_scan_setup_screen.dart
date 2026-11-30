import 'package:flutter/material.dart';

import '../../data/database/database_helper.dart';
import '../../data/models/medicine.dart';
import '../../data/models/medicine_scan_profile.dart';
import 'medicine_scanner_screen.dart';

class MedicineScanSetupScreen extends StatefulWidget {
  const MedicineScanSetupScreen({super.key, required this.medicine});

  final Medicine medicine;

  @override
  State<MedicineScanSetupScreen> createState() =>
      _MedicineScanSetupScreenState();
}

class _MedicineScanSetupScreenState extends State<MedicineScanSetupScreen> {
  final _barcode = TextEditingController();
  final _label = TextEditingController();
  late final _profile = _loadProfile();
  bool _saving = false;
  String? _error;

  Future<void> _loadProfile() async {
    final saved = await DatabaseHelper.instance.getMedicineScanProfile(
      widget.medicine.id!,
    );
    if (!mounted) return;
    _barcode.text = saved.barcode ?? '';
    _label.text = saved.packageText ?? '';
  }

  Future<void> _scan(MedicineScanMode mode) async {
    FocusScope.of(context).unfocus();
    final result = await Navigator.of(context).push<MedicineScanResult>(
      MaterialPageRoute(builder: (_) => MedicineScannerScreen(setupMode: mode)),
    );
    if (!mounted || result == null) return;
    if (result.barcode case final String code) _barcode.text = code;
    if (result.packageText case final String label) _label.text = label;
    setState(() => _error = null);
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await DatabaseHelper.instance.saveMedicineScanProfile(
        widget.medicine.id!,
        MedicineScanProfile(barcode: _barcode.text, packageText: _label.text),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save scan setup. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _barcode.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan setup')),
    body: FutureBuilder<void>(
      future: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Could not load this medicine’s scan setup.'),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.medicine.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _barcode,
                enabled: !_saving,
                maxLength: 512,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Barcode or QR value',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              if (MedicineScannerScreen.supported)
                OutlinedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _scan(MedicineScanMode.barcode),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan barcode'),
                ),
              const SizedBox(height: 20),
              TextField(
                controller: _label,
                enabled: !_saving,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Printed brand and strength',
                  border: OutlineInputBorder(),
                  hintText: 'Example: Dolo 650 mg',
                  helperText:
                      'Optional. Save this if the pack wording differs from the inventory name.',
                  helperMaxLines: 3,
                ),
              ),
              if (MedicineScannerScreen.supported)
                OutlinedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _scan(MedicineScanMode.package),
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: const Text('Read pack text'),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save setup'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
