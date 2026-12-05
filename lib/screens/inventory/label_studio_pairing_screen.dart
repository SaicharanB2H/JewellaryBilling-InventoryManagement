import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../services/label_studio_service.dart';
import '../../widgets/inventory_code_scanner.dart';

class LabelStudioPairingScreen extends StatefulWidget {
  const LabelStudioPairingScreen({super.key});
  @override
  State<LabelStudioPairingScreen> createState() =>
      _LabelStudioPairingScreenState();
}

class _LabelStudioPairingScreenState extends State<LabelStudioPairingScreen> {
  late final MobileScannerController _controller =
      createInventoryScannerController();
  bool _done = false;
  String _hint = 'Open Show Pairing QR on your laptop and scan its code.';

  void _detected(String value) {
    if (_done) return;
    try {
      final config = LabelStudioConfig.fromPairingQr(value);
      _done = true;
      Navigator.pop(context, config);
    } on FormatException catch (error) {
      setState(() {
        _hint = error.message;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan laptop pairing QR')),
    body: Column(
      children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(_hint)),
        Expanded(
          child: InventoryCodeScanner(
            controller: _controller,
            onSkuDetected: _detected,
            frameSize: 300,
          ),
        ),
      ],
    ),
  );
}
