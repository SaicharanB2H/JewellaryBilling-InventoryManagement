import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/shop_settings.dart';
import 'package:intl/intl.dart';
import '../services/cloud_store.dart';

class RateProvider extends ChangeNotifier {
  final DatabaseHelper _databaseHelper = DatabaseHelper();

  double _goldRate = 5500.0; // Default fallback
  double _silverRate = 75.0; // Default fallback
  double _goldWastage = 8.0; // Default gold wastage %
  double _silverWastage = 5.0; // Default silver wastage %
  double _stonePricePerCarat = 5000.0; // Default stone price per carat
  double _cgstPercent = 1.5; // Default CGST %
  double _sgstPercent = 1.5; // Default SGST %
  bool _isLoading = false;
  String? _error;

  double get goldRate => _goldRate;
  double get silverRate => _silverRate;
  double get goldWastage => _goldWastage;
  double get silverWastage => _silverWastage;
  double get stonePricePerCarat => _stonePricePerCarat;
  double get cgstPercent => _cgstPercent;
  double get sgstPercent => _sgstPercent;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Format methods for UI display
  String getFormattedGoldRate() {
    return '₹${NumberFormat('#,##,###').format(_goldRate)}';
  }

  String getFormattedSilverRate() {
    return '₹${NumberFormat('#,##,###').format(_silverRate)}';
  }

  String getFormattedGoldWastage() {
    return '${_goldWastage.toStringAsFixed(1)}%';
  }

  String getFormattedSilverWastage() {
    return '${_silverWastage.toStringAsFixed(1)}%';
  }

  String getFormattedCgstPercent() {
    return '${_cgstPercent.toStringAsFixed(1)}%';
  }

  String getFormattedSgstPercent() {
    return '${_sgstPercent.toStringAsFixed(1)}%';
  }

  String getFormattedStonePricePerCarat() {
    return '₹${NumberFormat('#,##,###').format(_stonePricePerCarat)}';
  }

  // Load current rates from database
  Future<void> loadRates() async {
    _setLoading(true);
    _setError(null);

    try {
      final settingsMap = await _databaseHelper.getShopSettings();
      if (settingsMap != null) {
        final shopSettings = ShopSettings.fromMap(settingsMap);
        _goldRate = shopSettings.goldRate;
        _silverRate = shopSettings.silverRate;
        _goldWastage = shopSettings.defaultWastageGold;
        _silverWastage = shopSettings.defaultWastageSilver;
        _cgstPercent = shopSettings.cgstPercent;
        _sgstPercent = shopSettings.sgstPercent;
        final stonePrice = settingsMap['stone_price_per_carat'];
        if (stonePrice is num) {
          _stonePricePerCarat = stonePrice.toDouble();
        }
      }
    } catch (e) {
      _setError('Failed to load rates: $e');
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

  ShopSettings _defaultSettings({
    double? goldRate,
    double? silverRate,
    double? defaultWastageGold,
    double? defaultWastageSilver,
    double? cgstPercent,
    double? sgstPercent,
  }) {
    return ShopSettings(
      shopName: 'Sri Bhargav Rama Jewellers',
      address: '123 Main Street, City, State 12345',
      phone: '9014296309',
      goldRate: goldRate ?? _goldRate,
      silverRate: silverRate ?? _silverRate,
      defaultWastageGold: defaultWastageGold ?? _goldWastage,
      defaultWastageSilver: defaultWastageSilver ?? _silverWastage,
      defaultTaxPercent: 3.0,
      ratesUpdatedAt: DateTime.now(),
      cgstPercent: cgstPercent ?? _cgstPercent,
      sgstPercent: sgstPercent ?? _sgstPercent,
    );
  }

  Future<bool> _updateSetting({
    required Map<String, dynamic> cloudUpdates,
    required ShopSettings Function(ShopSettings current) applyUpdate,
    required ShopSettings Function() buildDefault,
    required VoidCallback applyLocalState,
    required String failureLabel,
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      if (CloudStore.enabled) {
        await CloudStore.updateSettings({
          ...cloudUpdates,
          'rates_updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        final shopSettings = await _databaseHelper.getShopSettingsAsObject();
        final updated = shopSettings != null
            ? applyUpdate(shopSettings)
            : buildDefault();
        await _databaseHelper.updateShopSettings(updated.toMap());
      }

      applyLocalState();
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to update $failureLabel: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Update gold rate
  Future<bool> updateGoldRate(double newRate) {
    return _updateSetting(
      cloudUpdates: {'gold_rate': newRate},
      applyUpdate: (s) =>
          s.copyWith(goldRate: newRate, ratesUpdatedAt: DateTime.now()),
      buildDefault: () => _defaultSettings(goldRate: newRate),
      applyLocalState: () => _goldRate = newRate,
      failureLabel: 'gold rate',
    );
  }

  // Update silver rate
  Future<bool> updateSilverRate(double newRate) {
    return _updateSetting(
      cloudUpdates: {'silver_rate': newRate},
      applyUpdate: (s) =>
          s.copyWith(silverRate: newRate, ratesUpdatedAt: DateTime.now()),
      buildDefault: () => _defaultSettings(silverRate: newRate),
      applyLocalState: () => _silverRate = newRate,
      failureLabel: 'silver rate',
    );
  }

  // Update both rates at once
  Future<bool> updateRates(double goldRate, double silverRate) {
    return _updateSetting(
      cloudUpdates: {'gold_rate': goldRate, 'silver_rate': silverRate},
      applyUpdate: (s) => s.copyWith(
        goldRate: goldRate,
        silverRate: silverRate,
        ratesUpdatedAt: DateTime.now(),
      ),
      buildDefault: () =>
          _defaultSettings(goldRate: goldRate, silverRate: silverRate),
      applyLocalState: () {
        _goldRate = goldRate;
        _silverRate = silverRate;
      },
      failureLabel: 'rates',
    );
  }

  // Update gold wastage percentage
  Future<bool> updateGoldWastage(double newWastage) {
    return _updateSetting(
      cloudUpdates: {'default_wastage_gold': newWastage},
      applyUpdate: (s) => s.copyWith(
        defaultWastageGold: newWastage,
        ratesUpdatedAt: DateTime.now(),
      ),
      buildDefault: () => _defaultSettings(defaultWastageGold: newWastage),
      applyLocalState: () => _goldWastage = newWastage,
      failureLabel: 'gold wastage',
    );
  }

  // Update silver wastage percentage
  Future<bool> updateSilverWastage(double newWastage) {
    return _updateSetting(
      cloudUpdates: {'default_wastage_silver': newWastage},
      applyUpdate: (s) => s.copyWith(
        defaultWastageSilver: newWastage,
        ratesUpdatedAt: DateTime.now(),
      ),
      buildDefault: () => _defaultSettings(defaultWastageSilver: newWastage),
      applyLocalState: () => _silverWastage = newWastage,
      failureLabel: 'silver wastage',
    );
  }

  // Update CGST percentage
  Future<bool> updateCgstPercent(double newCgst) {
    return _updateSetting(
      cloudUpdates: {'cgst_percent': newCgst},
      applyUpdate: (s) =>
          s.copyWith(cgstPercent: newCgst, ratesUpdatedAt: DateTime.now()),
      buildDefault: () => _defaultSettings(cgstPercent: newCgst),
      applyLocalState: () => _cgstPercent = newCgst,
      failureLabel: 'CGST percentage',
    );
  }

  // Update SGST percentage
  Future<bool> updateSgstPercent(double newSgst) {
    return _updateSetting(
      cloudUpdates: {'sgst_percent': newSgst},
      applyUpdate: (s) =>
          s.copyWith(sgstPercent: newSgst, ratesUpdatedAt: DateTime.now()),
      buildDefault: () => _defaultSettings(sgstPercent: newSgst),
      applyLocalState: () => _sgstPercent = newSgst,
      failureLabel: 'SGST percentage',
    );
  }

  // Update stone price per carat
  Future<bool> updateStonePricePerCarat(double newStonePrice) async {
    _setLoading(true);
    _setError(null);

    try {
      if (CloudStore.enabled) {
        await CloudStore.updateSettings({
          'stone_price_per_carat': newStonePrice,
        });
      }
      _stonePricePerCarat = newStonePrice;
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to update stone price: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }
}
