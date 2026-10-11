import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/pawn_models.dart';

class PawnCustomerProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<PawnCustomer> _customers = [];
  bool _isLoading = false;
  String? _error;

  List<PawnCustomer> get customers => _customers;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadCustomers() async {
    _setLoading(true);
    _setError(null);
    try {
      final maps = await _dbHelper.getAllPawnCustomers();
      _customers = maps.map((map) => PawnCustomer.fromMap(map)).toList();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load customers: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<PawnCustomer?> getCustomerById(int id) async {
    try {
      final map = await _dbHelper.getPawnCustomerById(id);
      if (map != null) {
        return PawnCustomer.fromMap(map);
      }
      return null;
    } catch (e) {
      _setError('Failed to get customer: $e');
      return null;
    }
  }

  Future<PawnCustomer?> getCustomerByMobile(String mobile) async {
    try {
      final map = await _dbHelper.getPawnCustomerByMobile(mobile);
      if (map != null) {
        return PawnCustomer.fromMap(map);
      }
      return null;
    } catch (e) {
      _setError('Failed to get customer: $e');
      return null;
    }
  }

  Future<List<PawnCustomer>> searchCustomers(String query) async {
    try {
      final maps = await _dbHelper.searchPawnCustomers(query);
      return maps.map((map) => PawnCustomer.fromMap(map)).toList();
    } catch (e) {
      _setError('Failed to search customers: $e');
      return [];
    }
  }

  Future<bool> createCustomer(PawnCustomer customer) async {
    _setLoading(true);
    _setError(null);
    try {
      final id = await _dbHelper.insertPawnCustomer(customer);
      if (id != 0) {
        final newCustomer = customer.copyWith(id: id);
        _customers.add(newCustomer);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to create customer: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updateCustomer(PawnCustomer customer) async {
    _setLoading(true);
    _setError(null);
    try {
      final result = await _dbHelper.updatePawnCustomer(customer);
      if (result > 0) {
        final index = _customers.indexWhere((c) => c.id == customer.id);
        if (index != -1) {
          _customers[index] = customer;
          notifyListeners();
        }
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to update customer: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> deleteCustomer(int id) async {
    _setLoading(true);
    _setError(null);
    try {
      final result = await _dbHelper.deletePawnCustomer(id);
      if (result > 0) {
        _customers.removeWhere((c) => c.id == id);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to delete customer: $e');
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

  Future<List<PawnCustomer>> getAllCustomersForExport() async {
    try {
      final maps = await _dbHelper.getAllPawnCustomers();
      return maps.map((map) => PawnCustomer.fromMap(map)).toList();
    } catch (e) {
      _setError('Failed to get customers for export: $e');
      return [];
    }
  }
}