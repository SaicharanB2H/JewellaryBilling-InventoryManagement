import 'package:flutter/material.dart';
import '../../services/cloud_store.dart';

class ShopLoginScreen extends StatefulWidget {
  final VoidCallback onSignedIn;
  const ShopLoginScreen({super.key, required this.onSignedIn});
  @override
  State<ShopLoginScreen> createState() => _ShopLoginScreenState();
}

class _ShopLoginScreenState extends State<ShopLoginScreen> {
  final _id = TextEditingController(),
      _password = TextEditingController(),
      _name = TextEditingController(),
      _code = TextEditingController(),
      _confirm = TextEditingController();
  bool _setup = false, _busy = false;
  String _message = '';
  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      if (_setup) {
        if (_password.text != _confirm.text) {
          throw StateError('Passwords do not match');
        }
        final result = await CloudStore.client.functions.invoke(
          'jm-manage-staff',
          body: {
            'action': 'setup',
            'setupCode': _code.text.trim(),
            'username': _id.text.trim(),
            'name': _name.text.trim(),
            'password': _password.text,
          },
        );
        if (result.data['ok'] != true) {
          throw StateError(result.data['error']?.toString() ?? 'Setup failed');
        }
      }
      await CloudStore.client.auth.signInWithPassword(
        email: CloudStore.loginEmail(_id.text),
        password: _password.text,
      );
      if (mounted) widget.onSignedIn();
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = _setup
              ? 'Could not create admin account. Check the one-time code, use a unique login ID and a password of at least 10 characters.'
              : 'Could not sign in. Check your login ID, password and internet connection.';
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
    for (final c in [_id, _password, _name, _code, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Jewel Mitra')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              _setup ? 'Set up the shop admin' : 'Sign in',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            const Text(
              'Use the login ID and password provided by the admin. Internet is required for shared inventory and billing.',
            ),
            if (_setup) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _code,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'One-time setup code',
                ),
                obscureText: true,
              ),
              TextField(
                controller: _name,
                enabled: !_busy,
                decoration: const InputDecoration(labelText: 'Admin name'),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _id,
              enabled: !_busy,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Login ID'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              enabled: !_busy,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
            if (_setup)
              TextField(
                controller: _confirm,
                enabled: !_busy,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                ),
              ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Please wait...'
                    : _setup
                    ? 'Create admin and sign in'
                    : 'Sign in',
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _setup = !_setup;
                      _message = '';
                    }),
              child: Text(
                _setup ? 'Back to sign in' : 'First time? Set up admin',
              ),
            ),
            if (_message.isNotEmpty) Text(_message),
          ],
        ),
      ),
    ),
  );
}
