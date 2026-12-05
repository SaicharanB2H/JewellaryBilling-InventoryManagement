import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:price_calculator/models/inventory_item.dart';
import 'package:price_calculator/services/label_studio_service.dart';

void main() {
  test('pairing QR fills address and key without enabling printing', () {
    final config = LabelStudioConfig.fromPairingQr(
      jsonEncode({
        'app': 'JewelMitraLabelBridge',
        'version': 1,
        'address': 'http://192.168.31.15:8766',
        'key': 'a-valid-pairing-key-123',
      }),
    );
    expect(config.address, 'http://192.168.31.15:8766');
    expect(config.key, 'a-valid-pairing-key-123');
    expect(config.autoPrint, false);
  });

  test('inventory QR and malformed pairing data are rejected', () {
    for (final value in [
      'G-RIN-0001',
      '{}',
      jsonEncode({
        'app': 'JewelMitraLabelBridge',
        'version': 1,
        'address': 'file:///tmp',
        'key': 'a-valid-pairing-key-123',
      }),
    ]) {
      expect(
        () => LabelStudioConfig.fromPairingQr(value),
        throwsFormatException,
      );
    }
  });
  const config = LabelStudioConfig(
    address: 'http://192.168.1.10:8766',
    key: 'test-key',
  );

  test(
    'prints saved item SKU and net weight using a stable request ID',
    () async {
      final item = InventoryItem(
        uid: 'item-1',
        sku: 'G-RIN-0001',
        category: 'Ring',
        material: 'Gold',
        purity: '22K',
        grossWeight: 15,
        netWeight: 12.345,
        stoneWeight: 2.655,
        makingCharge: 0,
        quantity: 1,
        location: 'Shop',
        status: 'inStock',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer test-key');
        expect(request.url.path, '/jobs');
        expect(jsonDecode(request.body), {
          'id': 'item-1',
          'sku': 'G-RIN-0001',
          'netWeight': 12.345,
        });
        return http.Response('{"status":"sent"}', 200);
      });
      expect(
        await LabelStudioService(config, client: client).printItem(item),
        contains('sent'),
      );
    },
  );

  test('bad pairing response is surfaced', () async {
    final client = MockClient(
      (_) async => http.Response('{"error":"Pairing key is incorrect"}', 401),
    );
    await expectLater(
      LabelStudioService(config, client: client).checkConnection(),
      throwsStateError,
    );
  });

  test('unreachable laptop gives a readable connection error', () async {
    final client = MockClient(
      (_) async => throw http.ClientException('No route to host'),
    );
    await expectLater(
      LabelStudioService(config, client: client).checkConnection(),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('hotspot'),
        ),
      ),
    );
  });

  test('addresses cannot contain credentials or extra paths', () {
    for (final address in [
      'file:///tmp',
      'http://user:password@192.168.1.1',
      'http://192.168.1.1/path',
    ]) {
      expect(
        () => LabelStudioConfig(address: address).endpoint('/health'),
        throwsFormatException,
      );
    }
  });
}
