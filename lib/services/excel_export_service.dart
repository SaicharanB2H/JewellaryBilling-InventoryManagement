import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../models/pawn_models.dart';
import '../database/database_helper.dart';

class ExcelExportService {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // Export all pawn tickets to Excel
  Future<String?> exportPawnTicketsToExcel(List<PawnTicket> tickets) async {
    try {
      var excelDoc = Excel.createExcel();
      Sheet sheet = excelDoc['Pawn_Tickets'];

      // Add headers
      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue('Ticket Number');
      sheet.cell(CellIndex.indexByString('B1')).value = TextCellValue('Customer ID');
      sheet.cell(CellIndex.indexByString('C1')).value = TextCellValue('Pawn Date');
      sheet.cell(CellIndex.indexByString('D1')).value = TextCellValue('Item Type');
      sheet.cell(CellIndex.indexByString('E1')).value = TextCellValue('Item Name');
      sheet.cell(CellIndex.indexByString('F1')).value = TextCellValue('Gross Weight (g)');
      sheet.cell(CellIndex.indexByString('G1')).value = TextCellValue('Stone Weight (g)');
      sheet.cell(CellIndex.indexByString('H1')).value = TextCellValue('Net Weight (g)');
      sheet.cell(CellIndex.indexByString('I1')).value = TextCellValue('Purity');
      sheet.cell(CellIndex.indexByString('J1')).value = TextCellValue('Quantity');
      sheet.cell(CellIndex.indexByString('K1')).value = TextCellValue('Gold Rate');
      sheet.cell(CellIndex.indexByString('L1')).value = TextCellValue('Loan Amount');
      sheet.cell(CellIndex.indexByString('M1')).value = TextCellValue('Interest Type');
      sheet.cell(CellIndex.indexByString('N1')).value = TextCellValue('Interest %');
      sheet.cell(CellIndex.indexByString('O1')).value = TextCellValue('Loan Duration (days)');
      sheet.cell(CellIndex.indexByString('P1')).value = TextCellValue('Due Date');
      sheet.cell(CellIndex.indexByString('Q1')).value = TextCellValue('Status');
      sheet.cell(CellIndex.indexByString('R1')).value = TextCellValue('Principal Outstanding');
      sheet.cell(CellIndex.indexByString('S1')).value = TextCellValue('Interest Outstanding');
      sheet.cell(CellIndex.indexByString('T1')).value = TextCellValue('Created At');

      // Add data rows
      int row = 2;
      for (var ticket in tickets) {
        sheet.cell(CellIndex.indexByString('A\$row')).value = TextCellValue(ticket.pawnTicketNumber);
        sheet.cell(CellIndex.indexByString('B\$row')).value = IntCellValue(ticket.customerId);
        sheet.cell(CellIndex.indexByString('C\$row')).value = TextCellValue(ticket.pawnDate.toString().split(' ')[0]); // Date only
        sheet.cell(CellIndex.indexByString('D\$row')).value = TextCellValue(ticket.itemType.toString().split('.').last);
        sheet.cell(CellIndex.indexByString('E\$row')).value = TextCellValue(ticket.itemName);
        sheet.cell(CellIndex.indexByString('F\$row')).value = DoubleCellValue(ticket.grossWeight);
        sheet.cell(CellIndex.indexByString('G\$row')).value = DoubleCellValue(ticket.stoneWeight);
        sheet.cell(CellIndex.indexByString('H\$row')).value = DoubleCellValue(ticket.netWeight);
        sheet.cell(CellIndex.indexByString('I\$row')).value = DoubleCellValue(ticket.purity);
        sheet.cell(CellIndex.indexByString('J\$row')).value = IntCellValue(ticket.quantity);
        sheet.cell(CellIndex.indexByString('K\$row')).value = DoubleCellValue(ticket.goldRateOnPawnDate);
        sheet.cell(CellIndex.indexByString('L\$row')).value = DoubleCellValue(ticket.loanAmountGiven);
        sheet.cell(CellIndex.indexByString('M\$row')).value = TextCellValue(ticket.interestType.toString().split('.').last);
        sheet.cell(CellIndex.indexByString('N\$row')).value = DoubleCellValue(ticket.interestPercentage);
        sheet.cell(CellIndex.indexByString('O\$row')).value = IntCellValue(ticket.loanDuration);
        sheet.cell(CellIndex.indexByString('P\$row')).value = TextCellValue(ticket.dueDate.toString().split(' ')[0]); // Date only
        sheet.cell(CellIndex.indexByString('Q\$row')).value = TextCellValue(ticket.status.toString().split('.').last);
        sheet.cell(CellIndex.indexByString('R\$row')).value = DoubleCellValue(ticket.totalPrincipalOutstanding);
        sheet.cell(CellIndex.indexByString('S\$row')).value = DoubleCellValue(ticket.totalInterestOutstanding);
        sheet.cell(CellIndex.indexByString('T\$row')).value = TextCellValue(ticket.createdAt.toString());
        row++;
      }

      // Generate file path
      String fileName = 'pawn_tickets_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      String filePath = '${await _getAppDirectory()}/$fileName';
      
      // Save file
      var saveResult = excelDoc.save();
      if (saveResult == null) {
        print('Excel save result is null for tickets export');
        return null;
      }
      var file = File(filePath);
      await file.writeAsBytes(saveResult);
      
      return filePath;
    } catch (e) {
      print('Error exporting pawn tickets to Excel: $e');
      return null;
    }
  }

  // Export all pawn customers to Excel
  Future<String?> exportPawnCustomersToExcel(List<PawnCustomer> customers) async {
    try {
      var excelDoc = Excel.createExcel();
      Sheet sheet = excelDoc['Pawn_Customers'];

      // Add headers
      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue('ID');
      sheet.cell(CellIndex.indexByString('B1')).value = TextCellValue('Full Name');
      sheet.cell(CellIndex.indexByString('C1')).value = TextCellValue('Mobile Number');
      sheet.cell(CellIndex.indexByString('D1')).value = TextCellValue('Address');
      sheet.cell(CellIndex.indexByString('E1')).value = TextCellValue('Government ID Type');
      sheet.cell(CellIndex.indexByString('F1')).value = TextCellValue('Government ID Number');
      sheet.cell(CellIndex.indexByString('G1')).value = TextCellValue('Created At');

      // Add data rows
      int row = 2;
      for (var customer in customers) {
        sheet.cell(CellIndex.indexByString('A\$row')).value = IntCellValue(customer.id ?? 0);
        sheet.cell(CellIndex.indexByString('B\$row')).value = TextCellValue(customer.fullName);
        sheet.cell(CellIndex.indexByString('C\$row')).value = TextCellValue(customer.mobileNumber);
        sheet.cell(CellIndex.indexByString('D\$row')).value = TextCellValue(customer.address);
        sheet.cell(CellIndex.indexByString('E\$row')).value = TextCellValue(customer.governmentIdType ?? '');
        sheet.cell(CellIndex.indexByString('F\$row')).value = TextCellValue(customer.governmentIdNumber ?? '');
        sheet.cell(CellIndex.indexByString('G\$row')).value = TextCellValue(customer.createdAt.toString());
        row++;
      }

      // Generate file path
      String fileName = 'pawn_customers_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      String filePath = '${await _getAppDirectory()}/$fileName';
      
      // Save file
      var saveResult = excelDoc.save();
      if (saveResult == null) {
        print('Excel save result is null for customers export');
        return null;
      }
      var file = File(filePath);
      await file.writeAsBytes(saveResult);
      
      return filePath;
    } catch (e) {
      print('Error exporting pawn customers to Excel: $e');
      return null;
    }
  }

  // Export all pawn data (tickets and customers) to Excel
  Future<String?> exportAllPawnDataToExcel({
    required List<PawnTicket> tickets,
    required List<PawnCustomer> customers,
  }) async {
    try {
      var excelDoc = Excel.createExcel();
      
      // Add tickets sheet
      var ticketsSheet = excelDoc['Pawn_Tickets'];
      
      // Add headers
      ticketsSheet.cell(CellIndex.indexByString('A1')).value = TextCellValue('Ticket Number');
      ticketsSheet.cell(CellIndex.indexByString('B1')).value = TextCellValue('Customer ID');
      ticketsSheet.cell(CellIndex.indexByString('C1')).value = TextCellValue('Pawn Date');
      ticketsSheet.cell(CellIndex.indexByString('D1')).value = TextCellValue('Item Type');
      ticketsSheet.cell(CellIndex.indexByString('E1')).value = TextCellValue('Item Name');
      ticketsSheet.cell(CellIndex.indexByString('F1')).value = TextCellValue('Gross Weight (g)');
      ticketsSheet.cell(CellIndex.indexByString('G1')).value = TextCellValue('Stone Weight (g)');
      ticketsSheet.cell(CellIndex.indexByString('H1')).value = TextCellValue('Net Weight (g)');
      ticketsSheet.cell(CellIndex.indexByString('I1')).value = TextCellValue('Purity');
      ticketsSheet.cell(CellIndex.indexByString('J1')).value = TextCellValue('Quantity');
      ticketsSheet.cell(CellIndex.indexByString('K1')).value = TextCellValue('Gold Rate');
      ticketsSheet.cell(CellIndex.indexByString('L1')).value = TextCellValue('Loan Amount');
      ticketsSheet.cell(CellIndex.indexByString('M1')).value = TextCellValue('Interest Type');
      ticketsSheet.cell(CellIndex.indexByString('N1')).value = TextCellValue('Interest %');
      ticketsSheet.cell(CellIndex.indexByString('O1')).value = TextCellValue('Loan Duration (days)');
      ticketsSheet.cell(CellIndex.indexByString('P1')).value = TextCellValue('Due Date');
      ticketsSheet.cell(CellIndex.indexByString('Q1')).value = TextCellValue('Status');
      ticketsSheet.cell(CellIndex.indexByString('R1')).value = TextCellValue('Principal Outstanding');
      ticketsSheet.cell(CellIndex.indexByString('S1')).value = TextCellValue('Interest Outstanding');
      ticketsSheet.cell(CellIndex.indexByString('T1')).value = TextCellValue('Created At');

      // Add data rows
      int ticketRow = 2;
      for (var ticket in tickets) {
        ticketsSheet.cell(CellIndex.indexByString('A\$ticketRow')).value = TextCellValue(ticket.pawnTicketNumber);
        ticketsSheet.cell(CellIndex.indexByString('B\$ticketRow')).value = IntCellValue(ticket.customerId);
        ticketsSheet.cell(CellIndex.indexByString('C\$ticketRow')).value = TextCellValue(ticket.pawnDate.toString().split(' ')[0]); // Date only
        ticketsSheet.cell(CellIndex.indexByString('D\$ticketRow')).value = TextCellValue(ticket.itemType.toString().split('.').last);
        ticketsSheet.cell(CellIndex.indexByString('E\$ticketRow')).value = TextCellValue(ticket.itemName);
        ticketsSheet.cell(CellIndex.indexByString('F\$ticketRow')).value = DoubleCellValue(ticket.grossWeight);
        ticketsSheet.cell(CellIndex.indexByString('G\$ticketRow')).value = DoubleCellValue(ticket.stoneWeight);
        ticketsSheet.cell(CellIndex.indexByString('H\$ticketRow')).value = DoubleCellValue(ticket.netWeight);
        ticketsSheet.cell(CellIndex.indexByString('I\$ticketRow')).value = DoubleCellValue(ticket.purity);
        ticketsSheet.cell(CellIndex.indexByString('J\$ticketRow')).value = IntCellValue(ticket.quantity);
        ticketsSheet.cell(CellIndex.indexByString('K\$ticketRow')).value = DoubleCellValue(ticket.goldRateOnPawnDate);
        ticketsSheet.cell(CellIndex.indexByString('L\$ticketRow')).value = DoubleCellValue(ticket.loanAmountGiven);
        ticketsSheet.cell(CellIndex.indexByString('M\$ticketRow')).value = TextCellValue(ticket.interestType.toString().split('.').last);
        ticketsSheet.cell(CellIndex.indexByString('N\$ticketRow')).value = DoubleCellValue(ticket.interestPercentage);
        ticketsSheet.cell(CellIndex.indexByString('O\$ticketRow')).value = IntCellValue(ticket.loanDuration);
        ticketsSheet.cell(CellIndex.indexByString('P\$ticketRow')).value = TextCellValue(ticket.dueDate.toString().split(' ')[0]); // Date only
        ticketsSheet.cell(CellIndex.indexByString('Q\$ticketRow')).value = TextCellValue(ticket.status.toString().split('.').last);
        ticketsSheet.cell(CellIndex.indexByString('R\$ticketRow')).value = DoubleCellValue(ticket.totalPrincipalOutstanding);
        ticketsSheet.cell(CellIndex.indexByString('S\$ticketRow')).value = DoubleCellValue(ticket.totalInterestOutstanding);
        ticketsSheet.cell(CellIndex.indexByString('T\$ticketRow')).value = TextCellValue(ticket.createdAt.toString());
        ticketRow++;
      }

      // Add customers sheet
      var customersSheet = excelDoc['Pawn_Customers'];
      
      // Add headers
      customersSheet.cell(CellIndex.indexByString('A1')).value = TextCellValue('ID');
      customersSheet.cell(CellIndex.indexByString('B1')).value = TextCellValue('Full Name');
      customersSheet.cell(CellIndex.indexByString('C1')).value = TextCellValue('Mobile Number');
      customersSheet.cell(CellIndex.indexByString('D1')).value = TextCellValue('Address');
      customersSheet.cell(CellIndex.indexByString('E1')).value = TextCellValue('Government ID Type');
      customersSheet.cell(CellIndex.indexByString('F1')).value = TextCellValue('Government ID Number');
      customersSheet.cell(CellIndex.indexByString('G1')).value = TextCellValue('Created At');

      // Add data rows
      int customerRow = 2;
      for (var customer in customers) {
        customersSheet.cell(CellIndex.indexByString('A\$customerRow')).value = IntCellValue(customer.id ?? 0);
        customersSheet.cell(CellIndex.indexByString('B\$customerRow')).value = TextCellValue(customer.fullName);
        customersSheet.cell(CellIndex.indexByString('C\$customerRow')).value = TextCellValue(customer.mobileNumber);
        customersSheet.cell(CellIndex.indexByString('D\$customerRow')).value = TextCellValue(customer.address);
        customersSheet.cell(CellIndex.indexByString('E\$customerRow')).value = TextCellValue(customer.governmentIdType ?? '');
        customersSheet.cell(CellIndex.indexByString('F\$customerRow')).value = TextCellValue(customer.governmentIdNumber ?? '');
        customersSheet.cell(CellIndex.indexByString('G\$customerRow')).value = TextCellValue(customer.createdAt.toString());
        customerRow++;
      }

      // Generate file path
      String fileName = 'pawn_all_data_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      String filePath = '${await _getAppDirectory()}/$fileName';
      
      // Ensure export directory exists before saving
      final exportDir = Directory(await _getAppDirectory());
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      
      // Save file
      var saveResult = excelDoc.save();
      if (saveResult == null) {
        print('Excel save result is null for all data export');
        return null;
      }
      var file = File(filePath);
      await file.writeAsBytes(saveResult);
      
      // Verify file was created
      if (await file.exists()) {
        print('File created successfully at: $filePath');
        return filePath;
      } else {
        print('File was not created at: $filePath');
        return null;
      }
    } catch (e) {
      print('Error exporting all pawn data to Excel: $e');
      return null;
    }
  }
  
  // Get app directory for file storage
  Future<String> _getAppDirectory() async {
    final directory = await getApplicationDocumentsDirectory();
    final exportDir = Directory('${directory.path}/exports');
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    return exportDir.path;
  }
}