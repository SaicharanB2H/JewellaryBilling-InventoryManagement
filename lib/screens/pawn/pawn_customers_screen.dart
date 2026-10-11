import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/pawn_customer_provider.dart';
import '../../models/pawn_models.dart';
import 'pawn_add_customer_screen.dart';

class PawnCustomersScreen extends StatefulWidget {
  const PawnCustomersScreen({super.key});

  @override
  State<PawnCustomersScreen> createState() => _PawnCustomersScreenState();
}

class _PawnCustomersScreenState extends State<PawnCustomersScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<PawnCustomerProvider>(context, listen: false).loadCustomers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Pawn Customers',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              _showSearchDialog();
            },
          ),
        ],
      ),
      body: Consumer<PawnCustomerProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.error != null) {
            return Center(
              child: Text(
                provider.error!,
                style: GoogleFonts.lato(color: Colors.red),
              ),
            );
          }

          return Column(
            children: [
              // Search bar
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search customers...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onChanged: (value) {
                    // Search functionality will be implemented here
                  },
                ),
              ),
              
              // Customer list
              Expanded(
                child: ListView.builder(
                  itemCount: provider.customers.length,
                  itemBuilder: (context, index) {
                    final customer = provider.customers[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.grey[200],
                          child: Text(
                            customer.fullName.substring(0, 1).toUpperCase(),
                            style: GoogleFonts.lato(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          customer.fullName,
                          style: GoogleFonts.lato(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          customer.mobileNumber,
                          style: GoogleFonts.lato(color: Colors.grey[600]),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          // Show customer details
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const PawnAddCustomerScreen(),
            ),
          ).then((value) {
            if (value == true) {
              Provider.of<PawnCustomerProvider>(context, listen: false).loadCustomers();
            }
          });
        },
        backgroundColor: const Color(0xFFFFD700),
        foregroundColor: Colors.black87,
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showSearchDialog() {
    showDialog(
      context: context,
      builder: (context) {
        final searchController = TextEditingController();
        return AlertDialog(
          title: Text('Search Customers', style: GoogleFonts.lato()),
          content: TextField(
            controller: searchController,
            decoration: InputDecoration(
              hintText: 'Enter name or mobile number',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.lato()),
            ),
            ElevatedButton(
              onPressed: () async {
                final provider = Provider.of<PawnCustomerProvider>(context, listen: false);
                final results = await provider.searchCustomers(searchController.text);
                Navigator.pop(context);
                // Handle search results
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFD700),
                foregroundColor: Colors.black87,
              ),
              child: Text('Search', style: GoogleFonts.lato()),
            ),
          ],
        );
      },
    );
  }
}