import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:price_calculator/models/inventory_item.dart';
import 'package:price_calculator/providers/inventory_provider.dart';
import 'package:price_calculator/screens/inventory/all_items_screen.dart';
import 'package:provider/provider.dart';

class TestInventoryProvider extends InventoryProvider {
  TestInventoryProvider(this.testItems);

  final List<InventoryItem> testItems;
  int loads = 0;

  @override
  List<InventoryItem> get items => testItems;

  @override
  Future<void> loadInventoryItems() async {
    loads++;
    notifyListeners();
  }
}

InventoryItem item(
  String sku,
  String category, {
  String material = ItemMaterial.gold,
  String status = ItemStatus.inStock,
  int quantity = 10,
}) => InventoryItem(
  uid: sku,
  sku: sku,
  category: category,
  material: material,
  purity: ItemPurity.k22,
  grossWeight: 5,
  netWeight: 5,
  stoneWeight: 0,
  makingCharge: 100,
  quantity: quantity,
  location: 'Counter',
  status: status,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<void> selectCategory(WidgetTester tester, String category) async {
  await tester.tap(find.byType(DropdownButton<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(category).last);
  await tester.pumpAndSettle();
}

Future<TestInventoryProvider> pumpInventory(
  WidgetTester tester,
  List<InventoryItem> items, {
  bool lowStock = false,
}) async {
  final provider = TestInventoryProvider(items);
  await tester.pumpWidget(
    ChangeNotifierProvider<InventoryProvider>(
      create: (_) => provider,
      child: MaterialApp(home: AllItemsScreen(filterLowStock: lowStock)),
    ),
  );
  await tester.pumpAndSettle();
  return provider;
}

void main() {
  testWidgets('category selection combines with material, status and search', (
    tester,
  ) async {
    await pumpInventory(tester, [
      item('G-RIN-001', ItemCategory.ring),
      item('S-RIN-001', ItemCategory.ring, material: ItemMaterial.silver),
      item('G-RIN-002', ItemCategory.ring, status: ItemStatus.sold),
      item('G-CHA-001', ItemCategory.chain),
    ]);

    await selectCategory(tester, 'Ring');
    expect(find.text('G-CHA-001'), findsNothing);
    expect(find.text('S-RIN-001'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Gold'));
    await tester.pumpAndSettle();
    expect(find.text('S-RIN-001'), findsNothing);
    await tester.tap(find.widgetWithText(FilterChip, 'In Stock'));
    await tester.pumpAndSettle();
    expect(find.text('G-RIN-002'), findsNothing);
    expect(find.text('G-RIN-001'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'CHA');
    await tester.pumpAndSettle();
    expect(find.text('No items found'), findsOneWidget);
    await selectCategory(tester, 'All categories');
    expect(find.text('G-CHA-001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty category can be changed and refreshed', (tester) async {
    final provider = await pumpInventory(tester, [
      item('G-CHA-001', ItemCategory.chain),
    ]);
    await selectCategory(tester, 'Ring');
    expect(find.text('No items found'), findsOneWidget);
    expect(find.byType(FilterChip), findsNWidgets(4));
    final loads = provider.loads;
    await tester.drag(find.byType(ListView), const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(provider.loads, greaterThan(loads));
    await selectCategory(tester, 'Chain');
    expect(find.text('G-CHA-001'), findsOneWidget);
    await selectCategory(tester, 'All categories');
    expect(find.text('G-CHA-001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('category selection respects low stock mode', (tester) async {
    await pumpInventory(tester, [
      item('LOW-RING', ItemCategory.ring, quantity: 2),
      item('FULL-RING', ItemCategory.ring),
      item(
        'SOLD-RING',
        ItemCategory.ring,
        quantity: 1,
        status: ItemStatus.sold,
      ),
      item('LOW-CHAIN', ItemCategory.chain, quantity: 3),
    ], lowStock: true);
    await selectCategory(tester, 'Ring');
    expect(find.text('LOW-RING'), findsOneWidget);
    expect(find.text('FULL-RING'), findsNothing);
    expect(find.text('SOLD-RING'), findsNothing);
    expect(find.text('LOW-CHAIN'), findsNothing);
    await selectCategory(tester, 'All categories');
    expect(find.text('LOW-CHAIN'), findsOneWidget);
  });
}
