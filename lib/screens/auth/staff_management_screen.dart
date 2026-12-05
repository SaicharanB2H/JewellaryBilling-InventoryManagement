import 'package:flutter/material.dart';
import '../../services/cloud_store.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});
  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  final _id = TextEditingController(),
      _name = TextEditingController(),
      _password = TextEditingController();
  List<ShopStaff> _staff = [];
  bool _busy = false;
  String _message = '';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      CloudStore.requireAdmin();
      final rows = await CloudStore.rows('jm_staff');
      if (mounted) {
        setState(() {
          _staff = rows.map(ShopStaff.fromMap).toList();
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Could not load staff: $error';
        });
      }
    }
  }

  Future<void> _action(Map<String, dynamic> body) async {
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      final result = await CloudStore.client.functions.invoke(
        'jm-manage-staff',
        body: body,
      );
      if (result.data['ok'] != true) {
        throw StateError(result.data['error'].toString());
      }
      if (body['action'] == 'createSalesman') {
        _id.clear();
        _name.clear();
        _password.clear();
      }
      await _load();
      if (mounted) {
        setState(() {
          _message = 'Account updated.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message =
              'Could not update account. Check your connection, use a unique ID and a password of at least 10 characters.';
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
  void dispose() {
    _id.dispose();
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!CloudStore.isAdmin) {
      return const Scaffold(body: Center(child: Text('Admin access required')));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salesman accounts'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Create a salesman',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const Text(
            'Salesmen can scan existing items, make bills and view their own bills. Prices and inventory are controlled by admin.',
          ),
          TextField(
            controller: _name,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Salesman name'),
          ),
          TextField(
            controller: _id,
            enabled: !_busy,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Login ID',
              helperText:
                  '3–50 lowercase letters, numbers, dots, hyphens or underscores',
            ),
          ),
          TextField(
            controller: _password,
            enabled: !_busy,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              helperText: 'At least 10 characters',
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _busy
                ? null
                : () => _action({
                    'action': 'createSalesman',
                    'username': _id.text.trim(),
                    'name': _name.text.trim(),
                    'password': _password.text,
                  }),
            child: Text(_busy ? 'Please wait...' : 'Create salesman'),
          ),
          if (_message.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(_message),
            ),
          const Divider(),
          for (final staff in _staff)
            ListTile(
              title: Text(staff.name),
              subtitle: Text('${staff.username} • ${staff.role}'),
              trailing: staff.isAdmin
                  ? const Text('Admin')
                  : Switch(
                      value: staff.active,
                      onChanged: _busy
                          ? null
                          : (value) => _action({
                              'action': 'setActive',
                              'id': staff.id,
                              'active': value,
                            }),
                    ),
            ),
        ],
      ),
    );
  }
}
