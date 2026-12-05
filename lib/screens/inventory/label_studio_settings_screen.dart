import 'package:flutter/material.dart';
import '../../services/label_studio_service.dart';
import 'label_studio_pairing_screen.dart';

class LabelStudioSettingsScreen extends StatefulWidget {
  const LabelStudioSettingsScreen({super.key});
  @override
  State<LabelStudioSettingsScreen> createState() =>
      _LabelStudioSettingsScreenState();
}

class _LabelStudioSettingsScreenState extends State<LabelStudioSettingsScreen> {
  final _address = TextEditingController();
  final _key = TextEditingController();
  bool _autoPrint = false;
  bool _busy = true;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final config = await LabelStudioConfig.load();
    if (!mounted) return;
    setState(() {
      _address.text = config.address;
      _key.text = config.key;
      _autoPrint = config.autoPrint;
      _busy = false;
    });
  }

  Future<void> _save({bool testConnection = false}) async {
    setState(() {
      _busy = true;
      _status = testConnection || _autoPrint
          ? 'Checking laptop connection...'
          : 'Saving...';
    });
    try {
      final config = LabelStudioConfig(
        address: _address.text.trim(),
        key: _key.text.trim(),
        autoPrint: _autoPrint,
      );
      if (config.address.isNotEmpty) config.endpoint('/health');
      if (config.configured && (testConnection || _autoPrint)) {
        final health = await LabelStudioService(config).checkConnection();
        if (health['workerReady'] != true) {
          throw StateError(
            'Laptop renderer is offline. Restart the print bridge.',
          );
        }
        if (health['dryRun'] == true && _autoPrint) {
          throw StateError(
            'Bridge is in preview-only mode. Restart it without -PreviewOnly to enable automatic printing.',
          );
        }
      } else if (_autoPrint || testConnection) {
        throw StateError('Enter the laptop address and pairing key.');
      }
      await config.save();
      if (!mounted) return;
      setState(() {
        _status = testConnection || _autoPrint
            ? 'Connected. Settings saved.'
            : 'Settings saved. Automatic printing is off.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status =
            'Could not connect: ${error is StateError ? error.message : error}\n\nKeep the laptop bridge running. If both devices use the same Wi-Fi and this still fails, the router may block devices from reaching each other. Try connecting the laptop to your phone hotspot, show a fresh pairing QR on the laptop, and scan again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _scanPairing() async {
    final config = await Navigator.push<LabelStudioConfig>(
      context,
      MaterialPageRoute(builder: (_) => const LabelStudioPairingScreen()),
    );
    if (!mounted || config == null) return;
    setState(() {
      _address.text = config.address;
      _key.text = config.key;
      _status = 'QR scanned. Checking connection...';
    });
    await _save(testConnection: true);
  }

  @override
  void dispose() {
    _address.dispose();
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Label Print Studio')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Run the print bridge on your laptop, then scan its pairing QR to fill the address and key. Both devices must be able to reach each other over Wi-Fi.',
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _busy ? null : _scanPairing,
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Scan laptop pairing QR'),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _address,
          enabled: !_busy,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Laptop address',
            hintText: 'http://192.168.1.10:8766',
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _key,
          enabled: !_busy,
          obscureText: true,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Pairing key'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Print when an item is added'),
          subtitle: const Text(
            'One label per new inventory item. SKU and QR use the item SKU; WT uses net weight in grams.',
          ),
          value: _autoPrint,
          onChanged: _busy
              ? null
              : (value) => setState(() {
                  _autoPrint = value;
                }),
        ),
        const Text(
          'Save layout and printer adjustments in Label Print Studio before printing. Temporary shifts in its print dialog are not saved; use its printer offsets for lasting adjustments.',
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _busy ? null : () => _save(),
          child: Text(_busy ? 'Please wait...' : 'Save settings'),
        ),
        TextButton(
          onPressed: _busy ? null : () => _save(testConnection: true),
          child: const Text('Test connection and save'),
        ),
        const SizedBox(height: 16),
        Text(_status),
      ],
    ),
  );
}
