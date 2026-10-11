import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/pawn_early_closure_provider.dart';
import '../../providers/pawn_ticket_provider.dart';
import '../../models/pawn_models.dart';

class PawnEarlyClosureScreen extends StatefulWidget {
  final PawnTicket ticket;
  const PawnEarlyClosureScreen({super.key, required this.ticket});

  @override
  State<PawnEarlyClosureScreen> createState() => _PawnEarlyClosureScreenState();
}

class _PawnEarlyClosureScreenState extends State<PawnEarlyClosureScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final _amountPaidController = TextEditingController();
  
  double? _fullSettlementAmount;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSettlementAmount();
  }

  Future<void> _loadSettlementAmount() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final provider = Provider.of<PawnEarlyClosureProvider>(context, listen: false);
      final amount = await provider.calculateFullSettlementAmount(widget.ticket.id!);
      setState(() {
        _fullSettlementAmount = amount;
        _amountPaidController.text = amount.toStringAsFixed(2);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showErrorDialog('Error calculating settlement amount: $e');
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

  Future<void> _processEarlyClosure() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final provider = Provider.of<PawnEarlyClosureProvider>(context, listen: false);
      final amountPaid = double.parse(_amountPaidController.text);
      final notes = _notesController.text.trim();

      final result = await provider.processEarlyTicketClosure(
        ticketId: widget.ticket.id!,
        amountPaid: amountPaid,
        closureNotes: notes,
      );

      if (result) {
        // Update the ticket provider to reflect the closure
        final ticketProvider = Provider.of<PawnTicketProvider>(context, listen: false);
        await ticketProvider.loadPawnTickets();
        
        if (mounted) {
          Navigator.of(context).pop(true); // Return true to indicate success
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ticket closed successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showErrorDialog('Failed to close ticket: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Early Ticket Closure',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: ListView(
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
                            _buildInfoRow('Ticket Number:', widget.ticket.pawnTicketNumber),
                            _buildInfoRow('Customer ID:', widget.ticket.customerId.toString()),
                            _buildInfoRow('Item Name:', widget.ticket.itemName),
                            _buildInfoRow('Item Weight:', '${widget.ticket.netWeight}g'),
                            _buildInfoRow('Loan Amount:', '₹${widget.ticket.loanAmountGiven.toStringAsFixed(2)}'),
                            _buildInfoRow('Due Date:', widget.ticket.dueDate.toString().split(' ')[0]),
                            _buildInfoRow('Status:', widget.ticket.status.toString().split('.').last),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Settlement Information Card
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
                              'Settlement Information',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_fullSettlementAmount != null)
                              _buildInfoRow('Principal Amount:', '₹${widget.ticket.loanAmountGiven.toStringAsFixed(2)}'),
                            if (_fullSettlementAmount != null)
                              _buildInfoRow('Calculated Interest:', '₹${(_fullSettlementAmount! - widget.ticket.loanAmountGiven).toStringAsFixed(2)}'),
                            if (_fullSettlementAmount != null)
                              _buildInfoRow('Full Settlement Amount:', '₹${_fullSettlementAmount!.toStringAsFixed(2)}'),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _amountPaidController,
                              keyboardType: TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Amount Paid',
                                border: OutlineInputBorder(),
                                prefixText: '₹',
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter amount paid';
                                }
                                final amount = double.tryParse(value);
                                if (amount == null || amount <= 0) {
                                  return 'Please enter a valid amount';
                                }
                                if (_fullSettlementAmount != null && amount < _fullSettlementAmount!) {
                                  return 'Amount must be at least ₹${_fullSettlementAmount!.toStringAsFixed(2)}';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Notes Field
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
                              'Closure Notes',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _notesController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Notes (Optional)',
                                border: OutlineInputBorder(),
                                hintText: 'Enter any notes about the closure...',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey[600],
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: Text(
                              'Cancel',
                              style: GoogleFonts.lato(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _processEarlyClosure,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: Text(
                              _isLoading ? 'Processing...' : 'Close Ticket',
                              style: GoogleFonts.lato(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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

  @override
  void dispose() {
    _notesController.dispose();
    _amountPaidController.dispose();
    super.dispose();
  }
}