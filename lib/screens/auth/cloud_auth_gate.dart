import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../main.dart';
import '../../services/cloud_store.dart';
import '../../theme/app_theme.dart';
import 'shop_login_screen.dart';
import 'super_user_screen.dart';

class CloudAuthGate extends StatefulWidget {
  const CloudAuthGate({super.key});
  @override
  State<CloudAuthGate> createState() => _CloudAuthGateState();
}

class _CloudAuthGateState extends State<CloudAuthGate>
    with WidgetsBindingObserver {
  late Future<ShopStaff?> _profile;
  StreamSubscription<AuthState>? _subscription;
  Timer? _accessTimer;
  bool _checking = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    _accessTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkAccess(),
    );
  }

  Future<void> _checkAccess() async {
    if (_checking || CloudStore.actor == null) return;
    _checking = true;
    try {
      await CloudStore.loadActor();
    } catch (_) {
      if (CloudStore.client.auth.currentUser == null) _refresh();
    } finally {
      _checking = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkAccess();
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
    _accessTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ShopStaff?>(
    future: _profile,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          snapshot.hasData) {
        if (snapshot.data!.isSuperUser) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            home: const SuperUserScreen(),
          );
        }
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
