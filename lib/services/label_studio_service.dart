import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/inventory_item.dart';

class LabelStudioConfig {
  final String address;
  final String key;
  final bool autoPrint;
  const LabelStudioConfig({
    this.address = '',
    this.key = '',
    this.autoPrint = false,
  });
  bool get configured => address.isNotEmpty && key.isNotEmpty;

  factory LabelStudioConfig.fromPairingQr(String value) {
    try {
      final data = jsonDecode(value);
      if (data is! Map<String, dynamic> ||
          data['app'] != 'JewelMitraLabelBridge' ||
          data['version'] != 1 ||
          data['address'] is! String ||
          data['key'] is! String) {
        throw const FormatException();
      }
      final config = LabelStudioConfig(
        address: data['address'] as String,
        key: data['key'] as String,
      );
      config.endpoint('/health');
      if (!config.configured ||
          config.key.length < 16 ||
          config.key.length > 200) {
        throw const FormatException();
      }
      return config;
    } catch (_) {
      throw const FormatException(
        'Scan the Jewel Mitra pairing QR shown on your laptop.',
      );
    }
  }

  static Future<LabelStudioConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    return LabelStudioConfig(
      address: prefs.getString('labelStudio.address') ?? '',
      key: prefs.getString('labelStudio.key') ?? '',
      autoPrint: prefs.getBool('labelStudio.autoPrint') ?? false,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('labelStudio.address', address);
    await prefs.setString('labelStudio.key', key);
    await prefs.setBool('labelStudio.autoPrint', autoPrint);
  }

  Uri endpoint(String path) {
    final uri = Uri.tryParse(address);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException(
        'Enter the laptop address, for example http://192.168.1.10:8766',
      );
    }
    return uri.replace(path: path);
  }
}

class LabelStudioService {
  final LabelStudioConfig config;
  final http.Client? client;
  LabelStudioService(this.config, {this.client});

  Future<Map<String, dynamic>> _request(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (!config.configured) {
      throw StateError(
        'Set up Label Print Studio in Inventory > printer settings.',
      );
    }
    final connection = client ?? http.Client();
    try {
      final headers = {
        'Authorization': 'Bearer ${config.key}',
        'Content-Type': 'application/json',
      };
      final url = config.endpoint(path);
      final response =
          await (body == null
                  ? connection.get(url, headers: headers)
                  : connection.post(
                      url,
                      headers: headers,
                      body: jsonEncode(body),
                    ))
              .timeout(const Duration(seconds: 8));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw StateError(
          data['error'] as String? ?? 'Print bridge request failed',
        );
      }
      return data;
    } on TimeoutException {
      throw StateError(
        'The laptop did not respond. Check that the print bridge is running and the devices can reach each other.',
      );
    } on http.ClientException {
      throw StateError(
        'Cannot reach the laptop over Wi-Fi. Try connecting the laptop to your phone hotspot and scan a fresh pairing QR.',
      );
    } finally {
      if (client == null) connection.close();
    }
  }

  Future<Map<String, dynamic>> checkConnection() => _request('/health');

  Future<String> printItem(InventoryItem item, {String? requestId}) async {
    final id = requestId ?? item.uid;
    var job = await _request('/jobs', {
      'id': id,
      'sku': item.sku,
      'netWeight': item.netWeight,
    });
    for (var attempt = 0; attempt < 20; attempt++) {
      final status = job['status'];
      if (status == 'sent') return 'Label sent to the laptop printer.';
      if (status == 'previewed') {
        return 'Preview generated on laptop. Bridge is in preview-only mode.';
      }
      if (status == 'failed' || status == 'unknown') {
        throw StateError(job['error'] as String? ?? 'Printing failed');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
      job = await _request('/jobs/$id');
    }
    return 'Label is still queued or printing. Check the laptop before printing another copy.';
  }
}
