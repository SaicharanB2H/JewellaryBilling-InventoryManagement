import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../providers/pawn_customer_provider.dart';
import '../../providers/pawn_ticket_provider.dart';
import '../../models/pawn_models.dart';
import '../../services/pdf_service.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';

class PawnNewTicketScreen extends StatefulWidget {
  const PawnNewTicketScreen({super.key});

  @override
  State<PawnNewTicketScreen> createState() => _PawnNewTicketScreenState();
}

class _PawnNewTicketScreenState extends State<PawnNewTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _itemNameController = TextEditingController();
  final _grossWeightController = TextEditingController();
  final _stoneWeightController = TextEditingController();
  final _purityController = TextEditingController();
  final _quantityController = TextEditingController();
  final _loanAmountController = TextEditingController();
  final _interestPercentageController = TextEditingController();
  final _loanDurationController = TextEditingController();
  
  int? _selectedCustomerId;
  ItemType _selectedItemType = ItemType.gold;
  InterestType _selectedInterestType = InterestType.daily;
  File? _pawnItemPhoto;
  String? _notes;

  @override
  void dispose() {
    _itemNameController.dispose();
    _grossWeightController.dispose();
    _stoneWeightController.dispose();
    _purityController.dispose();
    _quantityController.dispose();
    _loanAmountController.dispose();
    _interestPercentageController.dispose();
    _loanDurationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'New Pawn Ticket',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _savePawnTicket,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Customer Selection
              Text(
                'Customer',
                style: GoogleFonts.lato(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Consumer<PawnCustomerProvider>(
                builder: (context, customerProvider, child) {
                  if (customerProvider.isLoading) {
                    return const LinearProgressIndicator();
                  }
                  return DropdownButtonFormField<int>(
                    value: _selectedCustomerId,
                    decoration: InputDecoration(
                      labelText: 'Select Customer',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: customerProvider.customers.map((customer) {
                      return DropdownMenuItem(
                        value: customer.id,
                        child: Text(
                          '${customer.fullName} (${customer.mobileNumber})',
                          style: GoogleFonts.lato(),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedCustomerId = value;
                      });
                    },
                  );
                },
              ),
              const SizedBox(height: 20),
              
              // Item Details
              Text(
                'Item Details',
                style: GoogleFonts.lato(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              
              // Item Type
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<ItemType>(
                      value: _selectedItemType,
                      decoration: InputDecoration(
                        labelText: 'Item Type',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      items: ItemType.values.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Text(
                            type.toString().split('.').last,
                            style: GoogleFonts.lato(),
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedItemType = value!;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _itemNameController,
                      decoration: InputDecoration(
                        labelText: 'Item Name *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter item name';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Weight Details
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _grossWeightController,
                      decoration: InputDecoration(
                        labelText: 'Gross Weight (g) *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter gross weight';
                        }
                        if (double.tryParse(value) == null || double.parse(value) <= 0) {
                          return 'Please enter a valid weight';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stoneWeightController,
                      decoration: InputDecoration(
                        labelText: 'Stone Weight (g)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          if (double.tryParse(value) == null || double.parse(value) < 0) {
                            return 'Please enter a valid stone weight';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Purity and Quantity
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _purityController,
                      decoration: InputDecoration(
                        labelText: 'Purity *',
                        hintText: _selectedItemType == ItemType.gold ? 'e.g., 22 (for 22K)' : 'e.g., 92.5 (for 92.5%)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter purity';
                        }
                        if (double.tryParse(value) == null || double.parse(value) <= 0) {
                          return 'Please enter a valid purity';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _quantityController,
                      decoration: InputDecoration(
                        labelText: 'Quantity *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter quantity';
                        }
                        if (int.tryParse(value) == null || int.parse(value) <= 0) {
                          return 'Please enter a valid quantity';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Pawn Item Photo
              Text(
                'Pawn Item Photo',
                style: GoogleFonts.lato(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _pawnItemPhoto != null
                      ? Image.file(
                          _pawnItemPhoto!,
                          fit: BoxFit.cover,
                        )
                      : const Icon(
                          Icons.camera_alt,
                          size: 60,
                          color: Colors.grey,
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: ElevatedButton.icon(
                  onPressed: _pickItemPhoto,
                  icon: const Icon(Icons.camera),
                  label: Text('Take Photo'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD700),
                    foregroundColor: Colors.black87,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              
              // Loan Details
              Text(
                'Loan Details',
                style: GoogleFonts.lato(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              
              // Loan Amount
              TextFormField(
                controller: _loanAmountController,
                decoration: InputDecoration(
                  labelText: 'Loan Amount Given *',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter loan amount';
                  }
                  if (double.tryParse(value) == null || double.parse(value) <= 0) {
                    return 'Please enter a valid loan amount';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              
              // Interest Details
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<InterestType>(
                      value: _selectedInterestType,
                      decoration: InputDecoration(
                        labelText: 'Interest Type',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      items: InterestType.values.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Text(
                            type.toString().split('.').last,
                            style: GoogleFonts.lato(),
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedInterestType = value!;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _interestPercentageController,
                      decoration: InputDecoration(
                        labelText: 'Interest % *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter interest percentage';
                        }
                        if (double.tryParse(value) == null || double.parse(value) < 0) {
                          return 'Please enter a valid interest percentage';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Loan Duration
              TextFormField(
                controller: _loanDurationController,
                decoration: InputDecoration(
                  labelText: 'Loan Duration (days) *',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter loan duration';
                  }
                  if (int.tryParse(value) == null || int.parse(value) <= 0) {
                    return 'Please enter a valid duration in days';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              
              // Notes
              TextFormField(
                decoration: InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                maxLines: 3,
                onSaved: (value) {
                  _notes = value;
                },
              ),
              const SizedBox(height: 20),
              

              
              // Save Button
              Center(
                child: ElevatedButton(
                  onPressed: _savePawnTicket,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD700),
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
                  ),
                  child: Text(
                    'Create Pawn Ticket',
                    style: GoogleFonts.lato(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickItemPhoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera);
    
    if (pickedFile != null) {
      setState(() {
        _pawnItemPhoto = File(pickedFile.path);
      });
    }
  }

  Future<void> _savePawnTicket() async {
    if (_formKey.currentState!.validate() && _selectedCustomerId != null) {
      final provider = Provider.of<PawnTicketProvider>(context, listen: false);
      
      // Calculate net weight
      final grossWeight = double.parse(_grossWeightController.text);
      final stoneWeight = double.tryParse(_stoneWeightController.text) ?? 0.0;
      final netWeight = grossWeight - stoneWeight;
      
      // Calculate due date
      final loanDuration = int.parse(_loanDurationController.text);
      final dueDate = DateTime.now().add(Duration(days: loanDuration));
      
      // Get current gold rate (this would typically come from RateProvider)
      // For now, using a default value
      final goldRate = 5500.0; // This should come from your RateProvider
      
      // Generate unique pawn ticket number
      final ticketNumber = 'PT-${DateTime.now().millisecondsSinceEpoch}';
      
      // Create pawn ticket
      final ticket = PawnTicket(
        pawnTicketNumber: ticketNumber,
        customerId: _selectedCustomerId!,
        pawnDate: DateTime.now(),
        itemType: _selectedItemType,
        itemName: _itemNameController.text.trim(),
        grossWeight: grossWeight,
        stoneWeight: stoneWeight,
        netWeight: netWeight,
        purity: double.parse(_purityController.text),
        quantity: int.parse(_quantityController.text),
        goldRateOnPawnDate: goldRate,
        loanAmountGiven: double.parse(_loanAmountController.text),
        interestType: _selectedInterestType,
        interestPercentage: double.parse(_interestPercentageController.text),
        loanDuration: loanDuration,
        dueDate: dueDate,
        pawnItemPhotoPath: _pawnItemPhoto?.path,
        customerSignaturePath: null, // We'll save the signature as an image if needed
        notes: _notes,
        status: PawnStatus.active,
        totalPrincipalOutstanding: double.parse(_loanAmountController.text),
        totalInterestOutstanding: 0.0, // Will be calculated based on interest
      );
      
      final success = await provider.createPawnTicket(ticket);
      
      if (success) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pawn ticket created successfully!',
              style: GoogleFonts.lato(color: Colors.white),
            ),
            backgroundColor: Colors.green,
          ),
        );
        
        // Generate and show bill
        _showBill(ticket);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to create pawn ticket',
              style: GoogleFonts.lato(color: Colors.white),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showBill(PawnTicket ticket) async {
    try {
      // Get customer details
      final customerProvider = Provider.of<PawnCustomerProvider>(context, listen: false);
      final customer = await customerProvider.getCustomerById(ticket.customerId);
      
      if (customer != null) {
        // Generate and share pawn ticket bill
        final pdfService = PdfService();
        await pdfService.saveAndSharePawnTicketPdf(
          ticket: ticket,
          customer: customer,
        );
      }
      
      // Navigate back to previous screen
      Navigator.pop(context, true); // Return true to indicate success
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to generate bill: $e',
            style: GoogleFonts.lato(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
      // Still navigate back even if bill generation fails
      Navigator.pop(context, true);
    }
  }
}