import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:price_calculator/models/inventory_item.dart';
import 'package:price_calculator/models/inventory_transaction.dart';
import 'package:price_calculator/providers/inventory_provider.dart';
import 'package:price_calculator/screens/inventory/all_items_screen.dart';
import 'package:price_calculator/screens/inventory/item_detail_screen.dart';
import 'package:provider/provider.dart';

class EditableTestInventoryProvider extends InventoryProvider {
  EditableTestInventoryProvider(List<InventoryItem> initialItems)
    : _store = List<InventoryItem>.from(initialItems);

  final List<InventoryItem> _store;
  final List<InventoryTransaction> _txStore = [];
  int updateCalls = 0;

  @override
  List<InventoryItem> get items => _store;

  @override
  List<InventoryTransaction> get transactions => _txStore;

  @override
  Future<void> loadInventoryItems() async {
    notifyListeners();
  }

  @override
  Future<void> loadTransactionsForItem(String itemUid) async {
    notifyListeners();
  }

  @override
  Future<bool> updateInventoryItem({
    required String uid,
    String? category,
    String? material,
    String? purity,
    double? grossWeight,
    double? netWeight,
    double? stoneWeight,
    double? makingCharge,
    int? quantity,
    String? location,
    String? status,
    String? photoPath,
    bool clearPhoto = false,
    String user = 'admin',
  }) async {
    updateCalls++;
    final index = _store.indexWhere((e) => e.uid == uid);
    if (index == -1) return false;

    final current = _store[index];
    final updated = InventoryItem(
      uid: current.uid,
      sku: current.sku,
      category: category ?? current.category,
      material: material ?? current.material,
      purity: purity ?? current.purity,
      grossWeight: grossWeight ?? current.grossWeight,
      netWeight: netWeight ?? current.netWeight,
      stoneWeight: stoneWeight ?? current.stoneWeight,
      makingCharge: makingCharge ?? current.makingCharge,
      quantity: quantity ?? current.quantity,
      location: location ?? current.location,
      status: status ?? current.status,
      photoPath: clearPhoto ? null : (photoPath ?? current.photoPath),
      createdAt: current.createdAt,
      updatedAt: DateTime(2026, 12, 6),
    );
    _store[index] = updated;
    _txStore.insert(
      0,
      InventoryTransaction(
        itemUid: uid,
        action: TransactionAction.updated,
        user: user,
        timestamp: DateTime(2026, 12, 6),
        notes: 'Item updated: ${current.sku}',
      ),
    );
    notifyListeners();
    return true;
  }
}

InventoryItem sampleItem() => InventoryItem(
  uid: 'uid-1',
  sku: 'G-RIN-0001',
  category: ItemCategory.ring,
  material: ItemMaterial.gold,
  purity: ItemPurity.k22,
  grossWeight: 10.5,
  netWeight: 9.5,
  stoneWeight: 1.0,
  makingCharge: 1200,
  quantity: 2,
  location: 'Display-A1',
  status: ItemStatus.inStock,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

Finder fieldByLabel(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  testWidgets(
    'clicking item exposes edit option, keeps SKU read-only, and updates details',
    (tester) async {
      final provider = EditableTestInventoryProvider([sampleItem()]);

      await tester.pumpWidget(
        ChangeNotifierProvider<InventoryProvider>.value(
          value: provider,
          child: const MaterialApp(home: AllItemsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Click on item in AllItemsScreen
      await tester.tap(find.text('G-RIN-0001'));
      await tester.pumpAndSettle();

      expect(find.byType(ItemDetailScreen), findsOneWidget);
      final editIcon = find.byTooltip('Edit Item');
      expect(editIcon, findsOneWidget);

      // Open Edit screen
      await tester.tap(editIcon);
      await tester.pumpAndSettle();

      expect(find.text('Edit Item'), findsOneWidget);
      expect(find.text('SKU ID cannot be changed'), findsOneWidget);

      // Verify SKU field is disabled / read-only
      final skuField = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'G-RIN-0001'),
      );
      expect(skuField.enabled, isFalse);

      // Change category to Chain
      await tester.tap(find.text('Ring'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chain').last);
      await tester.pumpAndSettle();

      // Change material to Silver (purity should switch cleanly to Silver options)
      await tester.tap(find.text('Gold'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Silver').last);
      await tester.pumpAndSettle();
      expect(find.text('999 Silver'), findsOneWidget);

      // Update weights, making charge, quantity, location, and status
      await tester.ensureVisible(fieldByLabel('Gross Weight (g) *'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Gross Weight (g) *'), '15.25');
      await tester.enterText(fieldByLabel('Net Weight (g) *'), '14.0');
      await tester.ensureVisible(fieldByLabel('Stone Weight (g)'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Stone Weight (g)'), '1.5');
      await tester.ensureVisible(fieldByLabel('Making Charge (₹) *'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Making Charge (₹) *'), '2500');
      await tester.ensureVisible(fieldByLabel('Quantity *'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Quantity *'), '4');
      await tester.enterText(fieldByLabel('Location *'), 'Vault-B2');

      final statusText = find.text('In Stock');
      await tester.scrollUntilVisible(statusText, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(statusText);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Issued to Karigar').last);
      await tester.pumpAndSettle();

      // Save changes
      final saveLabel = find.text('Save Changes');
      await tester.scrollUntilVisible(saveLabel, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(saveLabel);
      await tester.pumpAndSettle();

      // Returned to ItemDetailScreen with updated fields & unchanged SKU
      expect(find.byType(ItemDetailScreen), findsOneWidget);
      expect(provider.updateCalls, 1);
      expect(provider.items.single.sku, 'G-RIN-0001');
      expect(provider.items.single.category, ItemCategory.chain);
      expect(provider.items.single.material, ItemMaterial.silver);
      expect(provider.items.single.purity, ItemPurity.s999);
      expect(provider.items.single.grossWeight, 15.25);
      expect(provider.items.single.netWeight, 14.0);
      expect(provider.items.single.stoneWeight, 1.5);
      expect(provider.items.single.makingCharge, 2500.0);
      expect(provider.items.single.quantity, 4);
      expect(provider.items.single.location, 'Vault-B2');
      expect(provider.items.single.status, ItemStatus.issued);

      expect(find.text('Chain'), findsOneWidget);
      expect(find.text('Silver'), findsOneWidget);
      expect(find.text('999 Silver'), findsOneWidget);
      expect(find.text('Vault-B2'), findsOneWidget);
      expect(find.text('15.25 g'), findsOneWidget);
      expect(find.text('14.00 g'), findsOneWidget);
      expect(find.text('₹2500.00'), findsOneWidget);
      expect(find.text('Updated'), findsOneWidget);

      // Navigate back to AllItemsScreen and verify updated summary
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.text('Chain • Silver • 999 Silver'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('edit form validates weights and quantity before saving', (
    tester,
  ) async {
    final provider = EditableTestInventoryProvider([sampleItem()]);

    await tester.pumpWidget(
      ChangeNotifierProvider<InventoryProvider>.value(
        value: provider,
        child: MaterialApp(home: ItemDetailScreen(item: sampleItem())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit Item'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(fieldByLabel('Gross Weight (g) *'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldByLabel('Gross Weight (g) *'), '0');
    await tester.enterText(fieldByLabel('Net Weight (g) *'), '5');
    await tester.ensureVisible(fieldByLabel('Stone Weight (g)'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldByLabel('Stone Weight (g)'), '6');
    await tester.ensureVisible(fieldByLabel('Quantity *'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldByLabel('Quantity *'), '0');

    final saveLabel = find.text('Save Changes');
    await tester.scrollUntilVisible(saveLabel, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(saveLabel);
    await tester.pumpAndSettle();

    expect(provider.updateCalls, 0);
    expect(find.text('Must be > 0'), findsNWidgets(2));
    expect(find.text('Cannot exceed net weight'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
