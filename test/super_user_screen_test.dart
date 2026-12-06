import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:price_calculator/services/cloud_store.dart';
import 'package:price_calculator/screens/auth/super_user_screen.dart';

void main() {
  setUp(() {
    CloudStore.enabled = true;
    CloudStore.actor = const ShopStaff(
      id: 1,
      authId: 'owner',
      username: 'owner',
      name: 'Owner',
      role: 'super_user',
      active: true,
    );
  });
  tearDown(() {
    CloudStore.enabled = false;
    CloudStore.actor = null;
  });
  testWidgets(
    'shop pause retains target and permanent delete requires typed shop name',
    (tester) async {
      final actions = <Map<String, dynamic>>[];
      var active = true;
      Future<Map<String, dynamic>> manage(Map<String, dynamic> body) async {
        actions.add(body);
        if (body['action'] == 'setShopActive') active = body['active'] as bool;
        return {
          'ok': true,
          'shops': [
            {
              'id': 'shop-a',
              'name': 'Test Jewellers',
              'is_active': active,
              'deleting': false,
              'staff': [
                {
                  'full_name': 'Shop admin',
                  'username': 'shopadmin',
                  'role': 'admin',
                  'is_active': true,
                },
              ],
            },
          ],
        };
      }

      await tester.pumpWidget(
        MaterialApp(home: SuperUserScreen(manageAccounts: manage)),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pause shop'));
      await tester.pumpAndSettle();
      expect(actions.where((a) => a['action'] == 'setShopActive').single, {
        'action': 'setShopActive',
        'shopId': 'shop-a',
        'active': false,
      });
      expect(find.text('Resume shop'), findsOneWidget);
      await tester.tap(find.text('Delete shop and data'));
      await tester.pumpAndSettle();
      final delete = find.widgetWithText(TextButton, 'Permanently delete');
      expect(tester.widget<TextButton>(delete).onPressed, isNull);
      final confirmation = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(confirmation, 'Wrong shop');
      await tester.pump();
      expect(tester.widget<TextButton>(delete).onPressed, isNull);
      await tester.enterText(confirmation, 'Test Jewellers');
      await tester.pump();
      expect(tester.widget<TextButton>(delete).onPressed, isNotNull);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(actions.where((a) => a['action'] == 'deleteShop').single, {
        'action': 'deleteShop',
        'shopId': 'shop-a',
        'confirmName': 'Test Jewellers',
      });
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('ordinary admin cannot open super-user management', (
    tester,
  ) async {
    CloudStore.actor = const ShopStaff(
      id: 2,
      authId: 'admin',
      username: 'admin',
      name: 'Admin',
      role: 'admin',
      active: true,
    );
    var called = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SuperUserScreen(
          manageAccounts: (body) async {
            called = true;
            return {'ok': true, 'shops': []};
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(called, false);
    expect(find.text('Super-user access required'), findsOneWidget);
    expect(find.text('Create shop and admin'), findsNothing);
  });
}
