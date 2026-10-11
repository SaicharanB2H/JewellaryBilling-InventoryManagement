import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/pawn_models.dart';
import '../services/pawn_service.dart';

class PawnRepaymentProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final PawnService _pawnService = PawnService();
  List<PawnRepayment> _repayments = [];
  bool _isLoading = false;
  String? _error;

  List<PawnRepayment> get repayments => _repayments;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadRepayments() async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getAllPawnRepayments();
      _repayments = maps.map((map) => PawnRepayment.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load repayments: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<PawnRepayment>> getRepaymentsByTicketId(int ticketId) async {
    try {
      final maps = await _dbHelper.getPawnRepaymentsByTicketId(ticketId);
      return maps.map((map) => PawnRepayment.fromMap(map)).toList();
    } catch (e) {
      _setError('Failed to load repayments by ticket: $e');
      return [];
    }
  }

  Future<double> getTotalRepaymentAmountByTicketId(int ticketId) async {
    try {
      return await _dbHelper.getTotalRepaymentAmountByTicketId(ticketId);
    } catch (e) {
      _setError('Failed to get total repayment amount: $e');
      return 0.0;
    }
  }

  Future<double> getTotalInterestRepaymentByTicketId(int ticketId) async {
    try {
      return await _dbHelper.getTotalInterestRepaymentByTicketId(ticketId);
    } catch (e) {
      _setError('Failed to get total interest repayment: $e');
      return 0.0;
    }
  }

  Future<double> getTotalPrincipalRepaymentByTicketId(int ticketId) async {
    try {
      return await _dbHelper.getTotalPrincipalRepaymentByTicketId(ticketId);
    } catch (e) {
      _setError('Failed to get total principal repayment: $e');
      return 0.0;
    }
  }

  Future<bool> createRepayment(PawnRepayment repayment) async {
    _setLoading(true);
    _setError(null);
    try {
      final id = await _dbHelper.insertPawnRepayment(repayment);
      if (id != 0) {
        final newRepayment = repayment.copyWith(id: id);
        _repayments.add(newRepayment);
        
        // Check if the ticket should be closed after this repayment
        await _pawnService.processRepaymentAndCheckClosure(repayment.pawnTicketId);
        
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to create repayment: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String? error) {
    _error = error;
    notifyListeners();
  }
}