import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:price_calculator/providers/rate_provider.dart';
import 'package:price_calculator/services/cloud_store.dart';
import 'package:price_calculator/screens/billing/new_bill_screen.dart';
import 'package:price_calculator/screens/auth/salesman_home_screen.dart';

class TestRates extends RateProvider {
  @override
  Future<void> loadRates() async {}
}

ShopStaff staff(String role, {bool active = true}) => ShopStaff(
  id: 7,
  authId: 'test-user',
  username: 'sales07',
  name: 'Sales Seven',
  role: role,
  active: active,
);

void main() {
  setUp(() {
    CloudStore.enabled = true;
    CloudStore.actor = null;
  });
  tearDown(() {
    CloudStore.enabled = false;
    CloudStore.actor = null;
  });
  test('permissions fail closed before login and for inactive accounts', () {
    expect(CloudStore.isAdmin, false);
    expect(CloudStore.requireAdmin, throwsStateError);
    CloudStore.actor = staff('salesman');
    expect(CloudStore.isSalesman, true);
    expect(CloudStore.requireAdmin, throwsStateError);
    CloudStore.actor = staff('admin', active: false);
    expect(CloudStore.isAdmin, false);
    CloudStore.actor = staff('admin');
    expect(CloudStore.isAdmin, true);
    CloudStore.actor = staff('super_user');
    expect(CloudStore.isSuperUser, true);
    expect(CloudStore.isAdmin, false);
    expect(CloudStore.isSalesman, false);
    expect(CloudStore.requireAdmin, throwsStateError);
    CloudStore.actor = staff('super_user', active: false);
    expect(CloudStore.isSuperUser, false);
  });
  test('login IDs use the same normalized ID as server-created accounts', () {
    expect(CloudStore.loginEmail('  SALES07  '), 'sales07@jewelmitra.invalid');
  });
  testWidgets(
    'salesman home exposes billing and own bills without admin navigation',
    (tester) async {
      CloudStore.actor = staff('salesman');
      await tester.pumpWidget(const MaterialApp(home: SalesmanHomeScreen()));
      expect(find.text('My bills'), findsOneWidget);
      expect(find.text('Scan items and make a bill'), findsOneWidget);
      expect(find.text('Salesman accounts'), findsNothing);
      expect(find.byType(Drawer), findsNothing);
    },
  );
  testWidgets('salesman cannot add manual bill items or edit discount', (
    tester,
  ) async {
    CloudStore.actor = staff('salesman');
    final rates = TestRates();
    addTearDown(rates.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<RateProvider>.value(
        value: rates,
        child: const MaterialApp(home: NewBillScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final manual = find.widgetWithText(ElevatedButton, 'Add Manual Item');
    expect(tester.widget<ElevatedButton>(manual).onPressed, isNull);
    final discount = find.widgetWithText(TextFormField, 'Discount amount (₹)');
    await tester.ensureVisible(discount);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: discount, matching: find.byType(TextField)),
          )
          .readOnly,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
