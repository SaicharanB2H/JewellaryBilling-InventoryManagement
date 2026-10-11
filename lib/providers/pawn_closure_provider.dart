import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/pawn_models.dart';

class PawnClosureProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<PawnClosure> _closures = [];
  bool _isLoading = false;
  String? _error;

  List<PawnClosure> get closures => _closures;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadClosures() async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getAllPawnClosures();
      _closures = maps.map((map) => PawnClosure.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load closures: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<PawnClosure?> getClosureByTicketId(int ticketId) async {
    try {
      final map = await _dbHelper.getPawnClosureByTicketId(ticketId);
      if (map != null) {
        return PawnClosure.fromMap(map);
      }
      return null;
    } catch (e) {
      _setError('Failed to get closure by ticket: $e');
      return null;
    }
  }

  Future<bool> createClosure(PawnClosure closure) async {
    _setLoading(true);
    _setError(null);
    try {
      final id = await _dbHelper.insertPawnClosure(closure);
      if (id != 0) {
        final newClosure = closure.copyWith(id: id);
        _closures.add(newClosure);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to create closure: $e');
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