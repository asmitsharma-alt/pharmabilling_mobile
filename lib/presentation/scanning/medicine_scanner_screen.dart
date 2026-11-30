import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../data/database/database_helper.dart';
import '../../data/models/medicine_scan_profile.dart';

enum MedicineScanMode { barcode, package }

class MedicineScanResult {
  const MedicineScanResult({this.barcode, this.packageText, this.medicine});

  final String? barcode;
  final String? packageText;
  final MedicineScanCandidate? medicine;
}

class MedicineScannerScreen extends StatefulWidget {
  const MedicineScannerScreen({super.key, this.setupMode});

  /// Inventory setup returns the scanned value. Checkout resolves the catalog.
  final MedicineScanMode? setupMode;

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  State<MedicineScannerScreen> createState() => _MedicineScannerScreenState();
}

class _MedicineScannerScreenState extends State<MedicineScannerScreen>
    with WidgetsBindingObserver {
  CameraController? _camera;
  BarcodeScanner? _barcodeScanner;
  TextRecognizer? _textRecognizer;
  Future<MedicinePackageMatcher?>? _matcher;
  Future<void> _cameraQueue = Future.value();
  Future<void>? _barcodeAnalysis;
  Future<void>? _textAnalysis;
  final Stopwatch _clock = Stopwatch()..start();
  int _nextBarcodeAt = 0;
  int _nextTextAt = 0;
  int _generation = 0;
  bool _wantCamera = true;
  bool _finished = false;
  bool _torch = false;
  String? _error;
  bool _barcodeFailed = false;
  bool _textFailed = false;
  final _unlinkedCodes = <String>{};
  List<MedicineScanCandidate> _matches = [];
  List<String> _lines = [];

  bool get _android => defaultTargetPlatform == TargetPlatform.android;
  bool get _scansBarcodes => widget.setupMode != MedicineScanMode.package;
  bool get _scansText => widget.setupMode != MedicineScanMode.barcode;

  Future<MedicinePackageMatcher?> _loadMatcher() async {
    try {
      return MedicinePackageMatcher(
        await DatabaseHelper.instance.getMedicineScanCatalog(),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.setupMode == null) _matcher = _loadMatcher();
    _syncCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        state != AppLifecycleState.paused &&
        state != AppLifecycleState.hidden) {
      return;
    }
    _wantCamera = state == AppLifecycleState.resumed;
    if (!_wantCamera) _generation++;
    _syncCamera();
  }

  void _syncCamera() {
    _cameraQueue = _cameraQueue.then((_) => _updateCamera());
  }

  Future<void> _updateCamera() async {
    if (!_wantCamera || !mounted || _finished) {
      final old = _camera;
      _camera = null;
      _torch = false;
      await old?.dispose();
      if (mounted) setState(() {});
      return;
    }
    if (_camera != null) return;
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (!_wantCamera || !mounted || _finished) return;
      final backCameras = cameras.where(
        (camera) => camera.lensDirection == CameraLensDirection.back,
      );
      if (backCameras.isEmpty) {
        throw CameraException('NoCamera', 'No rear camera');
      }
      controller = CameraController(
        backCameras.first,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: _android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (!_wantCamera || !mounted || _finished) {
        await controller.dispose();
        return;
      }
      _camera = controller;
      await controller.startImageStream(_onFrame);
      if (mounted) setState(() => _error = null);
    } catch (error) {
      _camera = null;
      await controller?.dispose();
      if (!mounted) return;
      final denied =
          error is CameraException && error.code.startsWith('CameraAccess');
      setState(
        () => _error = denied
            ? 'Allow camera access in your phone settings, then try again.'
            : 'Could not open the rear camera. Try again.',
      );
    }
  }

  InputImage? _inputImage(CameraImage frame, CameraController camera) {
    if (frame.planes.length != 1) return null;
    final format = InputImageFormatValue.fromRawValue(frame.format.raw);
    if (format !=
        (_android ? InputImageFormat.nv21 : InputImageFormat.bgra8888)) {
      return null;
    }
    final sensor = camera.description.sensorOrientation;
    final device = switch (camera.value.deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final rotation = InputImageRotationValue.fromRawValue(
      _android ? (sensor - device + 360) % 360 : sensor,
    );
    if (rotation == null) return null;
    final plane = frame.planes.single;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(frame.width.toDouble(), frame.height.toDouble()),
        rotation: rotation,
        format: format!,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  void _onFrame(CameraImage frame) {
    final camera = _camera;
    if (!mounted ||
        !_wantCamera ||
        _finished ||
        camera == null ||
        _error != null ||
        _matches.isNotEmpty) {
      return;
    }
    final now = _clock.elapsedMilliseconds;
    final scanBarcode =
        _scansBarcodes &&
        !_barcodeFailed &&
        _barcodeAnalysis == null &&
        now >= _nextBarcodeAt;
    final scanText =
        _scansText &&
        !_textFailed &&
        _textAnalysis == null &&
        now >= _nextTextAt;
    if (!scanBarcode && !scanText) return;
    final image = _inputImage(frame, camera);
    if (image == null) {
      setState(
        () => _error =
            'This camera format is unavailable. Use manual search or entry.',
      );
      return;
    }
    if (scanBarcode) {
      _nextBarcodeAt = now + 120;
      _barcodeAnalysis = _scanBarcode(
        image,
        _generation,
      ).whenComplete(() => _barcodeAnalysis = null);
    }
    if (scanText) {
      _nextTextAt = now + 120;
      _textAnalysis = _scanText(
        image,
        _generation,
        _barcodeAnalysis,
      ).whenComplete(() => _textAnalysis = null);
    }
  }

  bool _isCurrent(int generation) =>
      mounted &&
      _wantCamera &&
      !_finished &&
      generation == _generation &&
      _matches.isEmpty;

  Future<void> _scanBarcode(InputImage image, int generation) async {
    try {
      final scanner = _barcodeScanner ??= BarcodeScanner(
        formats: const [
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.upca,
          BarcodeFormat.upce,
          BarcodeFormat.code128,
          BarcodeFormat.qrCode,
          BarcodeFormat.dataMatrix,
        ],
      );
      final codes = await scanner.processImage(image);
      if (!_isCurrent(generation)) return;
      final values = {
        for (final code in codes)
          if (code.rawValue case final String value)
            if (medicineBarcodeKey(value) case final String key) key: value,
      };
      if (values.length != 1) return;
      final code = values.entries.single;
      if (widget.setupMode != null) {
        _finish(MedicineScanResult(barcode: code.value));
        return;
      }
      if (_unlinkedCodes.contains(code.key)) return;
      final medicine = await DatabaseHelper.instance.findMedicineByBarcode(
        code.value,
      );
      if (!_isCurrent(generation)) return;
      if (medicine != null) {
        _finish(MedicineScanResult(medicine: medicine));
      } else if (_unlinkedCodes.isEmpty) {
        setState(() => _unlinkedCodes.add(code.key));
      } else if (_unlinkedCodes.length < 64) {
        _unlinkedCodes.add(code.key);
      }
    } catch (_) {
      if (_isCurrent(generation)) setState(() => _barcodeFailed = true);
    }
  }

  Future<void> _scanText(
    InputImage image,
    int generation,
    Future<void>? barcodeForFrame,
  ) async {
    try {
      final recognizer = _textRecognizer ??= TextRecognizer(
        script: TextRecognitionScript.latin,
      );
      final text = await recognizer.processImage(image);
      if (!_isCurrent(generation)) return;
      if (widget.setupMode != null) {
        final next = {
          for (final block in text.blocks)
            for (final line in block.lines)
              if (line.text.trim() case final value
                  when value.length >= 3 && value.length <= 120)
                value,
        }.take(12).toList();
        if (!listEquals(_lines, next)) setState(() => _lines = next);
        return;
      }
      if (text.blocks.isEmpty) return;
      final matcher = await _matcher;
      if (!_isCurrent(generation)) return;
      if (matcher == null) {
        setState(() => _textFailed = true);
        return;
      }
      final matches = matcher.match([
        text.text,
        for (final block in text.blocks) block.text,
      ]);
      if (matches.isEmpty) return;
      // A linked barcode from this view takes priority over a text suggestion.
      await barcodeForFrame;
      if (_isCurrent(generation)) setState(() => _matches = matches);
    } catch (_) {
      if (_isCurrent(generation)) setState(() => _textFailed = true);
    }
  }

  void _finish(MedicineScanResult result) {
    if (!mounted || _finished) return;
    _finished = true;
    Navigator.of(context).pop(result);
  }

  void _retryScan() {
    setState(() {
      _generation++;
      if (_textFailed && widget.setupMode == null) _matcher = _loadMatcher();
      _barcodeFailed = false;
      _textFailed = false;
      _unlinkedCodes.clear();
      _matches = [];
      _lines = [];
      _error = null;
    });
  }

  Future<void> _toggleTorch() async {
    final camera = _camera;
    if (camera == null) return;
    final enable = !_torch;
    try {
      await camera.setFlashMode(enable ? FlashMode.torch : FlashMode.off);
      if (mounted && _camera == camera) setState(() => _torch = enable);
    } on CameraException {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Torch unavailable.')));
      }
    }
  }

  Future<void> _disposeScanner() async {
    await _cameraQueue;
    await _barcodeAnalysis;
    await _textAnalysis;
    await _barcodeScanner?.close();
    await _textRecognizer?.close();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _finished = true;
    _wantCamera = false;
    _syncCamera();
    unawaited(_disposeScanner());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final hasPreview = camera?.value.isInitialized == true;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.setupMode == null ? 'Scan medicine' : 'Scan for setup',
        ),
        actions: [
          IconButton(
            tooltip: _torch ? 'Turn torch off' : 'Turn torch on',
            onPressed: hasPreview ? _toggleTorch : null,
            icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: Colors.black,
                child: Center(
                  child: hasPreview
                      ? CameraPreview(camera!)
                      : _error != null
                      ? TextButton(
                          onPressed: () {
                            setState(() => _error = null);
                            _syncCamera();
                          },
                          child: const Text('Retry camera'),
                        )
                      : const CircularProgressIndicator(),
                ),
              ),
            ),
            if (_error != null || _barcodeFailed || _textFailed)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text(
                      _error ??
                          (widget.setupMode != null ||
                                  (_barcodeFailed && _textFailed)
                              ? 'Could not read the scan.'
                              : _barcodeFailed
                              ? 'Barcode unavailable. Show the printed name and strength.'
                              : 'Pack text unavailable. Show a linked barcode.'),
                    ),
                    if (hasPreview)
                      TextButton(
                        onPressed: _retryScan,
                        child: const Text('Retry scan'),
                      ),
                  ],
                ),
              ),
            if (_matches.isNotEmpty || _lines.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .30,
                ),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(
                        widget.setupMode == null
                            ? 'Confirm the medicine and strength'
                            : 'Choose the printed brand and strength',
                      ),
                    ),
                    for (final match in _matches)
                      ListTile(
                        title: Text(match.name),
                        subtitle: match.genericName.isEmpty
                            ? null
                            : Text(match.genericName),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            _finish(MedicineScanResult(medicine: match)),
                      ),
                    if (_matches.isNotEmpty)
                      TextButton(
                        onPressed: _retryScan,
                        child: const Text('Scan again'),
                      ),
                    for (final line in _lines)
                      ListTile(
                        title: Text(line),
                        onTap: () =>
                            _finish(MedicineScanResult(packageText: line)),
                      ),
                  ],
                ),
              )
            else if (_error == null && !_barcodeFailed && !_textFailed)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(switch (widget.setupMode) {
                  MedicineScanMode.barcode =>
                    'Center one barcode or QR code in the camera.',
                  MedicineScanMode.package =>
                    'Hold the printed brand and strength close to the camera. Avoid glare.',
                  null when _unlinkedCodes.isNotEmpty =>
                    'Barcode not linked. Show the printed name and strength, or another barcode.',
                  null =>
                    'Show one pack with the barcode or printed name and strength.',
                }, textAlign: TextAlign.center),
              ),
          ],
        ),
      ),
    );
  }
}
