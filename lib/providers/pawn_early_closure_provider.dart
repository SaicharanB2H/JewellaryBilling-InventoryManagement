import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/pawn_models.dart';
import '../services/pawn_service.dart';

class PawnEarlyClosureProvider with ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final PawnService _pawnService = PawnService();

  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> recheckTicketDetails(int ticketId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _pawnService.recheckTicketDetails(ticketId);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = 'Failed to recheck ticket: $e';
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<double> calculateFullSettlementAmount(int ticketId) async {
    try {
      return await _pawnService.calculateFullSettlementAmount(ticketId);
    } catch (e) {
      _error = 'Failed to calculate settlement amount: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<bool> processEarlyTicketClosure({
    required int ticketId,
    required double amountPaid,
    required String closureNotes,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _pawnService.processEarlyTicketClosure(
        ticketId: ticketId,
        amountPaid: amountPaid,
        closureNotes: closureNotes,
      );
      
      _isLoading = false;
      notifyListeners();
      return result;
    } catch (e) {
      _error = 'Failed to process early closure: $e';
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  void _setError(String? error) {
    _error = error;
    notifyListeners();
  }
}