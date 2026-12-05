import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/inventory_item.dart';
import '../../widgets/inventory_qr_code.dart';
import '../../services/label_studio_service.dart';
import 'label_studio_settings_screen.dart';

class LabelPreviewScreen extends StatefulWidget {
  final InventoryItem item;
  final bool autoPrint;

  const LabelPreviewScreen({
    super.key,
    required this.item,
    this.autoPrint = false,
  });

  @override
  State<LabelPreviewScreen> createState() => _LabelPreviewScreenState();
}

class _LabelPreviewScreenState extends State<LabelPreviewScreen> {
  InventoryItem get item => widget.item;
  bool _studioBusy = false;
  String _studioMessage = '';
  String? _requestId;

  @override
  void initState() {
    super.initState();
    if (widget.autoPrint) _autoPrint();
  }

  Future<void> _autoPrint() async {
    final config = await LabelStudioConfig.load();
    if (!mounted || !config.autoPrint) return;
    await _printInStudio(config: config);
  }

  Future<void> _printInStudio({LabelStudioConfig? config}) async {
    if (_studioBusy) return;
    setState(() {
      _studioBusy = true;
      _studioMessage = 'Item saved. Sending label to laptop...';
    });
    try {
      final settings = config ?? await LabelStudioConfig.load();
      final message = await LabelStudioService(
        settings,
      ).printItem(item, requestId: _requestId);
      if (mounted) {
        setState(() {
          _studioMessage = message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _studioMessage = 'Item remains saved. Label not confirmed: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _studioBusy = false;
        });
      }
    }
  }

  Future<void> _anotherCopy() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Print another label?'),
        content: const Text(
          'Check the printer first. This sends a new copy even if an earlier job already printed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Print new copy'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _requestId = '${item.uid}-${DateTime.now().microsecondsSinceEpoch}';
    await _printInStudio();
  }

  static const _labelFormat = PdfPageFormat(
    100 * PdfPageFormat.mm,
    15 * PdfPageFormat.mm,
  );

  Future<Uint8List> _buildLabelPdf() {
    const qrSize = 10.5 * PdfPageFormat.mm;
    // Reserve the white border required around the printed QR code.
    const quietZone = 2.25 * PdfPageFormat.mm;
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: _labelFormat,
        margin: const pw.EdgeInsets.all(quietZone),
        build: (context) => pw.Row(
          children: [
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: item.sku,
              width: qrSize,
              height: qrSize,
              drawText: false,
            ),
            pw.SizedBox(width: quietZone),
            pw.Text(item.sku, style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
    );
    return document.save();
  }

  Future<void> _outputLabel(
    BuildContext context, {
    required bool forPrinting,
  }) async {
    final filename = '${item.sku}-label.pdf';
    try {
      final bytes = await _buildLabelPdf();
      if (forPrinting) {
        await Printing.layoutPdf(
          name: filename,
          format: _labelFormat,
          dynamicLayout: false,
          onLayout: (_) async => bytes,
        );
      } else {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            forPrinting ? 'Could not print label' : 'Could not export label',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Label Preview'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: () {
              Navigator.popUntil(context, (route) => route.isFirst);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: InventoryQrCode(sku: item.sku),
              ),
            ),
            const SizedBox(height: 24),

            // Item Summary
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Item Summary',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Divider(),
                    _buildInfoRow('SKU', item.sku),
                    _buildInfoRow('Category', item.category),
                    _buildInfoRow('Material', item.material),
                    _buildInfoRow('Purity', item.purity),
                    _buildInfoRow(
                      'Gross Weight',
                      '${item.grossWeight.toStringAsFixed(2)} g',
                    ),
                    _buildInfoRow(
                      'Net Weight',
                      '${item.netWeight.toStringAsFixed(2)} g',
                    ),
                    _buildInfoRow(
                      'Making Charge',
                      '₹${item.makingCharge.toStringAsFixed(2)}',
                    ),
                    _buildInfoRow('Quantity', '${item.quantity}'),
                    _buildInfoRow('Location', item.location),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Action Buttons
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Label Print Studio',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'Uses your saved laptop layout, SKU and net weight.',
                    ),
                    if (_studioMessage.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(_studioMessage),
                      ),
                    ElevatedButton.icon(
                      onPressed: _studioBusy ? null : () => _printInStudio(),
                      icon: const Icon(Icons.print),
                      label: Text(
                        _studioBusy ? 'Sending...' : 'Send / check label',
                      ),
                    ),
                    TextButton(
                      onPressed: _studioBusy ? null : _anotherCopy,
                      child: const Text('Print a new copy'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LabelStudioSettingsScreen(),
                        ),
                      ),
                      child: const Text('Printer connection settings'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _outputLabel(context, forPrinting: true),
                    icon: const Icon(Icons.print),
                    label: const Text('Print Label'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _outputLabel(context, forPrinting: false),
                    icon: const Icon(Icons.share),
                    label: const Text('Export PDF'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.popUntil(context, (route) => route.isFirst);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
