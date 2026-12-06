import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/invoice.dart';

class ShopStaff {
  final int id;
  final String authId, username, name, role;
  final bool active;
  final String? shopId;
  final bool legacyShop;
  const ShopStaff({
    required this.id,
    required this.authId,
    required this.username,
    required this.name,
    required this.role,
    required this.active,
    this.shopId,
    this.legacyShop = false,
  });
  bool get isAdmin => role == 'admin';
  bool get isSuperUser => role == 'super_user';
  factory ShopStaff.fromMap(Map<String, dynamic> row) => ShopStaff(
    id: row['id'] as int,
    authId: row['auth_id'] as String,
    username: row['username'] as String,
    name: row['full_name'] as String,
    role: row['role'] as String,
    active: row['is_active'] as bool,
    shopId: row['shop_id'] as String?,
    legacyShop: row['legacy_shop'] == true,
  );
}

/// Production uses the shared database exclusively. SQLite remains available
/// only for legacy imports and existing local unit-test fixtures.
class CloudStore {
  static bool enabled = false;
  static ShopStaff? actor;
  static SupabaseClient get client => Supabase.instance.client;
  static bool get isAdmin =>
      !enabled || (actor?.isAdmin == true && actor?.active == true);
  static bool get isSalesman =>
      enabled && actor?.role == 'salesman' && actor?.active == true;
  static bool get isSuperUser =>
      enabled && actor?.isSuperUser == true && actor?.active == true;
  static String loginEmail(String username) =>
      '${username.trim().toLowerCase()}@jewelmitra.invalid';

  static Future<ShopStaff?> loadActor() async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) {
      actor = null;
      return null;
    }
    final row = await client
        .from('jm_staff')
        .select()
        .eq('auth_id', uid)
        .maybeSingle();
    if (client.auth.currentUser?.id != uid) return loadActor();
    if (row == null || row['is_active'] != true) {
      actor = null;
      await client.auth.signOut();
      throw StateError(
        'This account or shop is paused or deleted. Contact your administrator.',
      );
    }
    actor = ShopStaff.fromMap(row);
    return actor;
  }

  static void requireAdmin() {
    if (!isAdmin) throw StateError('Admin access required');
  }

  static Future<List<Map<String, dynamic>>> rows(
    String table, {
    String? field,
    Object? equals,
    String? select,
  }) async {
    final result = <Map<String, dynamic>>[];
    for (var offset = 0; ; offset += 500) {
      var query = client.from(table).select(select ?? '*');
      if (table == 'jm_inventory') query = query.neq('status', 'archived');
      if (field != null && equals != null) query = query.eq(field, equals);
      final page = await query
          .order(table == 'jm_inventory' ? 'uid' : 'id')
          .range(offset, offset + 499);
      result.addAll(page);
      if (page.length < 500) break;
    }
    return result;
  }

  static Future<List<Map<String, dynamic>>> inventory() => rows('jm_inventory');
  static Future<Map<String, dynamic>?> item(String field, String value) =>
      client
          .from('jm_inventory')
          .select()
          .eq(field, value)
          .neq('status', 'archived')
          .maybeSingle();
  static Future<int> addItem(Map<String, dynamic> data) async {
    requireAdmin();
    await client.from('jm_inventory').insert(data);
    return 1;
  }

  static Future<int> updateItem(String uid, Map<String, dynamic> data) async {
    requireAdmin();
    final result = await client
        .from('jm_inventory')
        .update(data)
        .eq('uid', uid)
        .select('uid');
    if (result.isEmpty) throw StateError('Item not updated');
    return 1;
  }

  static Future<int> deleteItem(String uid) async {
    requireAdmin();
    await client
        .from('jm_inventory')
        .update({
          'status': 'archived',
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        })
        .eq('uid', uid);
    return 1;
  }

  static Future<int> logTransaction(Map<String, dynamic> row) async {
    requireAdmin();
    final data = {...row, 'user': actor!.username}..remove('id');
    await client.from('jm_inventory_transactions').insert(data);
    return 1;
  }

  static Future<Map<String, dynamic>> settings() async {
    final row = await client.from('jm_settings').select().eq('id', 1).single();
    return {...Map<String, dynamic>.from(row['data'] as Map), 'id': 1};
  }

  static Future<int> updateSettings(Map<String, dynamic> value) async {
    requireAdmin();
    final data = {...await settings(), ...value}..remove('id');
    final result = await client
        .from('jm_settings')
        .update({
          'data': data,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', 1)
        .select('id');
    if (result.isEmpty) throw StateError('Settings not updated');
    return 1;
  }

  static Future<List<Map<String, dynamic>>> invoices() async {
    final result = await rows(
      'jm_invoices',
      select: '*, items:jm_invoice_items(*)',
    );
    result.sort(
      (a, b) =>
          (b['invoice_date'] as String).compareTo(a['invoice_date'] as String),
    );
    return result;
  }

  static Invoice invoiceFromMap(Map<String, dynamic> row) => Invoice.fromMap(
    row,
    (row['items'] as List)
        .map(
          (item) => InvoiceItem.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList(),
  );
  static Future<Invoice> createSale({
    required String requestId,
    required String customerName,
    required String customerPhone,
    required List<Map<String, dynamic>> lines,
    required double discount,
    String? notes,
  }) async {
    final result = await client.rpc(
      'jm_create_sale',
      params: {
        'p_request_id': requestId,
        'p_customer_name': customerName,
        'p_customer_phone': customerPhone,
        'p_lines': lines,
        'p_discount': discount,
        'p_notes': notes,
      },
    );
    return invoiceFromMap(Map<String, dynamic>.from(result as Map));
  }

  static Future<int> updatePayment(Invoice invoice) async {
    requireAdmin();
    await client
        .from('jm_invoices')
        .update({
          'payment_status': invoice.paymentStatus.name,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', invoice.id!);
    return 1;
  }

  static Future<Map<String, dynamic>> inventoryStats() async {
    final items = await inventory();
    final stock = items.where((i) => i['status'] == 'in_stock');
    double weight(String metal) => stock
        .where((i) => i['material'] == metal)
        .fold(0.0, (sum, i) => sum + (i['net_weight'] as num).toDouble());
    return {
      'totalItems': items.length,
      'inStockCount': stock.length,
      'goldWeightInStock': weight('Gold'),
      'silverWeightInStock': weight('Silver'),
      'soldCount': items.where((i) => i['status'] == 'sold').length,
      'issuedCount': items.where((i) => i['status'] == 'issued').length,
      'lowStockCount': stock.where((i) => (i['quantity'] as int) < 5).length,
    };
  }

  static Future<Map<String, dynamic>> dashboard() async {
    requireAdmin();
    final bills = await invoices();
    final now = DateTime.now();
    final today = bills.where((b) {
      final d = DateTime.parse(b['invoice_date'] as String).toLocal();
      return d.year == now.year && d.month == now.month && d.day == now.day;
    });
    final month = bills.where((b) {
      final d = DateTime.parse(b['invoice_date'] as String).toLocal();
      return d.year == now.year && d.month == now.month;
    });
    final pending = bills.where((b) => b['payment_status'] == 'pending');
    double sum(Iterable<Map<String, dynamic>> list) =>
        list.fold(0.0, (s, b) => s + (b['total_amount'] as num).toDouble());
    return {
      'todaySales': sum(today),
      'todayInvoiceCount': today.length,
      'monthSales': sum(month),
      'monthInvoiceCount': month.length,
      'customerCount': (await rows('jm_customers')).length,
      'productCount': (await inventory()).length,
      'pendingInvoiceCount': pending.length,
      'pendingInvoiceAmount': sum(pending),
    };
  }
}
