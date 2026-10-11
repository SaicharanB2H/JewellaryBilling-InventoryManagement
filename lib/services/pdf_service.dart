import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../models/invoice.dart';
import '../models/customer.dart';
import '../models/shop_settings.dart';
import '../models/pawn_models.dart';

class PdfService {
  // Generate PDF from invoice
  Future<Uint8List> generateInvoicePdf({
    required Invoice invoice,
    required Customer customer,
    ShopSettings? shopSettings,
  }) async {
    final pdf = pw.Document();

    // Default shop settings if not provided
    shopSettings ??= ShopSettings(
      shopName: 'Sri Bhargav Rama Jewellers',
      address: '123 Main Street, City, State 12345',
      phone: '9014296309',
      email: 'info@sribhargavaramajewellers.com',
      goldRate: 5500.0,
      silverRate: 75.0,
      defaultTaxPercent: 3.0,
      ratesUpdatedAt: DateTime.now(),
      cgstPercent: 1.5,
      sgstPercent: 1.5,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            _buildHeader(shopSettings!),
            pw.SizedBox(height: 20),
            _buildInvoiceInfo(invoice),
            pw.SizedBox(height: 20),
            _buildCustomerInfo(customer),
            pw.SizedBox(height: 20),
            _buildItemsTable(invoice.items),
            pw.SizedBox(height: 20),
            _buildTotalSection(invoice, shopSettings),
            pw.SizedBox(height: 30),
            _buildFooter(),
          ];
        },
      ),
    );

    return pdf.save();
  }

  // Save PDF to device and open it
  Future<String> savePdfAndOpen({
    required Invoice invoice,
    required Customer customer,
    ShopSettings? shopSettings,
  }) async {
    try {
      // Generate PDF
      final pdfData = await generateInvoicePdf(
        invoice: invoice,
        customer: customer,
        shopSettings: shopSettings,
      );

      // Get documents directory
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'Invoice_${invoice.invoiceNumber}.pdf';
      final filePath = '${directory.path}/$fileName';

      // Save file
      final file = File(filePath);
      await file.writeAsBytes(pdfData);

      // Open PDF
      await Printing.sharePdf(bytes: pdfData, filename: fileName);

      return filePath;
    } catch (e) {
      throw Exception('Failed to save and open PDF: $e');
    }
  }

  // Build PDF header with shop information
  pw.Widget _buildHeader(ShopSettings shopSettings) {
    return pw.Container(
      padding: pw.EdgeInsets.only(bottom: 20),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                shopSettings.shopName,
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.indigo800,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                shopSettings.address,
                style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
              ),
              pw.Text(
                'Phone: ${shopSettings.phone}',
                style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
              ),
              if (shopSettings.email != null)
                pw.Text(
                  'Email: ${shopSettings.email}',
                  style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                ),
              if (shopSettings.gstin != null)
                pw.Text(
                  'GSTIN: ${shopSettings.gstin}',
                  style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                ),
            ],
          ),
          pw.Container(
            padding: pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.amber100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              'INVOICE',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.amber800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Build invoice information section
  pw.Widget _buildInvoiceInfo(Invoice invoice) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Invoice Number: ${invoice.invoiceNumber}',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              'Invoice Date: ${DateFormat('dd/MM/yyyy').format(invoice.invoiceDate)}',
              style: pw.TextStyle(fontSize: 12),
            ),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Container(
              padding: pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: pw.BoxDecoration(
                color: _getPaymentStatusColor(invoice.paymentStatus),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                _getPaymentStatusText(invoice.paymentStatus),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Build customer information section
  pw.Widget _buildCustomerInfo(Customer customer) {
    return pw.Container(
      padding: pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Bill To:',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo800,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            customer.name,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          if (customer.phone.isNotEmpty)
            pw.Text(
              'Phone: ${customer.phone}',
              style: pw.TextStyle(fontSize: 10),
            ),
          if (customer.email != null && customer.email!.isNotEmpty)
            pw.Text(
              'Email: ${customer.email}',
              style: pw.TextStyle(fontSize: 10),
            ),
          if (customer.address != null && customer.address!.isNotEmpty)
            pw.Text(
              'Address: ${customer.address}',
              style: pw.TextStyle(fontSize: 10),
            ),
        ],
      ),
    );
  }

  // Build items table
  pw.Widget _buildItemsTable(List<InvoiceItem> items) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300),
      columnWidths: {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(1),
        2: pw.FlexColumnWidth(1),
        3: pw.FlexColumnWidth(1),
        4: pw.FlexColumnWidth(1),
        5: pw.FlexColumnWidth(1.5),
        6: pw.FlexColumnWidth(1.5),
      },
      children: [
        // Header row
        pw.TableRow(
          decoration: pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            _buildTableCell('Item Name', isHeader: true),
            _buildTableCell('Type', isHeader: true),
            _buildTableCell('Weight (g)', isHeader: true),
            _buildTableCell('Purity', isHeader: true),
            _buildTableCell('Rate/g', isHeader: true),
            _buildTableCell('Making', isHeader: true),
            _buildTableCell('Total', isHeader: true),
          ],
        ),
        // Data rows
        ...items.map(
          (item) => pw.TableRow(
            children: [
              _buildTableCell(item.itemName),
              _buildTableCell(
                item.itemType.toString().split('.').last.toUpperCase(),
              ),
              _buildTableCell(item.weight.toStringAsFixed(3)),
              _buildTableCell(item.purity),
              _buildTableCell(
                'Rs.${NumberFormat('#,##,###.00').format(item.currentRate)}',
              ),
              _buildTableCell(
                'Rs.${NumberFormat('#,##,###.00').format(item.makingCharges)}',
              ),
              _buildTableCell(
                'Rs.${NumberFormat('#,##,###.00').format(item.itemTotal)}',
                isBold: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Build table cell
  pw.Widget _buildTableCell(
    String text, {
    bool isHeader = false,
    bool isBold = false,
  }) {
    return pw.Container(
      padding: pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 10 : 9,
          fontWeight: (isHeader || isBold)
              ? pw.FontWeight.bold
              : pw.FontWeight.normal,
          color: isHeader ? PdfColors.indigo800 : PdfColors.black,
        ),
        textAlign: isHeader ? pw.TextAlign.center : pw.TextAlign.left,
      ),
    );
  }

  // Build total section
  pw.Widget _buildTotalSection(Invoice invoice, ShopSettings shopSettings) {
    // Calculate CGST and SGST from shop settings
    double cgstPercent = shopSettings.cgstPercent;
    double sgstPercent = shopSettings.sgstPercent;

    // Calculate tax amounts based on subtotal
    double cgstAmount = invoice.subtotal * (cgstPercent / 100);
    double sgstAmount = invoice.subtotal * (sgstPercent / 100);

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: [
        pw.Container(
          width: 250,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              _buildTotalRow('Subtotal:', invoice.subtotal),
              if (invoice.discountAmount > 0)
                _buildTotalRow('Discount:', -invoice.discountAmount),

              // Tax breakdown section
              pw.SizedBox(height: 8),
              pw.Container(
                padding: pw.EdgeInsets.symmetric(vertical: 6),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.grey300, width: 1),
                    bottom: pw.BorderSide(color: PdfColors.grey300, width: 1),
                  ),
                  color: PdfColors.grey50,
                ),
                child: pw.Column(
                  children: [
                    pw.Padding(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'CGST (${cgstPercent.toStringAsFixed(1)}%):',
                            style: pw.TextStyle(
                              fontSize: 11,
                              color: PdfColors.blue800,
                            ),
                          ),
                          pw.Text(
                            'Rs.${NumberFormat('#,##,###.00').format(cgstAmount)}',
                            style: pw.TextStyle(
                              fontSize: 11,
                              color: PdfColors.blue800,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Padding(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'SGST (${sgstPercent.toStringAsFixed(1)}%):',
                            style: pw.TextStyle(
                              fontSize: 11,
                              color: PdfColors.green800,
                            ),
                          ),
                          pw.Text(
                            'Rs.${NumberFormat('#,##,###.00').format(sgstAmount)}',
                            style: pw.TextStyle(
                              fontSize: 11,
                              color: PdfColors.green800,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 8),
              _buildTotalRow('Total Tax:', invoice.taxAmount),

              // Grand total
              pw.Container(
                padding: pw.EdgeInsets.symmetric(vertical: 8),
                margin: pw.EdgeInsets.only(top: 4),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.grey400, width: 2),
                  ),
                  color: PdfColors.amber50,
                ),
                child: pw.Padding(
                  padding: pw.EdgeInsets.symmetric(horizontal: 8),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Total Amount:',
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.indigo800,
                        ),
                      ),
                      pw.Text(
                        'Rs.${NumberFormat('#,##,###.00').format(invoice.totalAmount)}',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.green800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Build total row
  pw.Widget _buildTotalRow(String label, double amount) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 12)),
          pw.Text(
            'Rs.${NumberFormat('#,##,###.00').format(amount)}',
            style: pw.TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  // Build footer
  pw.Widget _buildFooter() {
    return pw.Container(
      padding: pw.EdgeInsets.only(top: 20),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey400, width: 1),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Thank you for your business!',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo800,
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'Terms & Conditions:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            '- All items are sold as per current market rates',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.Text(
            '- Making charges are non-refundable',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.Text(
            '- Goods once sold can be returned within 7 days from the date of purchase',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated on: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
              pw.Text(
                'Authorized Signature',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Get payment status color
  PdfColor _getPaymentStatusColor(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.paid:
        return PdfColors.green600;
      case PaymentStatus.pending:
        return PdfColors.orange600;
      case PaymentStatus.partial:
        return PdfColors.blue600;
      case PaymentStatus.cancelled:
        return PdfColors.red600;
    }
  }

  // Get payment status text
  String _getPaymentStatusText(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.paid:
        return 'PAID';
      case PaymentStatus.pending:
        return 'PENDING';
      case PaymentStatus.partial:
        return 'PARTIAL';
      case PaymentStatus.cancelled:
        return 'CANCELLED';
    }
  }

  // Generate PDF for pawn ticket
  Future<pw.Document> generatePawnTicketBill(
    PawnTicket ticket,
    PawnCustomer customer,
  ) async {
    final pdf = pw.Document();

    // Add image to the document if available
    if (ticket.pawnItemPhotoPath != null && ticket.pawnItemPhotoPath!.isNotEmpty) {
      try {
        final image = pw.MemoryImage(File(ticket.pawnItemPhotoPath!).readAsBytesSync());
        // We'll add the image to the document in the build method
      } catch (e) {
        // Handle image loading error
        print('Error loading pawn item photo: $e');
      }
    }

    // Shop settings (you might want to load these from your settings)
    final shopSettings = ShopSettings(
      shopName: 'Sri Bhargav Rama Jewellers',
      address: '123 Main Street, City, State 12345',
      phone: '9014296309',
      email: 'info@sribhargavaramajewellers.com',
      goldRate: 5500.0,
      silverRate: 75.0,
      defaultTaxPercent: 0.0, // No tax for pawn transactions
      ratesUpdatedAt: DateTime.now(),
      cgstPercent: 0.0,
      sgstPercent: 0.0,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            _buildPawnTicketHeader(shopSettings),
            pw.SizedBox(height: 20),
            _buildPawnTicketInfo(ticket),
            pw.SizedBox(height: 20),
            _buildCustomerInfoForPawn(customer),
            pw.SizedBox(height: 20),
            _buildPawnItemDetails(ticket),
            pw.SizedBox(height: 20),
            _buildPawnLoanDetails(ticket),
            pw.SizedBox(height: 20),
            _buildPawnTermsAndConditions(),
            pw.SizedBox(height: 30),
            _buildPawnFooter(ticket),
          ];
        },
      ),
    );

    return pdf;
  }

  // Build pawn ticket header
  pw.Widget _buildPawnTicketHeader(ShopSettings shopSettings) {
    return pw.Container(
      padding: pw.EdgeInsets.only(bottom: 20),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                shopSettings.shopName,
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.indigo800,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                shopSettings.address,
                style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
              ),
              pw.Text(
                'Phone: ${shopSettings.phone}',
                style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
              ),
              if (shopSettings.email != null)
                pw.Text(
                  'Email: ${shopSettings.email}',
                  style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                ),
            ],
          ),
          pw.Container(
            padding: pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.amber100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              'PAWN TICKET',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.amber800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Build pawn ticket information section
  pw.Widget _buildPawnTicketInfo(PawnTicket ticket) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Ticket Number: ${ticket.pawnTicketNumber}',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              'Date: ${DateFormat('dd/MM/yyyy').format(ticket.pawnDate)}',
              style: pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              'Due Date: ${DateFormat('dd/MM/yyyy').format(ticket.dueDate)}',
              style: pw.TextStyle(fontSize: 12),
            ),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Container(
              padding: pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: pw.BoxDecoration(
                color: _getPawnStatusColor(ticket.status),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                ticket.status.toString().split('.').last.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Build customer information for pawn ticket
  pw.Widget _buildCustomerInfoForPawn(PawnCustomer customer) {
    return pw.Container(
      padding: pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Customer Details:',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo800,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Name: ${customer.fullName}',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'Mobile: ${customer.mobileNumber}',
            style: pw.TextStyle(fontSize: 10),
          ),
          if (customer.address.isNotEmpty)
            pw.Text(
              'Address: ${customer.address}',
              style: pw.TextStyle(fontSize: 10),
            ),
          if (customer.governmentIdType != null && customer.governmentIdNumber != null)
            pw.Text(
              'ID: ${customer.governmentIdType} - ${customer.governmentIdNumber}',
              style: pw.TextStyle(fontSize: 10),
            ),
        ],
      ),
    );
  }

  // Build pawn item details
  pw.Widget _buildPawnItemDetails(PawnTicket ticket) {
    return pw.Container(
      padding: pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Item Details:',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo800,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Item Name:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                ticket.itemName,
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Item Type:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                ticket.itemType.toString().split('.').last.toUpperCase(),
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Gross Weight:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '${ticket.grossWeight.toStringAsFixed(3)} g',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Stone Weight:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '${ticket.stoneWeight.toStringAsFixed(3)} g',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Net Weight:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '${ticket.netWeight.toStringAsFixed(3)} g',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Purity:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                ticket.purity.toString(),
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Quantity:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                ticket.quantity.toString(),
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Build pawn loan details
  pw.Widget _buildPawnLoanDetails(PawnTicket ticket) {
    return pw.Container(
      padding: pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Loan Details:',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo800,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Loan Amount:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '₹${NumberFormat('#,##,###.00').format(ticket.loanAmountGiven)}',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Interest Type:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                ticket.interestType.toString().split('.').last.toUpperCase(),
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Interest Rate:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '${ticket.interestPercentage.toStringAsFixed(2)}%',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Loan Duration:',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '${ticket.loanDuration} days',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Gold Rate (On Pawn Date):',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '₹${ticket.goldRateOnPawnDate.toStringAsFixed(2)}/g',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Build pawn terms and conditions
  pw.Widget _buildPawnTermsAndConditions() {
    return pw.Container(
      padding: pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Terms & Conditions:',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo800,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '1. The pledged item will be returned only upon full payment of loan amount and interest.',
            style: pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            '2. Interest will be calculated as per the agreed rate until the loan is cleared.',
            style: pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            '3. The item will be auctioned if the loan is not cleared within the due date.',
            style: pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            '4. The customer is responsible for any damage or loss after the due date.',
            style: pw.TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }

  // Build pawn ticket footer
  pw.Widget _buildPawnFooter(PawnTicket ticket) {
    return pw.Container(
      padding: pw.EdgeInsets.only(top: 20),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey400, width: 1),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Thank you for your business!',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo800,
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated on: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
              pw.Column(
                children: [
                  pw.Text(
                    'Customer Signature',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Container(
                    height: 40,
                    width: 150,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey400),
                    ),
                  ),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text(
                    'Authorized Signature',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Container(
                    height: 40,
                    width: 150,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey400),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Get pawn status color
  PdfColor _getPawnStatusColor(PawnStatus status) {
    switch (status) {
      case PawnStatus.active:
        return PdfColors.blue600;
      case PawnStatus.overdue:
        return PdfColors.red600;
      case PawnStatus.closed:
        return PdfColors.green600;
      case PawnStatus.auctionEligible:
        return PdfColors.orange600;
    }
  }

  // Save and share pawn ticket PDF
  Future<String> saveAndSharePawnTicketPdf({
    required PawnTicket ticket,
    required PawnCustomer customer,
  }) async {
    try {
      // Generate PDF
      final document = await generatePawnTicketBill(ticket, customer);
      final pdfData = await document.save();

      // Get documents directory
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'Pawn_Ticket_${ticket.pawnTicketNumber}.pdf';
      final filePath = '${directory.path}/$fileName';

      // Save file
      final file = File(filePath);
      await file.writeAsBytes(pdfData);

      // Share PDF
      await Printing.sharePdf(
        bytes: pdfData,
        filename: fileName,
      );

      return filePath;
    } catch (e) {
      throw Exception('Failed to save and share pawn ticket PDF: $e');
    }
  }
}
