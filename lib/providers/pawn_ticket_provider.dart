import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/pawn_models.dart';

class PawnTicketProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<PawnTicket> _pawnTickets = [];
  bool _isLoading = false;
  String? _error;

  List<PawnTicket> get pawnTickets => _pawnTickets;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadPawnTickets() async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getAllPawnTickets();
      _pawnTickets = maps.map((map) => PawnTicket.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load pawn tickets: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> loadPawnTicketsByStatus(PawnStatus status) async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getPawnTicketsByStatus(status);
      _pawnTickets = maps.map((map) => PawnTicket.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load pawn tickets by status: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> loadPawnTicketsByCustomerId(int customerId) async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getPawnTicketsByCustomerId(customerId);
      _pawnTickets = maps.map((map) => PawnTicket.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load pawn tickets by customer: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> loadOverduePawnTickets() async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getOverduePawnTickets();
      _pawnTickets = maps.map((map) => PawnTicket.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load overdue pawn tickets: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<PawnTicket?> getPawnTicketById(int id) async {
    try {
      final map = await _dbHelper.getPawnTicketById(id);
      if (map != null) {
        return PawnTicket.fromMap(map);
      }
      return null;
    } catch (e) {
      _setError('Failed to get pawn ticket: $e');
      return null;
    }
  }

  Future<PawnTicket?> getPawnTicketByNumber(String ticketNumber) async {
    try {
      final map = await _dbHelper.getPawnTicketByNumber(ticketNumber);
      if (map != null) {
        return PawnTicket.fromMap(map);
      }
      return null;
    } catch (e) {
      _setError('Failed to get pawn ticket by number: $e');
      return null;
    }
  }

  Future<bool> createPawnTicket(PawnTicket ticket) async {
    _setLoading(true);
    _setError(null);
    try {
      final id = await _dbHelper.insertPawnTicket(ticket);
      if (id != 0) {
        final newTicket = ticket.copyWith(id: id);
        _pawnTickets.add(newTicket);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to create pawn ticket: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updatePawnTicket(PawnTicket ticket) async {
    _setLoading(true);
    _setError(null);
    try {
      final result = await _dbHelper.updatePawnTicket(ticket);
      if (result > 0) {
        final index = _pawnTickets.indexWhere((t) => t.id == ticket.id);
        if (index != -1) {
          _pawnTickets[index] = ticket;
          notifyListeners();
        }
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to update pawn ticket: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updatePawnTicketStatus(int id, PawnStatus status) async {
    _setLoading(true);
    _setError(null);
    try {
      final result = await _dbHelper.updatePawnTicketStatus(id, status);
      if (result > 0) {
        final index = _pawnTickets.indexWhere((t) => t.id == id);
        if (index != -1) {
          _pawnTickets[index] = _pawnTickets[index].copyWith(status: status);
          notifyListeners();
        }
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to update pawn ticket status: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> deletePawnTicket(int id) async {
    _setLoading(true);
    _setError(null);
    try {
      final result = await _dbHelper.deletePawnTicket(id);
      if (result > 0) {
        _pawnTickets.removeWhere((t) => t.id == id);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to delete pawn ticket: $e');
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

  Future<List<PawnTicket>> getAllTicketsForExport() async {
    try {
      final maps = await _dbHelper.getAllPawnTickets();
      return maps.map((map) => PawnTicket.fromMap(map)).toList();
    } catch (e) {
      _setError('Failed to get tickets for export: $e');
      return [];
    }
  }

  // Search tickets by query
  Future<List<PawnTicket>> searchTickets(String query) async {
    try {
      final maps = await _dbHelper.searchPawnTickets(query);
      return maps.map((map) => PawnTicket.fromMap(map)).toList();
    } catch (e) {
      _setError('Failed to search tickets: $e');
      return [];
    }
  }

  // Update tickets list (for search results)
  void updateTickets(List<PawnTicket> tickets) {
    _pawnTickets = tickets;
    notifyListeners();
  }

  // Reset to all tickets
  Future<void> resetToAllTickets() async {
    await loadPawnTickets();
  }
}