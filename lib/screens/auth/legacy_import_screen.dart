import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../database/database_helper.dart';
import '../../services/cloud_store.dart';

class LegacyImportScreen extends StatefulWidget {
  const LegacyImportScreen({super.key});
  @override
  State<LegacyImportScreen> createState() => _LegacyImportScreenState();
}

class _LegacyImportScreenState extends State<LegacyImportScreen> {
  bool _busy = false, _prices = true;
  String _message = '';
  Map<String, dynamic>? _data;
  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    try {
      CloudStore.requireAdmin();
      final db = await DatabaseHelper().legacyDatabase;
      final bills = <Map<String, dynamic>>[];
      for (final bill in await db.query('invoices')) {
        bills.add({
          ...bill,
          'items': await db.query(
            'invoice_items',
            where: 'invoice_id=?',
            whereArgs: [bill['id']],
          ),
        });
      }
      final settings = await db.query('shop_settings', limit: 1);
      final data = {
        'p_inventory': await db.query('inventory_items'),
        'p_customers': await db.query('customers'),
        'p_invoices': bills,
        'p_transactions': await db.query('inventory_transactions'),
        'p_settings': settings.isEmpty ? null : settings.first,
      };
      if (mounted) {
        setState(() {
          _data = data;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Could not read old phone data: $error';
        });
      }
    }
  }

  Future<void> _import() async {
    if (_data == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Copy this phone’s data to the shop?'),
        content: const Text(
          'This copies the inventory, customers and old bills shown here to Supabase. Old bills are marked “Imported history”. Your phone’s local records are kept. Existing cloud items are not overwritten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _message = 'Importing...';
    });
    try {
      CloudStore.requireAdmin();
      final prefs = await SharedPreferences.getInstance();
      var source = prefs.getString('jm.legacyImportSource');
      if (source == null) {
        source = const Uuid().v4();
        await prefs.setString('jm.legacyImportSource', source);
      }
      final result = await CloudStore.client.rpc(
        'jm_import_legacy',
        params: {
          ..._data!,
          'p_source': source,
          'p_settings': _prices ? _data!['p_settings'] : null,
        },
      );
      if (mounted) {
        setState(() {
          _message =
              'Imported ${result['inventory']} inventory items, ${result['customers']} customers and ${result['bills']} bills. '
              '${result['skipped_transactions'] == 0 ? '' : '${result['skipped_transactions']} old history entries for deleted items were skipped. '}'
              'Return to the dashboard and refresh.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message =
              'Could not confirm import: $error. You can retry safely to check or complete the same import.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!CloudStore.isAdmin) {
      return const Scaffold(body: Center(child: Text('Admin access required')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Import existing phone data')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Run this on the phone that currently holds your inventory and bills. Import once, then all phones use the shared shop data.',
          ),
          if (_data != null) ...[
            const SizedBox(height: 20),
            Text(
              'Inventory: ${(_data!['p_inventory'] as List).length}\nCustomers: ${(_data!['p_customers'] as List).length}\nBills: ${(_data!['p_invoices'] as List).length}',
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _prices,
              onChanged: _busy
                  ? null
                  : (v) => setState(() {
                      _prices = v ?? false;
                    }),
              title: const Text(
                'Use this phone’s saved prices and shop details',
              ),
              subtitle: const Text(
                'Only available before the shared shop has inventory or bills.',
              ),
            ),
            ElevatedButton(
              onPressed: _busy ? null : _import,
              child: Text(_busy ? 'Importing...' : 'Import to shared shop'),
            ),
          ],
          const SizedBox(height: 16),
          Text(_message),
        ],
      ),
    );
  }
}
