import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/billing/bills_history_screen.dart';
import '../screens/billing/new_bill_screen.dart';
import '../screens/customers/customers_screen.dart';
import '../screens/inventory/inventory_dashboard_screen.dart';
import '../screens/inventory/add_item_screen.dart';
import '../screens/inventory/scan_screen.dart';
import '../screens/inventory/all_items_screen.dart';
import '../screens/inventory/inventory_reports_screen.dart';
import '../update_shop_name_screen.dart'; // Add this import

class MainDrawer extends StatelessWidget {
  const MainDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          // Header
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
              ),
            ),
            accountName: Text(
              'BhargavCharan admin',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.black87, // Darker text for better visibility
              ),
            ),
            accountEmail: Text(
              'saicharanb2h@gmail.com',
              style: GoogleFonts.lato(
                fontSize: 14,
                color: Colors.black54, // Darker text for better visibility
              ),
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              child: Icon(
                Icons.store,
                color: Colors.amber[800],
                size: 32,
              ),
            ),
          ),
          // Navigation Items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildDrawerItem(
                  icon: Icons.home,
                  title: 'Dashboard',
                  onTap: () {
                    Navigator.popUntil(context, ModalRoute.withName('/'));
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.receipt_long,
                  title: 'New Bill',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const NewBillScreen(),
                      ),
                    );
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.history,
                  title: 'Bills History',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BillsHistoryScreen(),
                      ),
                    );
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.people,
                  title: 'Customers',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CustomersScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                // Inventory Section
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'INVENTORY',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.inventory,
                  title: 'Dashboard',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const InventoryDashboardScreen(),
                      ),
                    );
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.add,
                  title: 'Add New Item',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AddItemScreen(),
                      ),
                    );
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.qr_code_scanner,
                  title: 'Scan Item',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ScanScreen(),
                      ),
                    );
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.list,
                  title: 'All Items',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AllItemsScreen(),
                      ),
                    );
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.bar_chart,
                  title: 'Reports',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const InventoryReportsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                // Settings Section
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'SETTINGS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.store,
                  title: 'Update Shop Name',
                  onTap: () async {
                    Navigator.pop(context);
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const UpdateShopNameScreen(),
                      ),
                    );
                    // If shop name was updated, refresh the app
                    if (result == true) {
                      // Show a snackbar to indicate success
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Shop name updated successfully!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    }
                  },
                ),
                const Spacer(),
                _buildDrawerItem(
                  icon: Icons.help_outline,
                  title: 'Help & Support',
                  onTap: () {
                    Navigator.pop(context);
                    // Show help dialog
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.info_outline,
                  title: 'About',
                  onTap: () {
                    Navigator.pop(context);
                    _showAboutDialog(context);
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.black87), // Changed from amber to black for better visibility
      title: Text(title, style: GoogleFonts.lato(fontWeight: FontWeight.w500, color: Colors.black87)),
      onTap: onTap,
      dense: true,
    );
  }

  void _showAboutDialog(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'Jewelry Shop Billing',
      applicationVersion: '1.0.0',
      applicationIcon: Container(
        width: 60,
        height: 60,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
          ),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.store,
          color: Colors.white,
          size: 30,
        ),
      ),
      children: [
        const SizedBox(height: 16),
        Text(
          'A comprehensive billing and inventory management solution for jewelry shops.',
          style: GoogleFonts.lato(fontSize: 14),
        ),
        const SizedBox(height: 8),
        Text(
          'Developed with Flutter and SQLite',
          style: GoogleFonts.lato(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }
}