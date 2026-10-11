import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import '../../providers/pawn_ticket_provider.dart';
import '../../providers/pawn_customer_provider.dart';
import '../../models/pawn_models.dart';
import '../../services/pdf_service.dart';
import 'package:printing/printing.dart';

class PawnTicketDetailScreen extends StatefulWidget {
  final int ticketId;
  const PawnTicketDetailScreen({super.key, required this.ticketId});

  @override
  State<PawnTicketDetailScreen> createState() => _PawnTicketDetailScreenState();
}

class _PawnTicketDetailScreenState extends State<PawnTicketDetailScreen> {
  PawnTicket? _ticket;
  PawnCustomer? _customer;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTicketDetails();
  }

  Future<void> _loadTicketDetails() async {
    try {
      final ticketProvider = Provider.of<PawnTicketProvider>(context, listen: false);
      final customerProvider = Provider.of<PawnCustomerProvider>(context, listen: false);

      final ticket = await ticketProvider.getPawnTicketById(widget.ticketId);
      if (ticket != null) {
        final customer = await customerProvider.getCustomerById(ticket.customerId);
        
        setState(() {
          _ticket = ticket;
          _customer = customer;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showErrorDialog('Failed to load ticket details: $e');
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Error', style: GoogleFonts.lato(fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('OK', style: GoogleFonts.lato()),
          ),
        ],
      ),
    );
  }

  Future<void> _generateAndShareBill() async {
    if (_ticket != null && _customer != null) {
      try {
        final pdfService = PdfService();
        await pdfService.saveAndSharePawnTicketPdf(
          ticket: _ticket!,
          customer: _customer!,
        );
      } catch (e) {
        _showErrorDialog('Failed to generate bill: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Ticket Details',
            style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
          ),
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_ticket == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Ticket Details',
            style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
          ),
          elevation: 0,
        ),
        body: const Center(
          child: Text('Ticket not found'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Ticket Details',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _generateAndShareBill,
            tooltip: 'Share Bill',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ticket Information Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ticket Information',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('Ticket Number:', _ticket!.pawnTicketNumber),
                    _buildInfoRow('Date:', _ticket!.pawnDate.toString().split(' ')[0]),
                    _buildInfoRow('Due Date:', _ticket!.dueDate.toString().split(' ')[0]),
                    _buildInfoRow('Status:', _ticket!.status.toString().split('.').last.toUpperCase()),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Customer Information Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Customer Information',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_customer != null) ...[
                      _buildInfoRow('Name:', _customer!.fullName),
                      _buildInfoRow('Mobile:', _customer!.mobileNumber),
                      _buildInfoRow('Address:', _customer!.address),
                      if (_customer!.governmentIdType != null && _customer!.governmentIdNumber != null)
                        _buildInfoRow('ID:', '${_customer!.governmentIdType} - ${_customer!.governmentIdNumber}'),
                    ],
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Item Details Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Item Details',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('Item Name:', _ticket!.itemName),
                    _buildInfoRow('Item Type:', _ticket!.itemType.toString().split('.').last.toUpperCase()),
                    _buildInfoRow('Gross Weight:', '${_ticket!.grossWeight.toStringAsFixed(3)} g'),
                    _buildInfoRow('Stone Weight:', '${_ticket!.stoneWeight.toStringAsFixed(3)} g'),
                    _buildInfoRow('Net Weight:', '${_ticket!.netWeight.toStringAsFixed(3)} g'),
                    _buildInfoRow('Purity:', _ticket!.purity.toString()),
                    _buildInfoRow('Quantity:', _ticket!.quantity.toString()),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Loan Details Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Loan Details',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('Loan Amount:', '₹${_ticket!.loanAmountGiven.toStringAsFixed(2)}'),
                    _buildInfoRow('Interest Type:', _ticket!.interestType.toString().split('.').last.toUpperCase()),
                    _buildInfoRow('Interest Rate:', '${_ticket!.interestPercentage.toStringAsFixed(2)}%'),
                    _buildInfoRow('Loan Duration:', '${_ticket!.loanDuration} days'),
                    _buildInfoRow('Gold Rate:', '₹${_ticket!.goldRateOnPawnDate.toStringAsFixed(2)}/g'),
                    _buildInfoRow('Principal Outstanding:', '₹${_ticket!.totalPrincipalOutstanding.toStringAsFixed(2)}'),
                    _buildInfoRow('Interest Outstanding:', '₹${_ticket!.totalInterestOutstanding.toStringAsFixed(2)}'),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Notes Card
            if (_ticket!.notes != null && _ticket!.notes!.isNotEmpty) ...[
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notes',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _ticket!.notes!,
                        style: GoogleFonts.lato(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            
            // Pawn Item Photo
            if (_ticket!.pawnItemPhotoPath != null && _ticket!.pawnItemPhotoPath!.isNotEmpty) ...[
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pawn Item Photo',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        height: 200,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_ticket!.pawnItemPhotoPath!),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.image_not_supported,
                                size: 60,
                                color: Colors.grey,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            
            // Customer Signature
            if (_ticket!.customerSignaturePath != null && _ticket!.customerSignaturePath!.isNotEmpty) ...[
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Customer Signature',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: 200,
                        height: 100,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_ticket!.customerSignaturePath!),
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.draw,
                                size: 60,
                                color: Colors.grey,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.lato(fontWeight: FontWeight.w600),
          ),
          Flexible(
            child: Text(
              value,
              style: GoogleFonts.lato(),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}