import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/pawn_customer_provider.dart';
import '../../providers/pawn_ticket_provider.dart';
import '../../services/excel_export_service.dart';
import 'pawn_customers_screen.dart';
import 'pawn_tickets_screen.dart';
import 'pawn_new_ticket_screen.dart';
import '../../theme/app_theme.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:open_file/open_file.dart';

class PawnDashboardScreen extends StatefulWidget {
  const PawnDashboardScreen({super.key});

  @override
  State<PawnDashboardScreen> createState() => _PawnDashboardScreenState();
}

class _PawnDashboardScreenState extends State<PawnDashboardScreen> with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadData() async {
    final dashboardProvider = Provider.of<DashboardProvider>(context, listen: false);
    await dashboardProvider.loadPawnDashboardData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Load data when dependencies change (like when returning from another screen)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  @override
  void didUpdateWidget(PawnDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload data when widget is updated
    _loadData();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Reload data when app resumes
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadData();
      });
    }
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Pawn Dashboard',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (String choice) {
              _handleMenuChoice(choice, context);
            },
            itemBuilder: (BuildContext context) {
              return [
                const PopupMenuItem<String>(
                  value: 'refresh',
                  child: Row(
                    children: [
                      Icon(Icons.refresh, color: Colors.black54),
                      SizedBox(width: 10),
                      Text('Refresh Data'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'export_all',
                  child: Row(
                    children: [
                      Icon(Icons.file_download, color: Colors.black54),
                      SizedBox(width: 10),
                      Text('Export All Data'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'share_all',
                  child: Row(
                    children: [
                      Icon(Icons.share, color: Colors.black54),
                      SizedBox(width: 10),
                      Text('Share All Data'),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: Consumer<DashboardProvider>(
        builder: (context, dashboardProvider, child) {
          final pawnData = dashboardProvider.pawnDashboardData;
          
          return RefreshIndicator(
            onRefresh: () async {
              await dashboardProvider.loadPawnDashboardData();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dashboard Metrics Cards
                  _buildMetricsCard(pawnData),
                  
                  const SizedBox(height: 20),
                  
                  // Quick Actions
                  _buildQuickActions(),
                  
                  const SizedBox(height: 20),
                  
                  // Recent Activity
                  _buildRecentActivity(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricsCard(Map<String, dynamic> pawnData) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: AppColors.navyGradient,
          border: Border.all(
            color: AppColors.actionBlue.withOpacity(0.35),
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Text(
              'Pawn Overview',
              style: GoogleFonts.playfairDisplay(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildMetricCard(
                  'Active Loans',
                  pawnData['activeLoans']?.toString() ?? '0',
                  Colors.blue,
                ),
                _buildMetricCard(
                  'Overdue',
                  pawnData['overdueLoans']?.toString() ?? '0',
                  Colors.red,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildMetricCard(
                  'Principal',
                  '₹${pawnData['totalPrincipalOutstanding']?.toStringAsFixed(0) ?? '0'}',
                  Colors.green,
                ),
                _buildMetricCard(
                  'Interest',
                  '₹${pawnData['totalInterestOutstanding']?.toStringAsFixed(0) ?? '0'}',
                  Colors.orange,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, Color color) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            title,
            style: GoogleFonts.lato(
              fontSize: 12,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.lato(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quick Actions',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.person_add,
                    title: 'New Customer',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PawnCustomersScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.receipt_long,
                    title: 'New Pawn',
                    color: Colors.green,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PawnNewTicketScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.list_alt,
                    title: 'All Tickets',
                    color: Colors.orange,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PawnTicketsScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.account_balance_wallet,
                    title: 'Repayments',
                    color: Colors.purple,
                    onTap: () {
                      // Navigate to repayments screen
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PawnTicketsScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 32,
                color: color,
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: GoogleFonts.lato(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent Activity',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            // TODO: Implement recent activity list
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Recent pawn activities will be shown here...',
                style: GoogleFonts.lato(
                  color: Colors.grey[600],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleMenuChoice(String choice, BuildContext context) async {
    final dashboardProvider = Provider.of<DashboardProvider>(context, listen: false);
    
    switch (choice) {
      case 'refresh':
        await dashboardProvider.loadPawnDashboardData();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data refreshed successfully'),
            backgroundColor: Colors.green,
          ),
        );
        break;
      case 'export_all':
        _exportAllData(context);
        break;
      case 'share_all':
        _shareAllData(context);
        break;
    }
  }

  Future<void> _exportAllData(BuildContext context) async {
    try {
      // Request permissions
      await _requestStoragePermission();
      
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Exporting data...'),
          duration: Duration(seconds: 2),
        ),
      );
      
      // Get providers
      final ticketProvider = Provider.of<PawnTicketProvider>(context, listen: false);
      final customerProvider = Provider.of<PawnCustomerProvider>(context, listen: false);
      
      // Get all data for export
      final tickets = await ticketProvider.getAllTicketsForExport();
      final customers = await customerProvider.getAllCustomersForExport();
      
      print('Exporting ${tickets.length} tickets and ${customers.length} customers');
      
      if (tickets.isEmpty && customers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No data available for export'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      
      // Export to Excel
      final excelService = ExcelExportService();
      final filePath = await excelService.exportAllPawnDataToExcel(
        tickets: tickets,
        customers: customers,
      );
      
      if (filePath != null) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Exported successfully: $filePath'),
            action: SnackBarAction(
              label: 'Open',
              onPressed: () {
                OpenFile.open(filePath);
              },
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Export failed - file path is null'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Export error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _shareAllData(BuildContext context) async {
    try {
      // Request permissions
      await _requestStoragePermission();
      
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preparing data for sharing...'),
          duration: Duration(seconds: 2),
        ),
      );
      
      // Get providers
      final ticketProvider = Provider.of<PawnTicketProvider>(context, listen: false);
      final customerProvider = Provider.of<PawnCustomerProvider>(context, listen: false);
      
      // Get all data for export
      final tickets = await ticketProvider.getAllTicketsForExport();
      final customers = await customerProvider.getAllCustomersForExport();
      
      print('Sharing ${tickets.length} tickets and ${customers.length} customers');
      
      if (tickets.isEmpty && customers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No data available for sharing'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      
      // Export to Excel and get file path
      final excelService = ExcelExportService();
      final filePath = await excelService.exportAllPawnDataToExcel(
        tickets: tickets,
        customers: customers,
      );
      
      if (filePath != null) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File created successfully, opening share dialog...'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Open the file directly using OpenFile
        await OpenFile.open(filePath);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to prepare data for sharing'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Share error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Share failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _requestStoragePermission() async {
    if (await Permission.storage.request().isGranted) {
      // Permission already granted
    } else {
      await Permission.storage.request();
    }
  }
}