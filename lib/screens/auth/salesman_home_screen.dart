import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/rate_provider.dart';
import '../../services/cloud_store.dart';
import '../billing/new_bill_screen.dart';
import '../billing/bills_history_screen.dart';

class SalesmanHomeScreen extends StatelessWidget {
  const SalesmanHomeScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Sales counter'),
      actions: [
        IconButton(
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout),
          onPressed: () => CloudStore.client.auth.signOut(),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          CloudStore.actor?.name ?? 'Salesman',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text('Login ID: ${CloudStore.actor?.username ?? ''}'),
        const SizedBox(height: 24),
        const Text(
          'Scan inventory items and make bills using the prices set by the admin.',
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Scan items and make a bill'),
          onPressed: () async {
            await context.read<RateProvider>().loadRates();
            if (context.mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NewBillScreen()),
              );
            }
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.receipt_long),
          label: const Text('My bills'),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const BillsHistoryScreen()),
          ),
        ),
      ],
    ),
  );
}
