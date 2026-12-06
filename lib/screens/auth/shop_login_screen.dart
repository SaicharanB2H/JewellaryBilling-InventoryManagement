import 'package:flutter/material.dart';
import '../../services/cloud_store.dart';

class ShopLoginScreen extends StatefulWidget {
  final VoidCallback onSignedIn;
  const ShopLoginScreen({super.key, required this.onSignedIn});
  @override
  State<ShopLoginScreen> createState() => _ShopLoginScreenState();
}

class _ShopLoginScreenState extends State<ShopLoginScreen> {
  final _id = TextEditingController(), _password = TextEditingController();
  bool _busy = false;
  String _message = '';
  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await CloudStore.client.auth.signInWithPassword(
        email: CloudStore.loginEmail(_id.text),
        password: _password.text,
      );
      if (mounted) widget.onSignedIn();
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Could not sign in. Check your login ID, password and internet connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _id.dispose();
    _password.dispose();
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
            Text('Sign in', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            const Text(
              'Super users, shop admins and salesmen sign in here. Use your assigned login ID and password. Internet is required.',
            ),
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
              onSubmitted: _busy ? null : (_) => _submit(),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Please wait...' : 'Sign in'),
            ),
            if (_message.isNotEmpty) Text(_message),
          ],
        ),
      ),
    ),
  );
}
