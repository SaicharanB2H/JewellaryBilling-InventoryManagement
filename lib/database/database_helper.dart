import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/models.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  DatabaseHelper._internal();

  factory DatabaseHelper() {
    return _instance;
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'jewelry_shop.db');
    return await openDatabase(
      path,
      version: 5, // Updated version to 5 for stone weight field
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL,
        phone TEXT NOT NULL,
        role TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''');

    // Customers table
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        email TEXT,
        address TEXT,
        gstin TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''');

    // Products table
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        purity TEXT NOT NULL,
        weight REAL NOT NULL,
        making_charges REAL NOT NULL,
        wastage_percent REAL NOT NULL,
        stone_charges REAL,
        description TEXT,
        stock_quantity INTEGER,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''');

    // Invoices table
    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT UNIQUE NOT NULL,
        customer_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,
        invoice_date TEXT NOT NULL,
        subtotal REAL NOT NULL,
        discount_amount REAL NOT NULL DEFAULT 0,
        discount_percent REAL NOT NULL DEFAULT 0,
        tax_percent REAL NOT NULL,
        tax_amount REAL NOT NULL,
        total_amount REAL NOT NULL,
        payment_status TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT,
        FOREIGN KEY (customer_id) REFERENCES customers (id),
        FOREIGN KEY (user_id) REFERENCES users (id)
      )
    ''');

    // Invoice items table
    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        product_id INTEGER,
        item_name TEXT NOT NULL,
        item_type TEXT NOT NULL,
        purity TEXT NOT NULL,
        weight REAL NOT NULL,
        current_rate REAL NOT NULL,
        making_charges REAL NOT NULL,
        wastage_percent REAL NOT NULL,
        stone_charges REAL,
        item_total REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id),
        FOREIGN KEY (product_id) REFERENCES products (id)
      )
    ''');

    // Shop settings table
    await db.execute('''
      CREATE TABLE shop_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shop_name TEXT NOT NULL,
        address TEXT NOT NULL,
        phone TEXT NOT NULL,
        email TEXT,
        gstin TEXT,
        logo_path TEXT,
        signature_path TEXT,
        gold_rate REAL NOT NULL,
        silver_rate REAL NOT NULL,
        default_tax_percent REAL NOT NULL DEFAULT 3.0,
        default_making_charge_gold REAL NOT NULL DEFAULT 500.0,
        default_making_charge_silver REAL NOT NULL DEFAULT 50.0,
        default_wastage_gold REAL NOT NULL DEFAULT 8.0,
        default_wastage_silver REAL NOT NULL DEFAULT 5.0,
        currency_symbol TEXT NOT NULL DEFAULT '₹',
        rates_updated_at TEXT NOT NULL,
        updated_at TEXT,
        cgst_percent REAL NOT NULL DEFAULT 1.5,
        sgst_percent REAL NOT NULL DEFAULT 1.5
      )
    ''');

    // Create indexes for better performance
    await db.execute('CREATE INDEX idx_customers_phone ON customers (phone)');
    await db.execute('CREATE INDEX idx_customers_name ON customers (name)');
    await db.execute(
      'CREATE INDEX idx_invoices_customer_id ON invoices (customer_id)',
    );
    await db.execute(
      'CREATE INDEX idx_invoices_date ON invoices (invoice_date)',
    );
    await db.execute(
      'CREATE INDEX idx_invoice_items_invoice_id ON invoice_items (invoice_id)',
    );
    await db.execute('CREATE INDEX idx_products_type ON products (type)');

    // Inventory items table
    await db.execute('''
      CREATE TABLE inventory_items (
        uid TEXT PRIMARY KEY,
        sku TEXT UNIQUE NOT NULL,
        category TEXT NOT NULL,
        material TEXT NOT NULL,
        purity TEXT NOT NULL,
        gross_weight REAL NOT NULL,
        net_weight REAL NOT NULL,
        stone_weight REAL NOT NULL DEFAULT 0.0,
        making_charge REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        location TEXT NOT NULL,
        status TEXT NOT NULL,
        photo_path TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Inventory transactions table
    await db.execute('''
      CREATE TABLE inventory_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_uid TEXT NOT NULL,
        action TEXT NOT NULL,
        user TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        notes TEXT,
        FOREIGN KEY (item_uid) REFERENCES inventory_items (uid)
      )
    ''');

    // Create indexes for inventory tables
    await db.execute(
      'CREATE INDEX idx_inventory_items_sku ON inventory_items (sku)',
    );
    await db.execute(
      'CREATE INDEX idx_inventory_items_category ON inventory_items (category)',
    );
    await db.execute(
      'CREATE INDEX idx_inventory_items_material ON inventory_items (material)',
    );
    await db.execute(
      'CREATE INDEX idx_inventory_items_status ON inventory_items (status)',
    );
    await db.execute(
      'CREATE INDEX idx_inventory_transactions_item_uid ON inventory_transactions (item_uid)',
    );
    await db.execute(
      'CREATE INDEX idx_inventory_transactions_timestamp ON inventory_transactions (timestamp)',
    );

    // Insert default admin user
    await db.insert('users', {
      'username': 'admin',
      'password': 'admin123', // In production, this should be hashed
      'full_name': 'System Administrator',
      'email': 'admin@jewelryshop.com',
      'phone': '+1234567890',
      'role': 'admin',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    // Insert default shop settings
    await db.insert('shop_settings', {
      'shop_name': 'Sri Bhargav Rama Jewellers', // Updated shop name
      'address': '123 Main Street, City, State 12345',
      'phone': '9014296309',
      'email': 'info@sribhargavaramajewellers.com', // Updated email
      'gold_rate': 5500.0, // Sample rate
      'silver_rate': 75.0, // Sample rate
      'default_tax_percent': 3.0,
      'default_making_charge_gold': 500.0,
      'default_making_charge_silver': 50.0,
      'default_wastage_gold': 8.0,
      'default_wastage_silver': 5.0,
      'currency_symbol': '₹',
      'rates_updated_at': DateTime.now().toIso8601String(),
      'cgst_percent': 1.5,
      'sgst_percent': 1.5,
    });
  }

  // Handle database upgrades
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add CGST and SGST columns to shop_settings table
      try {
        await db.execute(
          'ALTER TABLE shop_settings ADD COLUMN cgst_percent REAL NOT NULL DEFAULT 1.5',
        );
        await db.execute(
          'ALTER TABLE shop_settings ADD COLUMN sgst_percent REAL NOT NULL DEFAULT 1.5',
        );
      } catch (e) {
        // If columns already exist, update existing records
        await db.rawUpdate(
          'UPDATE shop_settings SET cgst_percent = 1.5, sgst_percent = 1.5',
        );
      }
    }

    if (oldVersion < 3) {
      // Update shop name and phone to Sri Bhargav Rama Jewellers
      try {
        await db.rawUpdate(
          'UPDATE shop_settings SET shop_name = ?, phone = ?, email = ? WHERE id = 1',
          ['Sri Bhargav Rama Jewellers', '9014296309', 'info@sribhargavaramajewellers.com'], // Updated details
        );
      } catch (e) {
        print('Error updating shop settings: $e');
      }
    }

    if (oldVersion < 4) {
      // Add inventory management tables
      await db.execute('''
        CREATE TABLE IF NOT EXISTS inventory_items (
          uid TEXT PRIMARY KEY,
          sku TEXT UNIQUE NOT NULL,
          category TEXT NOT NULL,
          material TEXT NOT NULL,
          purity TEXT NOT NULL,
          gross_weight REAL NOT NULL,
          net_weight REAL NOT NULL,
          stone_weight REAL NOT NULL DEFAULT 0.0,
          making_charge REAL NOT NULL,
          quantity INTEGER NOT NULL DEFAULT 1,
          location TEXT NOT NULL,
          status TEXT NOT NULL,
          photo_path TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS inventory_transactions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          item_uid TEXT NOT NULL,
          action TEXT NOT NULL,
          user TEXT NOT NULL,
          timestamp INTEGER NOT NULL,
          notes TEXT,
          FOREIGN KEY (item_uid) REFERENCES inventory_items (uid)
        )
      ''');

      // Create indexes
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_inventory_items_sku ON inventory_items (sku)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_inventory_items_category ON inventory_items (category)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_inventory_items_material ON inventory_items (material)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_inventory_items_status ON inventory_items (status)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_inventory_transactions_item_uid ON inventory_transactions (item_uid)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_inventory_transactions_timestamp ON inventory_transactions (timestamp)',
      );
    }

    if (oldVersion < 5) {
      // Add stone weight column to inventory_items table for existing databases
      try {
        await db.execute(
          'ALTER TABLE inventory_items ADD COLUMN stone_weight REAL NOT NULL DEFAULT 0.0',
        );
      } catch (e) {
        // Column might already exist, continue
        print('Error adding stone_weight column: $e');
      }
    }
  }

  // Inventory item operations
  Future<int> insertInventoryItem(Map<String, dynamic> item) async {
    final db = await database;
    return await db.insert('inventory_items', item);
  }

  Future<List<Map<String, dynamic>>> getAllInventoryItems() async {
    final db = await database;
    return await db.query('inventory_items', orderBy: 'created_at DESC');
  }

  Future<Map<String, dynamic>?> getInventoryItemByUid(String uid) async {
    final db = await database;
    final maps = await db.query(
      'inventory_items',
      where: 'uid = ?',
      whereArgs: [uid],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<Map<String, dynamic>?> getInventoryItemBySku(String sku) async {
    final db = await database;
    final maps = await db.query(
      'inventory_items',
      where: 'sku = ?',
      whereArgs: [sku],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getInventoryItemsByCategory(
    String category,
  ) async {
    final db = await database;
    return await db.query(
      'inventory_items',
      where: 'category = ?',
      whereArgs: [category],
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getInventoryItemsByMaterial(
    String material,
  ) async {
    final db = await database;
    return await db.query(
      'inventory_items',
      where: 'material = ?',
      whereArgs: [material],
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getInventoryItemsByStatus(
    String status,
  ) async {
    final db = await database;
    return await db.query(
      'inventory_items',
      where: 'status = ?',
      whereArgs: [status],
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> searchInventoryItems(String query) async {
    final db = await database;
    return await db.query(
      'inventory_items',
      where: 'sku LIKE ? OR category LIKE ? OR location LIKE ?',
      whereArgs: ['%$query%', '%$query%', '%$query%'],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> updateInventoryItem(String uid, Map<String, dynamic> item) async {
    final db = await database;
    return await db.update(
      'inventory_items',
      item,
      where: 'uid = ?',
      whereArgs: [uid],
    );
  }

  Future<int> deleteInventoryItem(String uid) async {
    final db = await database;
    return await db.delete(
      'inventory_items',
      where: 'uid = ?',
      whereArgs: [uid],
    );
  }

  // Inventory Transaction operations
  Future<int> insertInventoryTransaction(
    Map<String, dynamic> transaction,
  ) async {
    final db = await database;
    return await db.insert('inventory_transactions', transaction);
  }

  Future<List<Map<String, dynamic>>> getTransactionsByItemUid(
    String itemUid,
  ) async {
    final db = await database;
    return await db.query(
      'inventory_transactions',
      where: 'item_uid = ?',
      whereArgs: [itemUid],
      orderBy: 'timestamp DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllInventoryTransactions() async {
    final db = await database;
    return await db.query('inventory_transactions', orderBy: 'timestamp DESC');
  }

  Future<List<Map<String, dynamic>>> getTransactionsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    return await db.query(
      'inventory_transactions',
      where: 'timestamp BETWEEN ? AND ?',
      whereArgs: [
        startDate.millisecondsSinceEpoch,
        endDate.millisecondsSinceEpoch,
      ],
      orderBy: 'timestamp DESC',
    );
  }

  // Generate next SKU
  Future<String> generateSKU(String material, String category) async {
    final db = await database;
    final prefix = material == 'Gold' ? 'G' : 'S';
    final categoryCode = category.substring(0, 3).toUpperCase();

    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM inventory_items WHERE material = ?',
      [material],
    );

    final count = result.first['count'] as int;
    final sku =
        '$prefix-$categoryCode-${(count + 1).toString().padLeft(4, '0')}';
    return sku;
  }

  // Inventory Dashboard Statistics
  Future<Map<String, dynamic>> getInventoryDashboardData() async {
    final db = await database;

    // Total items
    final totalItemsResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM inventory_items',
    );

    // In stock items
    final inStockResult = await db.rawQuery(
      "SELECT COUNT(*) as count FROM inventory_items WHERE status = 'in_stock'",
    );

    // Total gold weight
    final goldWeightResult = await db.rawQuery(
      "SELECT SUM(net_weight) as total FROM inventory_items WHERE material = 'Gold' AND status = 'in_stock'",
    );

    // Total silver weight
    final silverWeightResult = await db.rawQuery(
      "SELECT SUM(net_weight) as total FROM inventory_items WHERE material = 'Silver' AND status = 'in_stock'",
    );

    // Sold items count
    final soldItemsResult = await db.rawQuery(
      "SELECT COUNT(*) as count FROM inventory_items WHERE status = 'sold'",
    );

    // Issued items count
    final issuedItemsResult = await db.rawQuery(
      "SELECT COUNT(*) as count FROM inventory_items WHERE status = 'issued'",
    );

    // Low stock items (quantity < 5)
    final lowStockResult = await db.rawQuery(
      "SELECT COUNT(*) as count FROM inventory_items WHERE quantity < 5 AND status = 'in_stock'",
    );

    return {
      'totalItems': totalItemsResult.first['count'] ?? 0,
      'inStockCount': inStockResult.first['count'] ?? 0,
      'goldWeightInStock': goldWeightResult.first['total'] ?? 0.0,
      'silverWeightInStock': silverWeightResult.first['total'] ?? 0.0,
      'soldCount': soldItemsResult.first['count'] ?? 0,
      'issuedCount': issuedItemsResult.first['count'] ?? 0,
      'lowStockCount': lowStockResult.first['count'] ?? 0,
    };
  }

  // Get inventory report by date range
  Future<Map<String, dynamic>> getInventoryReportByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;

    // Items sold in date range
    final soldItemsResult = await db.rawQuery(
      '''
      SELECT 
        COUNT(*) as count,
        SUM(net_weight) as total_weight,
        SUM(making_charge) as total_making_charge
      FROM inventory_items i
      JOIN inventory_transactions t ON i.uid = t.item_uid
      WHERE t.action = 'sold' 
        AND t.timestamp BETWEEN ? AND ?
    ''',
      [startDate.millisecondsSinceEpoch, endDate.millisecondsSinceEpoch],
    );

    // Items added in date range
    final addedItemsResult = await db.rawQuery(
      '''
      SELECT COUNT(*) as count
      FROM inventory_items
      WHERE created_at BETWEEN ? AND ?
    ''',
      [startDate.millisecondsSinceEpoch, endDate.millisecondsSinceEpoch],
    );

    return {
      'soldCount': soldItemsResult.first['count'] ?? 0,
      'soldWeight': soldItemsResult.first['total_weight'] ?? 0.0,
      'soldMakingCharges': soldItemsResult.first['total_making_charge'] ?? 0.0,
      'addedCount': addedItemsResult.first['count'] ?? 0,
    };
  }

  // Get top selling categories
  Future<List<Map<String, dynamic>>> getTopSellingCategories(int limit) async {
    final db = await database;
    return await db.rawQuery(
      '''
      SELECT 
        i.category,
        COUNT(*) as count,
        SUM(i.net_weight) as total_weight
      FROM inventory_items i
      JOIN inventory_transactions t ON i.uid = t.item_uid
      WHERE t.action = 'sold'
      GROUP BY i.category
      ORDER BY count DESC
      LIMIT ?
    ''',
      [limit],
    );
  }

  // Get customer by ID
  Future<Map<String, dynamic>?> getCustomerById(int id) async {
    final db = await database;
    final maps = await db.query('customers', where: 'id = ?', whereArgs: [id]);

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  // Get customer by ID as Customer object
  Future<Customer?> getCustomerByIdAsCustomer(int id) async {
    final db = await database;
    final maps = await db.query('customers', where: 'id = ?', whereArgs: [id]);

    if (maps.isNotEmpty) {
      return Customer.fromMap(maps.first);
    }
    return null;
  }

  // Get shop settings
  Future<Map<String, dynamic>?> getShopSettings() async {
    final db = await database;
    final maps = await db.query('shop_settings', limit: 1);

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  // Get shop settings as ShopSettings object
  Future<ShopSettings?> getShopSettingsAsObject() async {
    final db = await database;
    final maps = await db.query('shop_settings', limit: 1);

    if (maps.isNotEmpty) {
      return ShopSettings.fromMap(maps.first);
    }
    return null;
  }

  // Update shop settings
  Future<int> updateShopSettings(Map<String, dynamic> settings) async {
    final db = await database;
    final maps = await db.query('shop_settings', limit: 1);

    if (maps.isNotEmpty) {
      return await db.update(
        'shop_settings',
        settings,
        where: 'id = ?',
        whereArgs: [maps.first['id']],
      );
    } else {
      return await db.insert('shop_settings', settings);
    }
  }

  // Get all invoices
  Future<List<Map<String, dynamic>>> getAllInvoices() async {
    final db = await database;
    final invoiceMaps = await db.query('invoices', orderBy: 'invoice_date DESC');

    List<Map<String, dynamic>> invoices = [];
    for (final invoiceMap in invoiceMaps) {
      final items = await getInvoiceItems(invoiceMap['id'] as int);
      final invoiceWithItems = Map<String, dynamic>.from(invoiceMap);
      invoiceWithItems['items'] = items;
      invoices.add(invoiceWithItems);
    }

    return invoices;
  }

  // Get all invoices as Invoice objects
  Future<List<Invoice>> getAllInvoicesAsInvoiceObjects() async {
    final db = await database;
    final invoiceMaps = await db.query('invoices', orderBy: 'invoice_date DESC');

    List<Invoice> invoices = [];
    for (final invoiceMap in invoiceMaps) {
      final items = await getInvoiceItems(invoiceMap['id'] as int);
      final invoiceItems = items.map((item) => InvoiceItem.fromMap(item)).toList();
      final invoice = Invoice.fromMap(invoiceMap, invoiceItems);
      invoices.add(invoice);
    }

    return invoices;
  }

  // Get invoice items by invoice ID
  Future<List<Map<String, dynamic>>> getInvoiceItems(int invoiceId) async {
    final db = await database;
    final maps = await db.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
    );
    return maps;
  }

  // Get invoices by customer ID
  Future<List<Map<String, dynamic>>> getInvoicesByCustomer(int customerId) async {
    final db = await database;
    final invoiceMaps = await db.query(
      'invoices',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'invoice_date DESC',
    );

    List<Map<String, dynamic>> invoices = [];
    for (final invoiceMap in invoiceMaps) {
      final items = await getInvoiceItems(invoiceMap['id'] as int);
      final invoiceWithItems = Map<String, dynamic>.from(invoiceMap);
      invoiceWithItems['items'] = items;
      invoices.add(invoiceWithItems);
    }

    return invoices;
  }

  // Get invoices by customer ID as Invoice objects
  Future<List<Invoice>> getInvoicesByCustomerAsInvoiceObjects(int customerId) async {
    final db = await database;
    final invoiceMaps = await db.query(
      'invoices',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'invoice_date DESC',
    );

    List<Invoice> invoices = [];
    for (final invoiceMap in invoiceMaps) {
      final items = await getInvoiceItems(invoiceMap['id'] as int);
      final invoiceItems = items.map((item) => InvoiceItem.fromMap(item)).toList();
      final invoice = Invoice.fromMap(invoiceMap, invoiceItems);
      invoices.add(invoice);
    }

    return invoices;
  }

  // Get invoices by date range
  Future<List<Map<String, dynamic>>> getInvoicesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    final invoiceMaps = await db.query(
      'invoices',
      where: 'invoice_date BETWEEN ? AND ?',
      whereArgs: [startDate.toIso8601String(), endDate.toIso8601String()],
      orderBy: 'invoice_date DESC',
    );

    List<Map<String, dynamic>> invoices = [];
    for (final invoiceMap in invoiceMaps) {
      final items = await getInvoiceItems(invoiceMap['id'] as int);
      final invoiceWithItems = Map<String, dynamic>.from(invoiceMap);
      invoiceWithItems['items'] = items;
      invoices.add(invoiceWithItems);
    }

    return invoices;
  }

  // Get invoices by date range as Invoice objects
  Future<List<Invoice>> getInvoicesByDateRangeAsInvoiceObjects(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    final invoiceMaps = await db.query(
      'invoices',
      where: 'invoice_date BETWEEN ? AND ?',
      whereArgs: [startDate.toIso8601String(), endDate.toIso8601String()],
      orderBy: 'invoice_date DESC',
    );

    List<Invoice> invoices = [];
    for (final invoiceMap in invoiceMaps) {
      final items = await getInvoiceItems(invoiceMap['id'] as int);
      final invoiceItems = items.map((item) => InvoiceItem.fromMap(item)).toList();
      final invoice = Invoice.fromMap(invoiceMap, invoiceItems);
      invoices.add(invoice);
    }

    return invoices;
  }

  // Update invoice
  Future<int> updateInvoice(Invoice invoice) async {
    final db = await database;
    return await db.update(
      'invoices',
      {
        'invoice_number': invoice.invoiceNumber,
        'customer_id': invoice.customerId,
        'user_id': invoice.userId,
        'invoice_date': invoice.invoiceDate.toIso8601String(),
        'subtotal': invoice.subtotal,
        'discount_amount': invoice.discountAmount,
        'discount_percent': invoice.discountPercent,
        'tax_percent': invoice.taxPercent,
        'tax_amount': invoice.taxAmount,
        'total_amount': invoice.totalAmount,
        'payment_status': invoice.paymentStatus.toString().split('.').last,
        'notes': invoice.notes,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [invoice.id],
    );
  }

  // Insert invoice
  Future<int> insertInvoice(Invoice invoice) async {
    final db = await database;
    final invoiceId = await db.insert('invoices', {
      'invoice_number': invoice.invoiceNumber,
      'customer_id': invoice.customerId,
      'user_id': invoice.userId,
      'invoice_date': invoice.invoiceDate.toIso8601String(),
      'subtotal': invoice.subtotal,
      'discount_amount': invoice.discountAmount,
      'discount_percent': invoice.discountPercent,
      'tax_percent': invoice.taxPercent,
      'tax_amount': invoice.taxAmount,
      'total_amount': invoice.totalAmount,
      'payment_status': invoice.paymentStatus.toString().split('.').last,
      'notes': invoice.notes,
      'created_at': invoice.createdAt.toIso8601String(),
      'updated_at': invoice.updatedAt?.toIso8601String(),
    });

    // Insert invoice items
    for (final item in invoice.items) {
      await db.insert('invoice_items', {
        'invoice_id': invoiceId,
        'product_id': item.productId,
        'item_name': item.itemName,
        'item_type': item.itemType.toString().split('.').last,
        'purity': item.purity,
        'weight': item.weight,
        'current_rate': item.currentRate,
        'making_charges': item.makingCharges,
        'wastage_percent': item.wastagePercent,
        'stone_charges': item.stoneCharges,
        'item_total': item.itemTotal,
        'quantity': item.quantity,
      });
    }

    return invoiceId;
  }

  // Generate unique invoice number
  Future<String> generateInvoiceNumber() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT MAX(id) as max_id FROM invoices WHERE invoice_number LIKE ?',
      ['INV-%'],
    );
    
    int maxId = 0;
    if (result.isNotEmpty && result.first['max_id'] != null) {
      maxId = result.first['max_id'] as int;
    }
    
    // Format invoice number as INV-YYYYMMDD-### (e.g., INV-20230101-001)
    String dateStr = DateTime.now().toString().split(' ')[0].replaceAll('-', '');
    String invoiceNumber = 'INV-$dateStr-${(maxId + 1).toString().padLeft(3, '0')}';
    
    return invoiceNumber;
  }

  // Search customers
  Future<List<Customer>> searchCustomers(String query) async {
    final db = await database;
    final maps = await db.query(
      'customers',
      where: 'name LIKE ? OR phone LIKE ? OR email LIKE ?',
      whereArgs: ['%$query%', '%$query%', '%$query%'],
      orderBy: 'name',
    );

    return maps.map((map) => Customer.fromMap(map)).toList();
  }

  // Insert customer
  Future<int> insertCustomer(Customer customer) async {
    final db = await database;
    return await db.insert('customers', {
      'name': customer.name,
      'phone': customer.phone,
      'email': customer.email,
      'address': customer.address,
      'gstin': customer.gstin,
      'created_at': customer.createdAt.toIso8601String(),
      'updated_at': customer.updatedAt?.toIso8601String(),
    });
  }

  // Update product
  Future<int> updateProduct(Product product) async {
    final db = await database;
    return await db.update(
      'products',
      {
        'name': product.name,
        'type': product.type.toString().split('.').last,
        'purity': product.purity,
        'weight': product.weight,
        'making_charges': product.makingCharges,
        'wastage_percent': product.wastagePercent,
        'stone_charges': product.stoneCharges,
        'description': product.description,
        'stock_quantity': product.stockQuantity,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  // Delete product
  Future<int> deleteProduct(int id) async {
    final db = await database;
    return await db.delete(
      'products',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Insert product
  Future<int> insertProduct(Product product) async {
    final db = await database;
    return await db.insert('products', {
      'name': product.name,
      'type': product.type.toString().split('.').last,
      'purity': product.purity,
      'weight': product.weight,
      'making_charges': product.makingCharges,
      'wastage_percent': product.wastagePercent,
      'stone_charges': product.stoneCharges,
      'description': product.description,
      'stock_quantity': product.stockQuantity,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  // Get all products
  Future<List<Product>> getAllProducts() async {
    final db = await database;
    final maps = await db.query('products', orderBy: 'name');
    return maps.map((map) => Product.fromMap(map)).toList();
  }

  // Get products by type
  Future<List<Product>> getProductsByType(ProductType type) async {
    final db = await database;
    final maps = await db.query(
      'products',
      where: 'type = ?',
      whereArgs: [type.toString().split('.').last],
      orderBy: 'name',
    );
    return maps.map((map) => Product.fromMap(map)).toList();
  }

  // Get product by ID
  Future<Product?> getProductById(int id) async {
    final db = await database;
    final maps = await db.query(
      'products',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return Product.fromMap(maps.first);
    }
    return null;
  }

  // Get dashboard data
  Future<Map<String, dynamic>> getDashboardData() async {
    final db = await database;
    
    // Get today's date range
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay = DateTime(today.year, today.month, today.day, 23, 59, 59);
    
    // Get month's date range
    final startOfMonth = DateTime(today.year, today.month, 1);
    final endOfMonth = DateTime(today.year, today.month + 1, 0, 23, 59, 59);
    
    // Today's sales
    final todaySalesResult = await db.rawQuery(
      'SELECT SUM(total_amount) as total FROM invoices WHERE invoice_date BETWEEN ? AND ?',
      [startOfDay.toIso8601String(), endOfDay.toIso8601String()],
    );
    final todaySales = todaySalesResult.first['total'] as double? ?? 0.0;
    
    // Today's invoice count
    final todayInvoiceCountResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM invoices WHERE invoice_date BETWEEN ? AND ?',
      [startOfDay.toIso8601String(), endOfDay.toIso8601String()],
    );
    final todayInvoiceCount = todayInvoiceCountResult.first['count'] as int;
    
    // Month's sales
    final monthSalesResult = await db.rawQuery(
      'SELECT SUM(total_amount) as total FROM invoices WHERE invoice_date BETWEEN ? AND ?',
      [startOfMonth.toIso8601String(), endOfMonth.toIso8601String()],
    );
    final monthSales = monthSalesResult.first['total'] as double? ?? 0.0;
    
    // Month's invoice count
    final monthInvoiceCountResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM invoices WHERE invoice_date BETWEEN ? AND ?',
      [startOfMonth.toIso8601String(), endOfMonth.toIso8601String()],
    );
    final monthInvoiceCount = monthInvoiceCountResult.first['count'] as int;
    
    // Customer count
    final customerCountResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM customers',
    );
    final customerCount = customerCountResult.first['count'] as int;
    
    // Product count
    final productCountResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM products',
    );
    final productCount = productCountResult.first['count'] as int;
    
    // Pending invoice count
    final pendingInvoiceCountResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM invoices WHERE payment_status = ?',
      ['pending'],
    );
    final pendingInvoiceCount = pendingInvoiceCountResult.first['count'] as int;
    
    // Pending invoice amount
    final pendingInvoiceAmountResult = await db.rawQuery(
      'SELECT SUM(total_amount) as total FROM invoices WHERE payment_status = ?',
      ['pending'],
    );
    final pendingInvoiceAmount = pendingInvoiceAmountResult.first['total'] as double? ?? 0.0;
    
    return {
      'todaySales': todaySales,
      'todayInvoiceCount': todayInvoiceCount,
      'monthSales': monthSales,
      'monthInvoiceCount': monthInvoiceCount,
      'customerCount': customerCount,
      'productCount': productCount,
      'pendingInvoiceCount': pendingInvoiceCount,
      'pendingInvoiceAmount': pendingInvoiceAmount,
    };
  }

  // Get all customers
  Future<List<Customer>> getAllCustomers() async {
    final db = await database;
    final maps = await db.query('customers', orderBy: 'name');
    return maps.map((map) => Customer.fromMap(map)).toList();
  }

  // Update customer
  Future<int> updateCustomer(Customer customer) async {
    final db = await database;
    return await db.update(
      'customers',
      {
        'name': customer.name,
        'phone': customer.phone,
        'email': customer.email,
        'address': customer.address,
        'gstin': customer.gstin,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  // Delete customer
  Future<int> deleteCustomer(int id) async {
    final db = await database;
    return await db.delete(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
