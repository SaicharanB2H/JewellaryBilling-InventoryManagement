import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/cloud_store.dart';

class SuperUserScreen extends StatefulWidget {
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>)?
  manageAccounts;
  const SuperUserScreen({super.key, this.manageAccounts});
  @override
  State<SuperUserScreen> createState() => _SuperUserScreenState();
}

class _SuperUserScreenState extends State<SuperUserScreen> {
  final _shop = TextEditingController(),
      _name = TextEditingController(),
      _login = TextEditingController(),
      _password = TextEditingController();
  List<Map<String, dynamic>> _shops = [];
  bool _busy = false;
  String _message = '';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, dynamic>> _request(Map<String, dynamic> body) async {
    if (!CloudStore.isSuperUser) throw StateError('Super-user access required');
    if (widget.manageAccounts != null) return widget.manageAccounts!(body);
    try {
      final response = await CloudStore.client.functions.invoke(
        'jm-manage-staff',
        body: body,
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['ok'] != true) {
        throw StateError(data['error']?.toString() ?? 'Request failed');
      }
      return data;
    } on FunctionException catch (error) {
      final details = error.details;
      throw StateError(
        details is Map
            ? details['error']?.toString() ?? 'Request failed'
            : 'Could not reach account management. Try again.',
      );
    }
  }

  Future<void> _load() async {
    try {
      final data = await _request({'action': 'listShops'});
      if (mounted) {
        setState(
          () => _shops = (data['shops'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList(),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    }
  }

  Future<void> _action(Map<String, dynamic> body) async {
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await _request(body);
      if (body['action'] == 'createAdmin') {
        for (final controller in [_shop, _name, _login, _password]) {
          controller.clear();
        }
      }
      await _load();
      if (mounted) {
        setState(
          () => _message = body['action'] == 'createAdmin'
              ? 'Shop and admin created. Share the login ID and password with the shop owner.'
              : 'Shop updated.',
        );
      }
    } catch (error) {
      await _load();
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> shop) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteShopDialog(name: shop['name'] as String),
    );
    if (confirmed == true && mounted) {
      await _action({
        'action': 'deleteShop',
        'shopId': shop['id'],
        'confirmName': shop['name'],
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_shop, _name, _login, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!CloudStore.isSuperUser) {
      return const Scaffold(
        body: Center(child: Text('Super-user access required')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Super user · Shops'),
        actions: [
          IconButton(
            tooltip: 'Refresh shops',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: _busy
                ? null
                : () async {
                    await CloudStore.client.auth.signOut();
                  },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Create a shop admin',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Text(
                'Each shop has its own admin, salesmen, stock, prices, customers and bills. Login IDs must be unique across all shops.',
              ),
              for (final field in [
                (_shop, 'Shop name'),
                (_name, 'Admin name'),
                (_login, 'Admin login ID'),
                (_password, 'Admin password (10–128 characters)'),
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextField(
                    controller: field.$1,
                    enabled: !_busy,
                    obscureText: field.$1 == _password,
                    autocorrect: false,
                    decoration: InputDecoration(labelText: field.$2),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _action({
                        'action': 'createAdmin',
                        'shopName': _shop.text.trim(),
                        'name': _name.text.trim(),
                        'username': _login.text.trim(),
                        'password': _password.text,
                      }),
                child: Text(_busy ? 'Please wait...' : 'Create shop and admin'),
              ),
              if (_message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(_message),
                ),
              const Divider(height: 32),
              Text(
                'Your shops',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (_shops.isEmpty)
                const Text('No shops to display. Create one above or refresh.'),
              for (final shop in _shops)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shop['name'] as String,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          shop['deleting'] == true
                              ? 'Deletion pending — retry to finish'
                              : shop['is_active'] == true
                              ? 'Active'
                              : 'Paused — admin and salesmen are blocked',
                        ),
                        for (final staff in shop['staff'] as List)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${staff['full_name']} (${staff['username']})',
                            ),
                            subtitle: Text(
                              '${staff['role']} · ${staff['is_active'] == true ? 'Enabled' : 'Disabled'}',
                            ),
                          ),
                        Wrap(
                          spacing: 12,
                          children: [
                            OutlinedButton(
                              onPressed: _busy || shop['deleting'] == true
                                  ? null
                                  : () => _action({
                                      'action': 'setShopActive',
                                      'shopId': shop['id'],
                                      'active': shop['is_active'] != true,
                                    }),
                              child: Text(
                                shop['is_active'] == true
                                    ? 'Pause shop'
                                    : 'Resume shop',
                              ),
                            ),
                            TextButton(
                              onPressed: _busy ? null : () => _delete(shop),
                              child: Text(
                                shop['deleting'] == true
                                    ? 'Finish deletion'
                                    : 'Delete shop and data',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteShopDialog extends StatefulWidget {
  final String name;
  const _DeleteShopDialog({required this.name});
  @override
  State<_DeleteShopDialog> createState() => _DeleteShopDialogState();
}

class _DeleteShopDialogState extends State<_DeleteShopDialog> {
  final _confirmation = TextEditingController();
  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Delete ${widget.name}?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'This permanently deletes the shop admin, all salesman accounts, shared inventory, customers, bills and settings. This cannot be undone. Data stored locally on phones is not erased.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _confirmation,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Type ${widget.name} to confirm',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _confirmation.text == widget.name
            ? () => Navigator.pop(context, true)
            : null,
        child: const Text('Permanently delete'),
      ),
    ],
  );
}
