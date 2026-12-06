import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../screens/billing/bills_history_screen.dart';
import '../screens/billing/new_bill_screen.dart';
import '../screens/customers/customers_screen.dart';
import '../screens/inventory/inventory_dashboard_screen.dart';
import '../screens/inventory/add_item_screen.dart';
import '../screens/inventory/scan_screen.dart';
import '../screens/inventory/all_items_screen.dart';
import '../screens/inventory/inventory_reports_screen.dart';
import '../screens/pawn/pawn_dashboard_screen.dart';
import '../update_shop_name_screen.dart'; // Add this import
import '../services/cloud_store.dart';
import '../screens/auth/staff_management_screen.dart';
import '../screens/auth/legacy_import_screen.dart';

class MainDrawer extends StatelessWidget {
  const MainDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    if (!CloudStore.isAdmin)
      return Drawer(
        child: SafeArea(
          child: ListTile(
            title: const Text('Sign out'),
            onTap: () => CloudStore.client.auth.signOut(),
          ),
        ),
      );
    return Drawer(
      child: Column(
        children: [
          // Header
          UserAccountsDrawerHeader(
            margin: EdgeInsets.zero,
            decoration: const BoxDecoration(gradient: AppColors.navyGradient),
            accountName: Text(
              CloudStore.actor?.name ?? 'admin',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.white,
              ),
            ),
            accountEmail: Text(
              CloudStore.actor?.username ?? 'Admin',
              style: GoogleFonts.lato(
                fontSize: 14,
                color: const Color(0xFF94A3B8),
              ),
            ),
            currentAccountPicture: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1E293B),
                border: Border.all(color: AppColors.accentOnDark, width: 2),
              ),
              child: const Icon(
                Icons.store,
                color: AppColors.accentOnDark,
                size: 32,
              ),
            ),
          ),
          // Navigation Items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              physics: const ClampingScrollPhysics(),
              children: [
                if (CloudStore.enabled) ...[
                  _buildDrawerItem(
                    icon: Icons.manage_accounts,
                    title: 'Salesman accounts',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const StaffManagementScreen(),
                        ),
                      );
                    },
                  ),
                  if (CloudStore.actor?.legacyShop == true)
                    _buildDrawerItem(
                      icon: Icons.cloud_upload,
                      title: 'Import this phone’s old data',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LegacyImportScreen(),
                          ),
                        );
                      },
                    ),
                  _buildDrawerItem(
                    icon: Icons.logout,
                    title: 'Sign out',
                    onTap: () => CloudStore.client.auth.signOut(),
                  ),
                ],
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
                // Pawn Section
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'PAWN',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.account_balance,
                  title: 'Pawn Dashboard',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PawnDashboardScreen(),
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
                const SizedBox(height: 8),
              ],
            ),
          ),
          const Divider(height: 1),
          _buildDrawerItem(
            icon: Icons.help_outline,
            title: 'Help & Support',
            onTap: () {
              Navigator.pop(context);
              _showHelpDialog(context);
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
          SafeArea(top: false, child: const SizedBox(height: 4)),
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
      leading: Icon(
        icon,
        color: Colors.black87,
      ), // Changed from amber to black for better visibility
      title: Text(
        title,
        style: GoogleFonts.lato(
          fontWeight: FontWeight.w500,
          color: Colors.black87,
        ),
      ),
      onTap: onTap,
      dense: true,
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.help_outline, color: AppColors.actionBlue),
            const SizedBox(width: 8),
            Text(
              'Help & Support',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'For technical support or inquiries:',
              style: GoogleFonts.lato(fontSize: 14),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.email, size: 16, color: Colors.black54),
                const SizedBox(width: 8),
                Text(
                  'support@kgsw.store',
                  style: GoogleFonts.lato(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'JewelMitra',
      applicationVersion: '1.0.0',
      applicationIcon: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          gradient: AppColors.navyGradient,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.accentOnDark, width: 2),
        ),
        child: const Icon(
          Icons.diamond_outlined,
          color: AppColors.accentOnDark,
          size: 30,
        ),
      ),
      children: [
        const SizedBox(height: 16),
        Text(
          'JewelMitra - A comprehensive billing and inventory management solution for jewelry shops.',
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
