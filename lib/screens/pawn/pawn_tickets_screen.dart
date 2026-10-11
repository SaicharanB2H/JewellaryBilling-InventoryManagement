import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/pawn_ticket_provider.dart';
import '../../providers/pawn_early_closure_provider.dart';
import '../../models/pawn_models.dart';
import 'pawn_new_ticket_screen.dart';
import 'pawn_early_closure_screen.dart';
import 'pawn_ticket_detail_screen.dart';
import '../../services/excel_export_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:open_file/open_file.dart';

class PawnTicketsScreen extends StatefulWidget {
  const PawnTicketsScreen({super.key});

  @override
  State<PawnTicketsScreen> createState() => _PawnTicketsScreenState();
}

class _PawnTicketsScreenState extends State<PawnTicketsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<PawnTicketProvider>(context, listen: false).loadPawnTickets();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Pawn Tickets',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: _showSearchDialog,
            tooltip: 'Search Tickets',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (String choice) {
              _handleMenuChoice(choice, context);
            },
            itemBuilder: (BuildContext context) {
              return [
                const PopupMenuItem<String>(
                  value: 'export_excel',
                  child: Row(
                    children: [
                      Icon(Icons.file_download, color: Colors.black54),
                      SizedBox(width: 10),
                      Text('Export to Excel'),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: Consumer<PawnTicketProvider>(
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
              // Filter options
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<PawnStatus>(
                        value: null,
                        decoration: InputDecoration(
                          labelText: 'Filter by Status',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: null,
                            child: Text('All Status', style: GoogleFonts.lato()),
                          ),
                          DropdownMenuItem(
                            value: PawnStatus.active,
                            child: Text('Active', style: GoogleFonts.lato()),
                          ),
                          DropdownMenuItem(
                            value: PawnStatus.overdue,
                            child: Text('Overdue', style: GoogleFonts.lato()),
                          ),
                          DropdownMenuItem(
                            value: PawnStatus.closed,
                            child: Text('Closed', style: GoogleFonts.lato()),
                          ),
                          DropdownMenuItem(
                            value: PawnStatus.auctionEligible,
                            child: Text('Auction Eligible', style: GoogleFonts.lato()),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            provider.loadPawnTicketsByStatus(value);
                          } else {
                            provider.loadPawnTickets();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              
              // Tickets list
              Expanded(
                child: ListView.builder(
                  itemCount: provider.pawnTickets.length,
                  itemBuilder: (context, index) {
                    final ticket = provider.pawnTickets[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _getStatusColor(ticket.status),
                          child: Text(
                            ticket.pawnTicketNumber.substring(ticket.pawnTicketNumber.length - 3),
                            style: GoogleFonts.lato(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          ticket.pawnTicketNumber,
                          style: GoogleFonts.lato(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${ticket.itemName} - ${ticket.netWeight}g',
                              style: GoogleFonts.lato(color: Colors.grey[600]),
                            ),
                            Text(
                              '₹${ticket.loanAmountGiven.toStringAsFixed(0)} | Due: ${_formatDate(ticket.dueDate)}',
                              style: GoogleFonts.lato(
                                color: ticket.status == PawnStatus.overdue ? Colors.red : Colors.grey[600],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: _getStatusColor(ticket.status),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                ticket.status.toString().split('.').last,
                                style: GoogleFonts.lato(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert, size: 20),
                              onSelected: (String choice) {
                                _handleTicketMenuChoice(choice, context, ticket);
                              },
                              itemBuilder: (BuildContext context) {
                                return [
                                  if (ticket.status == PawnStatus.active || ticket.status == PawnStatus.overdue)
                                    const PopupMenuItem<String>(
                                      value: 'early_closure',
                                      child: Row(
                                        children: [
                                          Icon(Icons.lock_open, color: Colors.red),
                                          SizedBox(width: 10),
                                          Text('Early Closure'),
                                        ],
                                      ),
                                    ),
                                  const PopupMenuItem<String>(
                                    value: 'recheck',
                                    child: Row(
                                      children: [
                                        Icon(Icons.refresh, color: Colors.blue),
                                        SizedBox(width: 10),
                                        Text('Recheck Details'),
                                      ],
                                    ),
                                  ),
                                ];
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PawnTicketDetailScreen(ticketId: ticket.id!),
                            ),
                          );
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
              builder: (context) => const PawnNewTicketScreen(),
            ),
          ).then((value) {
            if (value == true) {
              Provider.of<PawnTicketProvider>(context, listen: false).loadPawnTickets();
            }
          });
        },
        backgroundColor: const Color(0xFFFFD700),
        foregroundColor: Colors.black87,
        child: const Icon(Icons.add),
      ),
    );
  }

  Color _getStatusColor(PawnStatus status) {
    switch (status) {
      case PawnStatus.active:
        return Colors.blue;
      case PawnStatus.overdue:
        return Colors.red;
      case PawnStatus.closed:
        return Colors.green;
      case PawnStatus.auctionEligible:
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _handleMenuChoice(String choice, BuildContext context) async {
    final ticketProvider = Provider.of<PawnTicketProvider>(context, listen: false);
    
    switch (choice) {
      case 'export_excel':
        _exportToExcel(context, ticketProvider);
        break;
    }
  }

  Future<void> _exportToExcel(BuildContext context, PawnTicketProvider ticketProvider) async {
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
      
      // Get all tickets for export
      final tickets = await ticketProvider.getAllTicketsForExport();
      
      // Export to Excel
      final excelService = ExcelExportService();
      final filePath = await excelService.exportPawnTicketsToExcel(tickets);
      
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
            content: Text('Export failed'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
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

  void _showSearchDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Search Tickets', style: GoogleFonts.lato(fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: 'Enter ticket number or item name...',
              prefixIcon: Icon(Icons.search),
            ),
            onSubmitted: (value) {
              _performSearch(value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text('Cancel', style: GoogleFonts.lato()),
            ),
            TextButton(
              onPressed: () {
                _performSearch(controller.text);
                Navigator.of(context).pop();
              },
              child: Text('Search', style: GoogleFonts.lato(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _performSearch(String query) async {
    if (query.isEmpty) {
      Provider.of<PawnTicketProvider>(context, listen: false).resetToAllTickets();
      return;
    }

    final ticketProvider = Provider.of<PawnTicketProvider>(context, listen: false);
    final searchResults = await ticketProvider.searchTickets(query);
    ticketProvider.updateTickets(searchResults);
  }

  Future<void> _handleTicketMenuChoice(String choice, BuildContext context, PawnTicket ticket) async {
    switch (choice) {
      case 'early_closure':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PawnEarlyClosureScreen(ticket: ticket),
          ),
        ).then((value) {
          if (value == true) {
            // Refresh the tickets list
            Provider.of<PawnTicketProvider>(context, listen: false).loadPawnTickets();
          }
        });
        break;
      case 'recheck':
        _recheckTicketDetails(context, ticket);
        break;
    }
  }

  Future<void> _recheckTicketDetails(BuildContext context, PawnTicket ticket) async {
    try {
      final earlyClosureProvider = Provider.of<PawnEarlyClosureProvider>(context, listen: false);
      await earlyClosureProvider.recheckTicketDetails(ticket.id!);
      
      // Refresh the tickets list
      Provider.of<PawnTicketProvider>(context, listen: false).loadPawnTickets();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ticket details rechecked successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to recheck ticket: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}