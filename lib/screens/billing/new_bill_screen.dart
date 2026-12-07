import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../models/product.dart';
import '../../models/inventory_item.dart';
import '../../providers/invoice_provider.dart';
import '../../providers/rate_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/customer_provider.dart';
import '../../services/invoice_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/inventory_code_scanner.dart';
import '../../services/cloud_store.dart';
import 'package:uuid/uuid.dart';

class NewBillScreen extends StatefulWidget {
  const NewBillScreen({super.key});

  @override
  State<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends State<NewBillScreen>
    with WidgetsBindingObserver {
  final String _requestId = const Uuid().v4();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerPhoneController =
      TextEditingController();
  final TextEditingController _discountController = TextEditingController();
  final List<BillItem> _billItems = [];
  final List<String> _scannedInventoryUids =
      []; // Track scanned inventory items
  double _subtotal = 0.0;
  double _cgstAmount = 0.0;
  double _sgstAmount = 0.0;
  double _totalAmount = 0.0;
  double _discountAmount = 0.0;
  double _goldRate = 5500.0;
  double _silverRate = 75.0;
  double _goldWastage = 8.0;
  double _silverWastage = 5.0;
  double _stonePricePerCarat = 5000.0;
  double _cgstPercent = 1.5;
  double _sgstPercent = 1.5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshRates();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshRates();
    }
  }

  Future<void> _refreshRates() async {
    if (CloudStore.enabled) await context.read<RateProvider>().loadRates();
    if (mounted) _loadRates();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  String? _validateDiscount(double finalPrice) {
    final text = _discountController.text.trim();
    if (text.isEmpty) return null;
    final discount = double.tryParse(text);
    if (discount == null || !discount.isFinite || discount < 0) {
      return 'Enter a valid discount amount';
    }
    if (discount > finalPrice) {
      return 'Discount cannot exceed the final price';
    }
    return null;
  }

  void _applyProviderRates(RateProvider rateProvider) {
    _goldRate = rateProvider.goldRate;
    _silverRate = rateProvider.silverRate;
    _goldWastage = rateProvider.goldWastage;
    _silverWastage = rateProvider.silverWastage;
    _stonePricePerCarat = rateProvider.stonePricePerCarat;
    _cgstPercent = rateProvider.cgstPercent;
    _sgstPercent = rateProvider.sgstPercent;

    for (final item in _billItems) {
      item.rate = item.productType == BillProductType.gold
          ? _goldRate
          : _silverRate;
      item.wastagePercent = item.productType == BillProductType.gold
          ? _goldWastage
          : _silverWastage;
      item.calculateTotal(stonePricePerCarat: _stonePricePerCarat);
    }
  }

  void _loadRates() {
    final rateProvider = Provider.of<RateProvider>(context, listen: false);
    setState(() {
      _applyProviderRates(rateProvider);
    });
    _calculateTotal();
  }

  void _addNewBillItem() {
    if (!CloudStore.isAdmin) return;
    setState(() {
      _billItems.add(
        BillItem(
          id: DateTime.now().toString(),
          productName: '',
          productType: BillProductType.gold,
          weight: 0.0,
          purity: 22.0,
          makingCharges: 0.0,
          rate: _goldRate,
          wastagePercent: _goldWastage,
          stoneWeightInGrams: 0.0,
        ),
      );
    });
  }

  void _scanInventoryItem() async {
    final result = await showDialog<InventoryItem?>(
      context: context,
      builder: (context) => const _BarcodeScannerDialog(),
    );

    if (!mounted) return;
    if (result != null) {
      // Check if item is already scanned
      if (_scannedInventoryUids.contains(result.uid)) {
        _showSnackBar('This item is already added to the bill');
        return;
      }

      // Check if item is available for sale
      if (result.status != ItemStatus.inStock) {
        _showSnackBar(
          '${result.sku} is unavailable for sale (${ItemStatus.getDisplayName(result.status)})',
        );
        return;
      }

      // Always fetch the latest admin-configured rates and wastages before pricing.
      final rateProvider = Provider.of<RateProvider>(context, listen: false);
      if (CloudStore.enabled) {
        await rateProvider.loadRates();
        if (!mounted) return;
      }

      // Add inventory item to bill with pre-filled values
      setState(() {
        _applyProviderRates(rateProvider);

        final productType = result.material == ItemMaterial.gold
            ? BillProductType.gold
            : BillProductType.silver;

        final rate = productType == BillProductType.gold
            ? _goldRate
            : _silverRate;
        final wastage = productType == BillProductType.gold
            ? _goldWastage
            : _silverWastage;

        // Extract purity value (e.g., "22K" -> 22, "925 Silver" -> 92.5)
        double purityValue = _extractPurityValue(
          result.purity,
          result.material,
        );

        // Calculate metal weight by subtracting stone weight from net weight
        double metalWeight = result.netWeight - result.stoneWeight;
        if (metalWeight < 0) metalWeight = 0; // Ensure non-negative weight

        final billItem = BillItem(
          id: DateTime.now().toString(),
          productName: '${result.category} (${result.sku})',
          productType: productType,
          weight: metalWeight,
          purity: purityValue,
          makingCharges: result.makingCharge,
          rate: rate,
          wastagePercent: wastage,
          stoneWeightInGrams:
              result.stoneWeight, // Store stone weight directly in grams
          inventoryUid: result.uid, // Link to inventory item
        );

        billItem.calculateTotal(stonePricePerCarat: _stonePricePerCarat);
        _billItems.add(billItem);
        _scannedInventoryUids.add(result.uid);
        _calculateTotal();
      });

      _showSnackBar(
        'Added ${result.category} (${result.sku}) to bill - Item still in stock until bill is generated',
      );
    }
  }

  double _extractPurityValue(String purity, String material) {
    // Extract numeric value from purity string
    if (material == ItemMaterial.gold) {
      // For gold: "22K" -> 22, "18K" -> 18, etc.
      final match = RegExp(r'(\d+)K').firstMatch(purity);
      if (match != null) {
        return double.parse(match.group(1)!);
      }
      return 22.0; // Default
    } else {
      // For silver: "925 Silver" -> 92.5, "999 Silver" -> 99.9
      if (purity.contains('999')) return 99.9;
      if (purity.contains('958')) return 95.8;
      if (purity.contains('925')) return 92.5;
      if (purity.contains('900')) return 90.0;
      
      return 92.5; // Default
    }
  }

  void _removeBillItem(int index) {
    setState(() {
      // Remove the UID from scanned list when removing item
      if (_billItems[index].inventoryUid != null) {
        _scannedInventoryUids.remove(_billItems[index].inventoryUid!);
      }
      _billItems.removeAt(index);
      _calculateTotal();
    });
  }

  void _calculateTotal() {
    double subtotal = 0.0;
    for (var item in _billItems) {
      subtotal += item.totalAmount;
    }

    // Calculate CGST and SGST
    double cgstAmount = subtotal * (_cgstPercent / 100);
    double sgstAmount = subtotal * (_sgstPercent / 100);
    double totalAmount = subtotal + cgstAmount + sgstAmount;

    setState(() {
      _subtotal = subtotal;
      _cgstAmount = cgstAmount;
      _sgstAmount = sgstAmount;
      _discountAmount = _validateDiscount(totalAmount) == null
          ? double.tryParse(_discountController.text.trim()) ?? 0.0
          : 0.0;
      _totalAmount = totalAmount - _discountAmount;
    });
  }

  void _generateBill() async {
    if (_customerNameController.text.trim().isEmpty) {
      _showSnackBar('Please enter customer name');
      return;
    }
    if (_billItems.isEmpty) {
      _showSnackBar('Please add at least one item');
      return;
    }

    final discountError = _validateDiscount(
      _subtotal + _cgstAmount + _sgstAmount,
    );
    if (discountError != null) {
      _showSnackBar(discountError);
      return;
    }

    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text(
              'Generating bill...',
              style: GoogleFonts.lato(color: Colors.black87),
            ),
          ],
        ),
      ),
    );

    try {
      final invoiceProvider = Provider.of<InvoiceProvider>(
        context,
        listen: false,
      );
      final inventoryProvider = Provider.of<InventoryProvider>(
        context,
        listen: false,
      );
      final rateProvider = Provider.of<RateProvider>(context, listen: false);
      final customerProvider = context.read<CustomerProvider>();

      if (CloudStore.enabled) {
        await rateProvider.loadRates();
        if (!mounted) return;
        setState(() {
          _applyProviderRates(rateProvider);
        });
        _calculateTotal();
      }

      // Convert BillItem objects to BillItemData
      List<BillItemData> billItemsData = _billItems
          .map(
            (item) => BillItemData(
              inventoryUid: item.inventoryUid,
              productName: item.productName,
              productType: item.productType == BillProductType.gold
                  ? ProductType.gold
                  : ProductType.silver,
              weight: item.weight,
              purity: item.purity,
              makingCharges: item.makingCharges,
              wastagePercent: item.wastagePercent,
              stoneWeightInGrams: item.stoneWeightInGrams,
            ),
          )
          .toList();

      // Create invoice in database
      final invoice = await invoiceProvider.createInvoiceFromBill(
        customerName: _customerNameController.text.trim(),
        customerPhone: _customerPhoneController.text.trim(),
        billItems: billItemsData,
        goldRate: _goldRate,
        silverRate: _silverRate,
        userId: CloudStore.actor?.id ?? 1,
        requestId: _requestId,
        discountAmount: _discountAmount,
        notes: 'Generated from billing screen',
        cgstPercent: _cgstPercent,
        sgstPercent: _sgstPercent,
        stonePricePerCarat: rateProvider.stonePricePerCarat,
      );

      // Close loading dialog
      if (!mounted) return;
      Navigator.pop(context);

      if (invoice != null) {
        await customerProvider.refresh();
        if (!mounted) return;
        // Mark scanned inventory items as sold
        for (final billItem in CloudStore.enabled ? <BillItem>[] : _billItems) {
          if (billItem.inventoryUid != null) {
            await inventoryProvider.markItemAsSold(
              uid: billItem.inventoryUid!,
              user: 'admin', // Can be updated with actual user
              notes: 'Sold in invoice ${invoice.invoiceNumber}',
            );
          }
        }
        if (CloudStore.enabled) await inventoryProvider.loadInventoryItems();

        // Generate and open PDF
        final pdfPath = await invoiceProvider.generateInvoicePdf(invoice);

        if (!mounted) return;
        if (pdfPath != null) {
          // Show success dialog
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 28),
                  SizedBox(width: 8),
                  Text(
                    'Bill Generated',
                    style: GoogleFonts.lato(color: Colors.black87),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Invoice Number: ${invoice.invoiceNumber}',
                    style: GoogleFonts.lato(color: Colors.black87),
                  ),
                  Text(
                    'Customer: ${_customerNameController.text}',
                    style: GoogleFonts.lato(color: Colors.black87),
                  ),
                  Text(
                    'Total Items: ${_billItems.length}',
                    style: GoogleFonts.lato(color: Colors.black87),
                  ),
                  Text(
                    'Total Amount: ₹${NumberFormat('#,##,###.00').format(_totalAmount)}',
                    style: GoogleFonts.lato(color: Colors.black87),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Bill has been saved to database and PDF generated successfully!',
                    style: GoogleFonts.lato(color: Colors.black87),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    // Refresh dashboard data before going back
                    await Provider.of<DashboardProvider>(
                      context,
                      listen: false,
                    ).refresh();
                    Navigator.pop(context); // Go back to dashboard
                  },
                  child: Text('OK'),
                ),
              ],
            ),
          );
        } else {
          if (!mounted) return;
          _showSnackBar(
            'Bill saved but PDF generation failed: ${invoiceProvider.error}',
          );
        }
      } else {
        if (!mounted) return;
        _showSnackBar('Failed to create bill: ${invoiceProvider.error}');
      }
    } catch (e) {
      // Close loading dialog if still open
      if (!mounted) return;
      Navigator.pop(context);
      _showSnackBar('Error generating bill: $e');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.grey[800]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<RateProvider>(
      builder: (context, rateProvider, child) {
        // Update rates if they've changed
        if (_goldRate != rateProvider.goldRate ||
            _silverRate != rateProvider.silverRate ||
            _goldWastage != rateProvider.goldWastage ||
            _silverWastage != rateProvider.silverWastage ||
            _stonePricePerCarat != rateProvider.stonePricePerCarat ||
            _cgstPercent != rateProvider.cgstPercent ||
            _sgstPercent != rateProvider.sgstPercent) {
          _applyProviderRates(rateProvider);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _calculateTotal();
          });
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'New Bill',
              style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
            ),
            elevation: 0,
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _refreshRates,
                tooltip: 'Refresh Rates',
              ),
              IconButton(
                icon: const Icon(Icons.save),
                onPressed: _generateBill,
                tooltip: 'Generate Bill',
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Customer Details Card
                _buildCustomerDetailsCard(),
                const SizedBox(height: 20),

                // Items Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Items',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color:
                            Colors.black87, // Darker text for better visibility
                      ),
                    ),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: _scanInventoryItem,
                          icon: const Icon(Icons.qr_code_scanner),
                          label: Text('Scan'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: CloudStore.isAdmin
                              ? _addNewBillItem
                              : null,
                          icon: const Icon(Icons.add),
                          label: Text('Add'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1D4ED8),
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Bill Items
                for (int i = 0; i < _billItems.length; i++)
                  _buildBillItemCard(_billItems[i], i),

                const SizedBox(height: 20),

                // Add Item Buttons (at bottom as well)
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _scanInventoryItem,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: Text('Scan Item'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: CloudStore.isAdmin ? _addNewBillItem : null,
                        icon: const Icon(Icons.add),
                        label: Text('Add Manual Item'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Total Card
                _buildTotalCard(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomerDetailsCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Customer Details',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87, // Darker text for better visibility
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customerNameController,
              decoration: InputDecoration(
                labelText: 'Customer Name *',
                labelStyle: GoogleFonts.lato(color: Colors.black87),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customerPhoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Phone Number',
                labelStyle: GoogleFonts.lato(color: Colors.black87),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillItemCard(BillItem item, int index) {
    if (CloudStore.enabled &&
        (CloudStore.isSalesman || item.inventoryUid != null)) {
      return Card(
        child: ListTile(
          title: Text(item.productName),
          subtitle: Text(
            '${item.weight.toStringAsFixed(3)} g • ${item.purity}${item.productType == BillProductType.gold ? 'K' : '%'}\n'
            'Rate: ₹${item.rate} • Wastage: ${item.wastagePercent}%\n'
            'Making: ₹${item.makingCharges} • Total: ₹${item.totalAmount.toStringAsFixed(2)}\n'
            'Prices and item details are set by admin.',
          ),
          isThreeLine: true,
          trailing: IconButton(
            tooltip: 'Remove item from bill',
            icon: const Icon(Icons.close),
            onPressed: () => _removeBillItem(index),
          ),
        ),
      );
    }
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        'Item ${index + 1}',
                        style: GoogleFonts.lato(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors
                              .black87, // Darker text for better visibility
                        ),
                      ),
                      if (item.inventoryUid != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.qr_code_scanner,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Scanned',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _removeBillItem(index),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: ValueKey('productName_${item.id}'),
              initialValue: item.productName,
              decoration: InputDecoration(
                labelText: 'Product Name',
                labelStyle: GoogleFonts.lato(color: Colors.black87),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  item.productName = value;
                });
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<BillProductType>(
                    initialValue: item.productType,
                    decoration: InputDecoration(
                      labelText: 'Type',
                      labelStyle: GoogleFonts.lato(color: Colors.black87),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: BillProductType.gold,
                        child: Text(
                          'Gold',
                          style: GoogleFonts.lato(color: Colors.black87),
                        ),
                      ),
                      DropdownMenuItem(
                        value: BillProductType.silver,
                        child: Text(
                          'Silver',
                          style: GoogleFonts.lato(color: Colors.black87),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      final rateProvider = Provider.of<RateProvider>(
                        context,
                        listen: false,
                      );
                      setState(() {
                        item.productType = value!;
                        item.rate = value == BillProductType.gold
                            ? _goldRate
                            : _silverRate;
                        item.wastagePercent = value == BillProductType.gold
                            ? _goldWastage
                            : _silverWastage;
                        item.calculateTotal(
                          stonePricePerCarat: rateProvider.stonePricePerCarat,
                        );
                        _calculateTotal();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: ValueKey('weight_${item.id}'),
                    initialValue: item.weight > 0 ? item.weight.toString() : '',
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Weight (g)',
                      labelStyle: GoogleFonts.lato(color: Colors.black87),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (value) {
                      final rateProvider = Provider.of<RateProvider>(
                        context,
                        listen: false,
                      );
                      setState(() {
                        item.weight = double.tryParse(value) ?? 0.0;
                        item.calculateTotal(
                          stonePricePerCarat: rateProvider.stonePricePerCarat,
                        );
                        _calculateTotal();
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('purity_${item.id}'),
                    initialValue: item.purity > 0 ? item.purity.toString() : '',
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: item.productType == BillProductType.gold
                          ? 'Purity (K)'
                          : 'Purity (%)',
                      labelStyle: GoogleFonts.lato(color: Colors.black87),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (value) {
                      final rateProvider = Provider.of<RateProvider>(
                        context,
                        listen: false,
                      );
                      setState(() {
                        item.purity =
                            double.tryParse(value) ??
                            (item.productType == BillProductType.gold
                                ? 22
                                : 99.9);
                        item.calculateTotal(
                          stonePricePerCarat: rateProvider.stonePricePerCarat,
                        );
                        _calculateTotal();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: ValueKey('makingCharges_${item.id}'),
                    initialValue: item.makingCharges > 0
                        ? item.makingCharges.toString()
                        : '',
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Making Charges',
                      labelStyle: GoogleFonts.lato(color: Colors.black87),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (value) {
                      final rateProvider = Provider.of<RateProvider>(
                        context,
                        listen: false,
                      );
                      setState(() {
                        item.makingCharges = double.tryParse(value) ?? 0.0;
                        item.calculateTotal(
                          stonePricePerCarat: rateProvider.stonePricePerCarat,
                        );
                        _calculateTotal();
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('stoneWeight_${item.id}'),
                    initialValue: item.stoneWeightInGrams > 0
                        ? item.stoneWeightInGrams.toString()
                        : '',
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Stone Weight (g)',
                      labelStyle: GoogleFonts.lato(color: Colors.black87),
                      hintText: 'Enter stone weight in grams',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (value) {
                      final rateProvider = Provider.of<RateProvider>(
                        context,
                        listen: false,
                      );
                      setState(() {
                        item.stoneWeightInGrams = double.tryParse(value) ?? 0.0;
                        item.calculateTotal(
                          stonePricePerCarat: rateProvider.stonePricePerCarat,
                        );
                        _calculateTotal();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Conversion',
                          style: GoogleFonts.lato(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '1 ct = 200mg',
                          style: GoogleFonts.lato(
                            fontSize: 11,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Item Total: ₹${NumberFormat('#,##,###.00').format(item.totalAmount)}',
                    style: GoogleFonts.lato(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1D4ED8),
                    ),
                  ),
                  Text(
                    'Rate: ₹${NumberFormat('#,##,###.00').format(item.rate)}/g',
                    style: GoogleFonts.lato(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTotalCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: AppColors.navyGradient,
          border: Border.all(
            color: AppColors.accentOnDark.withOpacity(0.35),
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Text(
              'Bill Summary',
              style: GoogleFonts.playfairDisplay(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Subtotal:',
                  style: GoogleFonts.lato(
                    fontSize: 15,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                Text(
                  '₹${NumberFormat('#,##,###.00').format(_subtotal)}',
                  style: GoogleFonts.lato(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'CGST (${_cgstPercent.toStringAsFixed(1)}%):',
                  style: GoogleFonts.lato(
                    fontSize: 15,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                Text(
                  '₹${NumberFormat('#,##,###.00').format(_cgstAmount)}',
                  style: GoogleFonts.lato(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'SGST (${_sgstPercent.toStringAsFixed(1)}%):',
                  style: GoogleFonts.lato(
                    fontSize: 15,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                Text(
                  '₹${NumberFormat('#,##,###.00').format(_sgstAmount)}',
                  style: GoogleFonts.lato(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _discountController,
              readOnly: !CloudStore.isAdmin,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: GoogleFonts.lato(color: Colors.black87),
              decoration: InputDecoration(
                labelText: 'Discount amount (₹)',
                hintText: '0.00',
                helperText: 'Optional — leave empty for no discount',
                helperStyle: GoogleFonts.lato(color: Colors.white70),
                errorText: _validateDiscount(
                  _subtotal + _cgstAmount + _sgstAmount,
                ),
                errorStyle: const TextStyle(color: Colors.redAccent),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (_) => _calculateTotal(),
            ),
            const Divider(color: Color(0xFF334155), height: 32),
            Text(
              'Total Amount',
              style: GoogleFonts.lato(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.accentOnDark,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '₹${NumberFormat('#,##,###.00').format(_totalAmount)}',
              key: const ValueKey('bill-payable-total'),
              style: GoogleFonts.playfairDisplay(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: AppColors.accentOnDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum BillProductType { gold, silver }

class BillItem {
  String id;
  String productName;
  BillProductType productType;
  double weight;
  double purity;
  double makingCharges;
  double rate;
  double wastagePercent;
  double stoneWeightInGrams;
  double totalAmount;
  String? inventoryUid; // Link to inventory item if scanned

  BillItem({
    required this.id,
    required this.productName,
    required this.productType,
    required this.weight,
    required this.purity,
    required this.makingCharges,
    required this.rate,
    this.wastagePercent = 0.0,
    this.stoneWeightInGrams = 0.0,
    this.totalAmount = 0.0,
    this.inventoryUid,
  });

  void calculateTotal({double stonePricePerCarat = 5000.0}) {
    // Calculate based on weight, rate, purity, making charges, wastage, and stone charges
    double purityFactor = productType == BillProductType.gold
        ? purity /
              24.0 // For gold: purity in karats (22K, 18K, etc.)
        : purity / 100.0; // For silver: purity in percentage (99.9%, etc.)

    double metalValue = weight * rate * purityFactor;

    // Add wastage percentage to metal value
    double wastageAmount = metalValue * (wastagePercent / 100.0);

    // Calculate stone charges based on stone weight in carats and rate per carat
    // Convert grams to carats (1 carat = 0.2g, so 1g = 5 carats)
    double stoneWeightInCarats = stoneWeightInGrams * 5;
    double stoneCharges = stoneWeightInCarats * stonePricePerCarat;

    // Final calculation: Metal Value + Wastage + Making Charges + Stone Charges
    totalAmount = metalValue + wastageAmount + makingCharges + stoneCharges;
  }
}

// Barcode Scanner Dialog
class _BarcodeScannerDialog extends StatefulWidget {
  const _BarcodeScannerDialog();

  @override
  State<_BarcodeScannerDialog> createState() => _BarcodeScannerDialogState();
}

class _BarcodeScannerDialogState extends State<_BarcodeScannerDialog> {
  final cameraController = createInventoryScannerController();
  bool _isProcessing = false;

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  Future<void> _handleSku(String sku) async {
    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      // Fetch item from database by SKU
      final provider = Provider.of<InventoryProvider>(context, listen: false);
      final item = await provider.getItemBySku(sku);

      if (!mounted) return;

      if (item != null) {
        // Return the item and close dialog
        Navigator.of(context).pop(item);
      } else {
        _showError('Item not found: $sku');
        setState(() {
          _isProcessing = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      _showError('Unable to look up this code: $e');
      setState(() {
        _isProcessing = false;
      });
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        height: 500,
        child: Column(
          children: [
            AppBar(
              title: const Text('Scan Item Code'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.flash_on),
                  onPressed: () => cameraController.toggleTorch(),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  InventoryCodeScanner(
                    controller: cameraController,
                    onSkuDetected: _handleSku,
                    frameSize: 180,
                    errorBuilder: (context, error) => ColoredBox(
                      color: Colors.black,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                error.errorCode ==
                                        MobileScannerErrorCode.permissionDenied
                                    ? 'Camera permission is required. Enable it in your phone settings, then retry.'
                                    : 'Unable to start the camera. Close other camera apps and retry.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () async {
                                  await cameraController.stop();
                                  if (!mounted) return;
                                  await cameraController.start();
                                },
                                icon: const Icon(Icons.refresh),
                                label: const Text('Retry camera'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Processing indicator
                  if (_isProcessing)
                    Container(
                      color: Colors.black54,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
