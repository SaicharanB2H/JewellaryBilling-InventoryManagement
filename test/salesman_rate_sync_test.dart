import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:price_calculator/models/inventory_item.dart';
import 'package:price_calculator/models/shop_settings.dart';
import 'package:price_calculator/providers/inventory_provider.dart';
import 'package:price_calculator/providers/rate_provider.dart';
import 'package:price_calculator/screens/billing/new_bill_screen.dart';
import 'package:price_calculator/services/cloud_store.dart';
import 'package:provider/provider.dart';

class LiveCloudRates extends RateProvider {
  double remoteGoldRate = 5500.0;
  double remoteSilverRate = 75.0;
  double remoteGoldWastage = 8.0;
  double remoteSilverWastage = 5.0;
  double remoteStonePrice = 5000.0;
  int loadCalls = 0;

  double _gold = 5500.0;
  double _silver = 75.0;
  double _gWaste = 8.0;
  double _sWaste = 5.0;
  double _stone = 5000.0;

  @override
  double get goldRate => _gold;

  @override
  double get silverRate => _silver;

  @override
  double get goldWastage => _gWaste;

  @override
  double get silverWastage => _sWaste;

  @override
  double get stonePricePerCarat => _stone;

  @override
  Future<void> loadRates() async {
    loadCalls++;
    _gold = remoteGoldRate;
    _silver = remoteSilverRate;
    _gWaste = remoteGoldWastage;
    _sWaste = remoteSilverWastage;
    _stone = remoteStonePrice;
    notifyListeners();
  }
}

class GoldRingInventory extends InventoryProvider {
  @override
  Future<InventoryItem?> getItemBySku(String sku) async {
    return InventoryItem(
      uid: 'ring-1',
      sku: sku,
      category: ItemCategory.ring,
      material: ItemMaterial.gold,
      purity: ItemPurity.k22,
      grossWeight: 10,
      netWeight: 10,
      stoneWeight: 0,
      makingCharge: 500,
      quantity: 1,
      location: 'Counter',
      status: ItemStatus.inStock,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const method = MethodChannel('dev.steenbakker.mobile_scanner/scanner/method');
  const event = MethodChannel('dev.steenbakker.mobile_scanner/scanner/event');
  const orientation = MethodChannel(
    'dev.steenbakker.mobile_scanner/scanner/deviceOrientation',
  );

  test('ShopSettings.fromMap handles provisioned cloud JSON without rates_updated_at', () {
    final settings = ShopSettings.fromMap({
      'id': 1,
      'shop_name': 'New Shop',
      'address': '',
      'phone': '',
      'gold_rate': 7200,
      'silver_rate': 95,
      'default_wastage_gold': 12,
      'default_wastage_silver': 7,
      'cgst_percent': 1.5,
      'sgst_percent': 1.5,
      'stone_price_per_carat': 5000,
      'default_tax_percent': 3,
      'default_making_charge_gold': 500,
      'default_making_charge_silver': 50,
      'currency_symbol': '₹',
    });

    expect(settings.shopName, 'New Shop');
    expect(settings.goldRate, 7200.0);
    expect(settings.silverRate, 95.0);
    expect(settings.defaultWastageGold, 12.0);
    expect(settings.defaultWastageSilver, 7.0);
    expect(settings.ratesUpdatedAt, isA<DateTime>());
  });

  testWidgets(
    'salesman scanning an item fetches latest admin rates and wastages',
    (tester) async {
      CloudStore.enabled = true;
      CloudStore.actor = const ShopStaff(
        id: 2,
        authId: 'sales-auth',
        username: 'sales01',
        name: 'Sales One',
        role: 'salesman',
        active: true,
      );
      addTearDown(() {
        CloudStore.enabled = false;
        CloudStore.actor = null;
      });

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(event, (_) async => null);
      messenger.setMockMethodCallHandler(orientation, (_) async => null);
      messenger.setMockMethodCallHandler(method, (call) async {
        switch (call.method) {
          case 'state':
            return 1;
          case 'request':
            return true;
          case 'start':
            return {
              'textureId': 1,
              'numberOfCameras': 1,
              'currentTorchState': 0,
              'cameraDirection': CameraFacing.back.rawValue,
              'handlesCropAndRotation': true,
              'naturalDeviceOrientation': 'PORTRAIT_UP',
              'sensorOrientation': 90,
              'size': {'width': 640.0, 'height': 480.0},
            };
          default:
            return null;
        }
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(method, null);
        messenger.setMockMethodCallHandler(event, null);
        messenger.setMockMethodCallHandler(orientation, null);
      });

      final rates = LiveCloudRates();
      addTearDown(rates.dispose);
      final inventory = GoldRingInventory();
      addTearDown(inventory.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<RateProvider>.value(value: rates),
            ChangeNotifierProvider<InventoryProvider>.value(value: inventory),
          ],
          child: const MaterialApp(home: NewBillScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Admin updates gold rate and wastage while salesman already has NewBillScreen open.
      rates.remoteGoldRate = 8000.0;
      rates.remoteGoldWastage = 12.0;

      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();

      final scanner = tester.widget<MobileScanner>(find.byType(MobileScanner));
      scanner.onDetect!(
        const BarcodeCapture(barcodes: [Barcode(rawValue: 'G-RIN-0001')]),
      );
      await tester.pumpAndSettle();

      // 10g * 8000 * (22/24) * 1.12 + 500 = 82633.33
      expect(rates.loadCalls, greaterThanOrEqualTo(2));
      expect(find.textContaining('Rate: ₹8000.0 • Wastage: 12.0%'), findsOneWidget);
      expect(find.textContaining('Total: ₹82633.33'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
