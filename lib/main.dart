import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'providers/customer_provider.dart';
import 'providers/product_provider.dart';
import 'providers/invoice_provider.dart';
import 'providers/rate_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/pawn_customer_provider.dart';
import 'providers/pawn_ticket_provider.dart';
import 'providers/pawn_repayment_provider.dart';
import 'providers/pawn_renewal_provider.dart';
import 'providers/pawn_closure_provider.dart';
import 'providers/pawn_early_closure_provider.dart';
import 'theme/app_theme.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'services/cloud_store.dart';
import 'screens/auth/cloud_auth_gate.dart';
import 'screens/auth/salesman_home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://hfrehsyvndazomdfmexv.supabase.co',
    publishableKey: 'sb_publishable_6m_PcLfWXTnttlGJjpnsPw_mXnCgEt_',
  );
  CloudStore.enabled = true;
  runApp(const CloudAuthGate());
}

class JewelryShopApp extends StatelessWidget {
  const JewelryShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => InvoiceProvider()),
        ChangeNotifierProvider(create: (_) => RateProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
        ChangeNotifierProvider(create: (_) => InventoryProvider()),
        ChangeNotifierProvider(create: (_) => PawnCustomerProvider()),
        ChangeNotifierProvider(create: (_) => PawnTicketProvider()),
        ChangeNotifierProvider(create: (_) => PawnRepaymentProvider()),
        ChangeNotifierProvider(create: (_) => PawnRenewalProvider()),
        ChangeNotifierProvider(create: (_) => PawnClosureProvider()),
        ChangeNotifierProvider(create: (_) => PawnEarlyClosureProvider()),
      ],
      child: MaterialApp(
        title: 'JewelMitra',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: CloudStore.isAdmin
            ? const DashboardScreen()
            : const SalesmanHomeScreen(),
      ),
    );
  }
}
