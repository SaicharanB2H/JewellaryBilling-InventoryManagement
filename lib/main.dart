import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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
import 'screens/pawn/pawn_dashboard_screen.dart';

void main() {
  runApp(const JewelryShopApp());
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
        home: const DashboardScreen(),
      ),
    );
  }
}
