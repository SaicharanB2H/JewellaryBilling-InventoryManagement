import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:price_calculator/models/inventory_item.dart';
import 'package:price_calculator/providers/inventory_provider.dart';
import 'package:price_calculator/providers/rate_provider.dart';
import 'package:price_calculator/screens/billing/new_bill_screen.dart';
import 'package:provider/provider.dart';

class ScannerInventory extends InventoryProvider {
  final lookedUpSkus = <String>[];

  @override
  Future<InventoryItem?> getItemBySku(String sku) async {
    lookedUpSkus.add(sku);
    return InventoryItem(
      uid: 'anklet-1',
      sku: sku,
      category: ItemCategory.anklet,
      material: ItemMaterial.silver,
      purity: ItemPurity.s925,
      grossWeight: 21,
      netWeight: 21,
      stoneWeight: 0,
      makingCharge: 500,
      quantity: 1,
      location: 'Counter',
      status: sku == 'S-ANK-0002' ? ItemStatus.sold : ItemStatus.inStock,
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

  testWidgets('recovered billing scanner adds one in-stock item per scan', (
    tester,
  ) async {
    var starts = 0;
    var focusRequests = 0;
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
          expect(call.arguments['cameraResolution'], [1280, 720]);
          expect(call.arguments['autoZoom'], isTrue);
          starts++;
          if (starts == 1) {
            throw PlatformException(
              code: 'error',
              message: 'ML Kit startup failed',
            );
          }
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
        case 'setFocus':
          focusRequests++;
          return null;
        default:
          return null;
      }
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(method, null);
      messenger.setMockMethodCallHandler(event, null);
      messenger.setMockMethodCallHandler(orientation, null);
    });
    final inventory = ScannerInventory();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => RateProvider()),
          ChangeNotifierProvider<InventoryProvider>.value(value: inventory),
        ],
        child: const MaterialApp(home: NewBillScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to start the camera'), findsOneWidget);
    await tester.tap(find.text('Retry camera'));
    await tester.pumpAndSettle();
    expect(starts, 2);
    expect(find.text('Retry camera'), findsNothing);

    MobileScanner scanner() =>
        tester.widget<MobileScanner>(find.byType(MobileScanner));
    expect(scanner().tapToFocus, isTrue);
    await tester.tap(find.byType(MobileScanner));
    await tester.pumpAndSettle();
    expect(focusRequests, 1);
    expect(
      scanner().scanWindow,
      Rect.fromCenter(
        center: tester.getSize(find.byType(MobileScanner)).center(Offset.zero),
        width: 180,
        height: 180,
      ),
    );
    scanner().onDetect!(
      const BarcodeCapture(
        barcodes: [
          Barcode(rawValue: 'S-ANK-0002', format: BarcodeFormat.code128),
          Barcode(rawValue: 'S-ANK-0001', format: BarcodeFormat.qrCode),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(inventory.lookedUpSkus, isEmpty);
    expect(find.byType(Dialog), findsOneWidget);

    scanner().onDetect!(
      const BarcodeCapture(barcodes: [Barcode(rawValue: 'S-ANK-0002')]),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('S-ANK-0002 is unavailable for sale (Sold)'),
      findsOneWidget,
    );
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    scanner().onDetect!(
      const BarcodeCapture(
        barcodes: [
          Barcode(rawValue: '  S-ANK-0001\n', format: BarcodeFormat.qrCode),
          Barcode(rawValue: 'S-ANK-0001', format: BarcodeFormat.code128),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(inventory.lookedUpSkus, ['S-ANK-0002', 'S-ANK-0001']);
    expect(find.byType(Dialog), findsNothing);
    final discountField = find.widgetWithText(
      TextFormField,
      'Discount amount (₹)',
    );
    await tester.ensureVisible(discountField);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(discountField).controller!.text,
      isEmpty,
    );
    double payableTotal() => double.parse(
      tester
          .widget<Text>(find.byKey(const ValueKey('bill-payable-total')))
          .data!
          .replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    final originalTotal = payableTotal();
    await tester.enterText(discountField, '-1');
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid discount amount'), findsOneWidget);
    await tester.enterText(discountField, '99999999');
    await tester.pumpAndSettle();
    expect(find.text('Discount cannot exceed the final price'), findsOneWidget);
    await tester.enterText(discountField, '100');
    await tester.pumpAndSettle();
    expect(payableTotal(), closeTo(originalTotal - 100, 0.01));
    await tester.enterText(discountField, '');
    await tester.pumpAndSettle();
    expect(payableTotal(), originalTotal);
    expect(find.byType(Dialog), findsNothing);
    expect(
      find
          .byType(TextFormField)
          .evaluate()
          .map((e) => (e.widget as TextFormField).initialValue),
      contains('Anklet (S-ANK-0001)'),
    );
    expect(tester.takeException(), isNull);
  });
}
