import 'package:intl/intl.dart';
import '../models/pawn_models.dart';
import '../database/database_helper.dart';

class PawnService {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // Interest calculation methods
  double calculateSimpleInterest({
    required double principal,
    required double rate, // annual interest rate in percentage
    required int days,
  }) {
    // Simple interest = (Principal × Rate × Time) / 100
    // For daily rate: (Principal × (rate/365) × days) / 100
    return (principal * (rate / 365) * days) / 100;
  }

  double calculateMonthlyInterest({
    required double principal,
    required double rate, // monthly interest rate in percentage
    required int months,
  }) {
    // Monthly interest = Principal × (rate/100) × months
    return principal * (rate / 100) * months;
  }

  double calculateFlatInterest({
    required double principal,
    required double rate, // flat rate in percentage
  }) {
    // Flat interest = Principal × (rate/100)
    return principal * (rate / 100);
  }

  // Calculate interest based on pawn ticket configuration
  double calculateInterestForTicket({
    required PawnTicket ticket,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final days = endDate.difference(startDate).inDays;
    if (days <= 0) return 0.0;

    switch (ticket.interestType) {
      case InterestType.daily:
        return calculateSimpleInterest(
          principal: ticket.loanAmountGiven,
          rate: ticket.interestPercentage,
          days: days,
        );
      case InterestType.monthly:
        // Calculate months by dividing total days by 30 (approximate)
        final months = days / 30;
        return calculateMonthlyInterest(
          principal: ticket.loanAmountGiven,
          rate: ticket.interestPercentage,
          months: months.toInt(),
        );
      case InterestType.flat:
        // Flat interest is calculated once regardless of duration
        return calculateFlatInterest(
          principal: ticket.loanAmountGiven,
          rate: ticket.interestPercentage,
        );
    }
  }

  // Calculate total interest including penal interest for overdue tickets
  Future<double> calculateTotalInterestWithPenalties({
    required PawnTicket ticket,
    required DateTime currentDate,
  }) async {
    double totalInterest = 0.0;

    // Calculate interest for the original loan period
    final originalInterest = calculateInterestForTicket(
      ticket: ticket,
      startDate: ticket.pawnDate,
      endDate: currentDate.isBefore(ticket.dueDate) ? currentDate : ticket.dueDate,
    );

    totalInterest += originalInterest;

    // Calculate penal interest if overdue
    if (currentDate.isAfter(ticket.dueDate)) {
      final overdueDays = currentDate.difference(ticket.dueDate).inDays;
      if (overdueDays > 0) {
        // For penal interest, we might use a higher rate
        // This could be configurable in the future
        final penalRate = ticket.interestPercentage * 1.5; // 1.5x the original rate
        final penalInterest = calculateSimpleInterest(
          principal: ticket.loanAmountGiven,
          rate: penalRate,
          days: overdueDays,
        );
        totalInterest += penalInterest;
      }
    }

    return totalInterest;
  }

  // Get all pawn reports
  Future<Map<String, dynamic>> getPawnReports({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final pawnTickets = await _dbHelper.getPawnTicketsByDateRange(startDate, endDate);
    final repayments = await _dbHelper.getPawnRepaymentsByDateRange(startDate, endDate);

    // Calculate various report metrics
    double totalLoanAmount = 0;
    double totalInterestEarned = 0;
    int totalNewLoans = 0;
    int totalRepayments = 0;
    double totalRepaymentAmount = 0;

    for (final ticketMap in pawnTickets) {
      final ticket = PawnTicket.fromMap(ticketMap);
      totalLoanAmount += ticket.loanAmountGiven;
      totalNewLoans++;
    }

    for (final repaymentMap in repayments) {
      final repayment = PawnRepayment.fromMap(repaymentMap);
      totalRepaymentAmount += repayment.totalAmount;
      totalRepayments++;
      totalInterestEarned += repayment.interestAmount;
    }

    return {
      'totalLoanAmount': totalLoanAmount,
      'totalInterestEarned': totalInterestEarned,
      'totalNewLoans': totalNewLoans,
      'totalRepayments': totalRepayments,
      'totalRepaymentAmount': totalRepaymentAmount,
      'startDate': DateFormat('dd/MM/yyyy').format(startDate),
      'endDate': DateFormat('dd/MM/yyyy').format(endDate),
    };
  }

  // Generate pawn ticket number
  String generatePawnTicketNumber() {
    final now = DateTime.now();
    final dateStr = '${now.day.toString().padLeft(2, '0')}${now.month.toString().padLeft(2, '0')}${now.year}';
    final timeStr = '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final randomStr = (DateTime.now().millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    
    return 'PT-$dateStr-$timeStr-$randomStr';
  }

  // Check if a ticket is overdue
  bool isTicketOverdue(PawnTicket ticket, {DateTime? currentDate}) {
    final now = currentDate ?? DateTime.now();
    return now.isAfter(ticket.dueDate) && ticket.status == PawnStatus.active;
  }

  // Check if a ticket is eligible for auction
  bool isTicketAuctionEligible(PawnTicket ticket, {DateTime? currentDate, int auctionDays = 30}) {
    final now = currentDate ?? DateTime.now();
    if (ticket.status != PawnStatus.overdue) {
      // Check if it should be marked as overdue first
      if (now.isAfter(ticket.dueDate) && ticket.status == PawnStatus.active) {
        return now.difference(ticket.dueDate).inDays >= auctionDays;
      }
    } else {
      // Already marked as overdue, check auction eligibility
      return now.difference(ticket.dueDate).inDays >= auctionDays;
    }
    return false;
  }

  // Update ticket status based on due date
  Future<void> updateTicketStatusIfNeeded(PawnTicket ticket) async {
    if (ticket.status == PawnStatus.closed || ticket.status == PawnStatus.auctionEligible) {
      return; // Don't update closed or auction eligible tickets
    }

    final now = DateTime.now();
    PawnStatus newStatus = ticket.status;

    if (isTicketOverdue(ticket, currentDate: now)) {
      newStatus = PawnStatus.overdue;
    } else if (isTicketAuctionEligible(ticket, currentDate: now)) {
      newStatus = PawnStatus.auctionEligible;
    }

    if (newStatus != ticket.status) {
      await _dbHelper.updatePawnTicketStatus(ticket.id!, newStatus);
    }
  }

  // Calculate outstanding amount for a ticket
  Future<double> calculateOutstandingAmount(int ticketId) async {
    final ticket = await _dbHelper.getPawnTicketById(ticketId);
    if (ticket == null) return 0.0;

    final pawnTicket = PawnTicket.fromMap(ticket);
    final totalRepayments = await _dbHelper.getTotalRepaymentAmountByTicketId(ticketId);
    
    // Calculate total interest due
    final totalInterest = await calculateTotalInterestWithPenalties(
      ticket: pawnTicket,
      currentDate: DateTime.now(),
    );

    // Outstanding = Principal + Interest - Total Repayments
    final outstanding = pawnTicket.loanAmountGiven + totalInterest - totalRepayments;
    return outstanding > 0 ? outstanding : 0.0;
  }

  // Get pawn dashboard data
  Future<Map<String, dynamic>> getPawnDashboardData() async {
    // First, update all ticket statuses to reflect current state
    await _updateAllTicketStatusesIfNeeded();
    
    // Then get the dashboard data
    return await _dbHelper.getPawnDashboardData();
  }
  
  // Update all ticket statuses if needed
  Future<void> _updateAllTicketStatusesIfNeeded() async {
    try {
      final allTickets = await _dbHelper.getAllPawnTickets();
      
      for (final ticketMap in allTickets) {
        final ticket = PawnTicket.fromMap(ticketMap);
        await updateTicketStatusIfNeeded(ticket);
      }
    } catch (e) {
      print('Error updating ticket statuses: $e');
    }
  }

  // Recheck ticket details and update status if needed
  Future<PawnTicket> recheckTicketDetails(int ticketId) async {
    final ticket = await _dbHelper.getPawnTicketById(ticketId);
    if (ticket == null) {
      throw Exception('Ticket not found');
    }

    final pawnTicket = PawnTicket.fromMap(ticket);
    
    // Update ticket status if needed based on due date
    await updateTicketStatusIfNeeded(pawnTicket);
    
    // Recalculate interest if needed
    final updatedTicket = await _dbHelper.getPawnTicketById(ticketId);
    if (updatedTicket != null) {
      return PawnTicket.fromMap(updatedTicket);
    }
    
    return pawnTicket;
  }

  // Get all pawn tickets for export
  Future<List<PawnTicket>> getAllPawnTicketsForExport() async {
    final ticketMaps = await _dbHelper.getAllPawnTickets();
    return ticketMaps.map((map) => PawnTicket.fromMap(map)).toList();
  }

  // Get all pawn customers for export
  Future<List<PawnCustomer>> getAllPawnCustomersForExport() async {
    final customerMaps = await _dbHelper.getAllPawnCustomers();
    return customerMaps.map((map) => PawnCustomer.fromMap(map)).toList();
  }

  // Calculate full settlement amount for early closure
  Future<double> calculateFullSettlementAmount(int ticketId) async {
    final ticket = await _dbHelper.getPawnTicketById(ticketId);
    if (ticket == null) {
      throw Exception('Ticket not found');
    }

    final pawnTicket = PawnTicket.fromMap(ticket);
    
    // Calculate interest from pawn date to current date
    final interest = await calculateTotalInterestWithPenalties(
      ticket: pawnTicket,
      currentDate: DateTime.now(),
    );
    
    // Total settlement = principal + interest
    return pawnTicket.loanAmountGiven + interest;
  }

  // Process early ticket closure
  Future<bool> processEarlyTicketClosure({
    required int ticketId,
    required double amountPaid,
    required String closureNotes,
  }) async {
    try {
      // Get the ticket
      final ticket = await _dbHelper.getPawnTicketById(ticketId);
      if (ticket == null) {
        return false;
      }

      final pawnTicket = PawnTicket.fromMap(ticket);
      
      // Calculate the required settlement amount
      final requiredAmount = await calculateFullSettlementAmount(ticketId);
      
      if (amountPaid < requiredAmount) {
        throw Exception('Insufficient amount paid. Required: ₹${requiredAmount.toStringAsFixed(2)}, Paid: ₹${amountPaid.toStringAsFixed(2)}');
      }

      // Create closure record
      final closure = PawnClosure(
        pawnTicketId: ticketId,
        finalInterestAmount: requiredAmount - pawnTicket.loanAmountGiven,
        finalPrincipalAmount: pawnTicket.loanAmountGiven,
        totalAmountPaid: amountPaid,
        notes: closureNotes,
      );
      
      await _dbHelper.insertPawnClosure(closure);
      
      // Update ticket status to closed
      await _dbHelper.updatePawnTicketStatus(ticketId, PawnStatus.closed);
      
      return true;
    } catch (e) {
      throw Exception('Failed to process early closure: $e');
    }
  }

  // Process repayment and check if ticket should be closed
  Future<bool> processRepaymentAndCheckClosure(int ticketId) async {
    try {
      // Calculate the outstanding amount for this ticket
      final outstandingAmount = await calculateOutstandingAmount(ticketId);
      
      // If outstanding amount is 0 or negative, the ticket is fully paid
      if (outstandingAmount <= 0) {
        // Get the ticket details
        final ticket = await _dbHelper.getPawnTicketById(ticketId);
        if (ticket == null) {
          return false;
        }
        
        final pawnTicket = PawnTicket.fromMap(ticket);
        
        // Calculate total interest paid for this ticket
        final totalRepayments = await _dbHelper.getTotalRepaymentAmountByTicketId(ticketId);
        final totalInterestPaid = await _dbHelper.getTotalInterestRepaymentByTicketId(ticketId);
        
        // Create a closure record
        final closure = PawnClosure(
          pawnTicketId: ticketId,
          finalInterestAmount: totalInterestPaid,
          finalPrincipalAmount: pawnTicket.loanAmountGiven,
          totalAmountPaid: totalRepayments,
          notes: 'Ticket fully repaid',
        );
        
        await _dbHelper.insertPawnClosure(closure);
        
        // Update ticket status to closed
        await _dbHelper.updatePawnTicketStatus(ticketId, PawnStatus.closed);
        
        return true;
      }
      
      return false; // Ticket not fully repaid
    } catch (e) {
      throw Exception('Failed to process repayment closure check: $e');
    }
  }
}