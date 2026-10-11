import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/pawn_models.dart';

class PawnRenewalProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<PawnRenewal> _renewals = [];
  bool _isLoading = false;
  String? _error;

  List<PawnRenewal> get renewals => _renewals;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadRenewals() async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getAllPawnRenewals();
      _renewals = maps.map((map) => PawnRenewal.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load renewals: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<PawnRenewal>> getRenewalsByTicketId(int ticketId) async {
    try {
      final maps = await _dbHelper.getPawnRenewalsByTicketId(ticketId);
      return maps.map((map) => PawnRenewal.fromMap(map)).toList();
    } catch (e) {
      _setError('Failed to load renewals by ticket: $e');
      return [];
    }
  }

  Future<bool> createRenewal(PawnRenewal renewal) async {
    _setLoading(true);
    _setError(null);
    try {
      final id = await _dbHelper.insertPawnRenewal(renewal);
      if (id != 0) {
        final newRenewal = renewal.copyWith(id: id);
        _renewals.add(newRenewal);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to create renewal: $e');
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