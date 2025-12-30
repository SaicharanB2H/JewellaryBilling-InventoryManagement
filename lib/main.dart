import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'providers/customer_provider.dart';
import 'providers/product_provider.dart';
import 'providers/invoice_provider.dart';
import 'providers/rate_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/inventory_provider.dart';
import 'screens/dashboard/dashboard_screen.dart';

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
      ],
      child: MaterialApp(
        title: 'Jewelry Shop Billing',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.amber,
          primaryColor: const Color(0xFFFFD700),
          scaffoldBackgroundColor: Colors.grey[100], // Lighter background for better contrast
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFFFD700),
            foregroundColor: Colors.black87, // Darker text for better visibility
            elevation: 2,
          ),
          cardTheme: CardThemeData(
            elevation: 4,
            color: Colors.white, // White cards for better contrast
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD700),
              foregroundColor: Colors.black87, // Darker text on buttons
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          textTheme: GoogleFonts.latoTextTheme(
            const TextTheme(
              bodyMedium: TextStyle(color: Colors.black87),
              bodySmall: TextStyle(color: Colors.black54),
              titleMedium: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        home: const DashboardScreen(),
      ),
    );
  }
}
