import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../main.dart';
import '../../services/cloud_store.dart';
import '../../theme/app_theme.dart';
import 'shop_login_screen.dart';

class CloudAuthGate extends StatefulWidget {
  const CloudAuthGate({super.key});
  @override
  State<CloudAuthGate> createState() => _CloudAuthGateState();
}

class _CloudAuthGateState extends State<CloudAuthGate> {
  late Future<ShopStaff?> _profile;
  StreamSubscription<AuthState>? _subscription;
  @override
  void initState() {
    super.initState();
    _profile = CloudStore.loadActor();
    _subscription = CloudStore.client.auth.onAuthStateChange.listen((event) {
      if ([
        AuthChangeEvent.signedIn,
        AuthChangeEvent.signedOut,
        AuthChangeEvent.userUpdated,
      ].contains(event.event)) {
        _refresh();
      }
    });
  }

  void _refresh() {
    if (mounted) {
      setState(() {
        _profile = CloudStore.loadActor();
      });
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ShopStaff?>(
    future: _profile,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          snapshot.hasData) {
        return JewelryShopApp(key: ValueKey(snapshot.data!.authId));
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: snapshot.connectionState != ConnectionState.done
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : snapshot.hasError
            ? Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Could not open your shop account: ${snapshot.error}',
                        ),
                        TextButton(
                          onPressed: _refresh,
                          child: const Text('Retry'),
                        ),
                        TextButton(
                          onPressed: () async {
                            await CloudStore.client.auth.signOut();
                            _refresh();
                          },
                          child: const Text('Back to login'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : ShopLoginScreen(onSignedIn: _refresh),
      );
    },
  );
}
