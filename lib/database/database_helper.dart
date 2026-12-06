import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/models.dart';
import '../services/cloud_store.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static final Map<String, Future<Database>> _databases = {};

  DatabaseHelper._internal();

  factory DatabaseHelper() {
    return _instance;
  }

  Future<Database> get database async {
    if (!CloudStore.enabled) return legacyDatabase;
    // Local pawn access also checks live membership so paused shops cannot use it.
    await CloudStore.loadActor();
    CloudStore.requireAdmin();
    final actor = CloudStore.actor!;
    if (actor.legacyShop) return legacyDatabase;
    if (actor.shopId == null) throw StateError('Shop account required');
    return _openLocalDatabase('jewelry_shop_${actor.shopId}.db');
  }

  Future<Database> get legacyDatabase {
    if (CloudStore.enabled) {
      CloudStore.requireAdmin();
      if (CloudStore.actor?.legacyShop != true) {
        throw StateError('Old phone data belongs to the original shop');
      }
    }
    return _openLocalDatabase('jewelry_shop.db');
  }

  Future<Database> _openLocalDatabase(String filename) =>
      _databases.putIfAbsent(filename, () => _initDatabase(filename));

  Future<Database> _initDatabase(String filename) async {
    String path = join(await getDatabasesPath(), filename);
    return await openDatabase(
      path,
      version: 6, // Updated version to 6 for pawn broker feature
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
          [
            'Sri Bhargav Rama Jewellers',
            '9014296309',
            'info@sribhargavaramajewellers.com',
          ], // Updated details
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

    if (oldVersion < 6) {
      // Add pawn broker tables
      await _createPawnTables(db);
    }
  }

  Future<void> _createPawnTables(Database db) async {
    // Pawn customers table
    await db.execute('''
      CREATE TABLE pawn_customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        fullName TEXT NOT NULL,
        mobileNumber TEXT NOT NULL,
        address TEXT NOT NULL,
        governmentIdType TEXT,
        governmentIdNumber TEXT,
        customerPhotoPath TEXT,
        notes TEXT,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');

    // Pawn tickets table
    await db.execute('''
      CREATE TABLE pawn_tickets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pawnTicketNumber TEXT UNIQUE NOT NULL,
        customerId INTEGER NOT NULL,
        pawnDate INTEGER NOT NULL,
        itemType TEXT NOT NULL,
        itemName TEXT NOT NULL,
        grossWeight REAL NOT NULL,
        stoneWeight REAL NOT NULL,
        netWeight REAL NOT NULL,
        purity REAL NOT NULL,
        quantity INTEGER NOT NULL,
        goldRateOnPawnDate REAL NOT NULL,
        loanAmountGiven REAL NOT NULL,
        interestType TEXT NOT NULL,
        interestPercentage REAL NOT NULL,
        loanDuration INTEGER NOT NULL,
        dueDate INTEGER NOT NULL,
        pawnItemPhotoPath TEXT,
        customerSignaturePath TEXT,
        notes TEXT,
        status TEXT NOT NULL,
        totalPrincipalOutstanding REAL NOT NULL,
        totalInterestOutstanding REAL NOT NULL,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL,
        FOREIGN KEY (customerId) REFERENCES pawn_customers (id)
      )
    ''');

    // Pawn repayments table
    await db.execute('''
      CREATE TABLE pawn_repayments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pawnTicketId INTEGER NOT NULL,
        principalAmount REAL NOT NULL,
        interestAmount REAL NOT NULL,
        totalAmount REAL NOT NULL,
        paymentMode TEXT NOT NULL,
        notes TEXT,
        repaymentDate INTEGER NOT NULL,
        receiptNumber TEXT,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL,
        FOREIGN KEY (pawnTicketId) REFERENCES pawn_tickets (id)
      )
    ''');

    // Pawn renewals table
    await db.execute('''
      CREATE TABLE pawn_renewals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pawnTicketId INTEGER NOT NULL,
        interestPaid REAL NOT NULL,
        newLoanDuration INTEGER NOT NULL,
        newDueDate INTEGER NOT NULL,
        newInterestPercentage REAL NOT NULL,
        notes TEXT,
        renewalDate INTEGER NOT NULL,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL,
        FOREIGN KEY (pawnTicketId) REFERENCES pawn_tickets (id)
      )
    ''');

    // Pawn closures table
    await db.execute('''
      CREATE TABLE pawn_closures (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pawnTicketId INTEGER NOT NULL,
        finalInterestAmount REAL NOT NULL,
        finalPrincipalAmount REAL NOT NULL,
        totalAmountPaid REAL NOT NULL,
        customerSignaturePath TEXT,
        notes TEXT,
        closureDate INTEGER NOT NULL,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL,
        FOREIGN KEY (pawnTicketId) REFERENCES pawn_tickets (id)
      )
    ''');

    // Create indexes for pawn tables
    await db.execute(
      'CREATE INDEX idx_pawn_customers_mobile ON pawn_customers (mobileNumber)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_customers_name ON pawn_customers (fullName)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_tickets_customer_id ON pawn_tickets (customerId)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_tickets_ticket_number ON pawn_tickets (pawnTicketNumber)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_tickets_due_date ON pawn_tickets (dueDate)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_tickets_status ON pawn_tickets (status)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_repayments_ticket_id ON pawn_repayments (pawnTicketId)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_repayments_date ON pawn_repayments (repaymentDate)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_renewals_ticket_id ON pawn_renewals (pawnTicketId)',
    );
    await db.execute(
      'CREATE INDEX idx_pawn_closures_ticket_id ON pawn_closures (pawnTicketId)',
    );
  }

  // Inventory item operations
  Future<int> insertInventoryItem(Map<String, dynamic> item) async {
    if (CloudStore.enabled) return CloudStore.addItem(item);
    final db = await database;
    return await db.insert('inventory_items', item);
  }

  Future<List<Map<String, dynamic>>> getAllInventoryItems() async {
    if (CloudStore.enabled) return CloudStore.inventory();
    final db = await database;
    return await db.query('inventory_items', orderBy: 'created_at DESC');
  }

  Future<Map<String, dynamic>?> getInventoryItemByUid(String uid) async {
    if (CloudStore.enabled) return CloudStore.item('uid', uid);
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
    if (CloudStore.enabled) return CloudStore.item('sku', sku);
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
    if (CloudStore.enabled) {
      return CloudStore.rows(
        'jm_inventory',
        field: 'category',
        equals: category,
      );
    }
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
    if (CloudStore.enabled) {
      return CloudStore.rows(
        'jm_inventory',
        field: 'material',
        equals: material,
      );
    }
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
    if (CloudStore.enabled) {
      return CloudStore.rows('jm_inventory', field: 'status', equals: status);
    }
    final db = await database;
    return await db.query(
      'inventory_items',
      where: 'status = ?',
      whereArgs: [status],
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> searchInventoryItems(String query) async {
    if (CloudStore.enabled) {
      final search = query.toLowerCase();
      return (await CloudStore.inventory())
          .where(
            (i) => [
              'sku',
              'category',
              'location',
            ].any((key) => (i[key] as String).toLowerCase().contains(search)),
          )
          .toList();
    }
    final db = await database;
    return await db.query(
      'inventory_items',
      where: 'sku LIKE ? OR category LIKE ? OR location LIKE ?',
      whereArgs: ['%$query%', '%$query%', '%$query%'],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> updateInventoryItem(String uid, Map<String, dynamic> item) async {
    if (CloudStore.enabled) return CloudStore.updateItem(uid, item);
    final db = await database;
    return await db.update(
      'inventory_items',
      item,
      where: 'uid = ?',
      whereArgs: [uid],
    );
  }

  Future<int> deleteInventoryItem(String uid) async {
    if (CloudStore.enabled) return CloudStore.deleteItem(uid);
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
    if (CloudStore.enabled) return CloudStore.logTransaction(transaction);
    final db = await database;
    return await db.insert('inventory_transactions', transaction);
  }

  Future<List<Map<String, dynamic>>> getTransactionsByItemUid(
    String itemUid,
  ) async {
    if (CloudStore.enabled) {
      return CloudStore.rows(
        'jm_inventory_transactions',
        field: 'item_uid',
        equals: itemUid,
      );
    }
    final db = await database;
    return await db.query(
      'inventory_transactions',
      where: 'item_uid = ?',
      whereArgs: [itemUid],
      orderBy: 'timestamp DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllInventoryTransactions() async {
    if (CloudStore.enabled) return CloudStore.rows('jm_inventory_transactions');
    final db = await database;
    return await db.query('inventory_transactions', orderBy: 'timestamp DESC');
  }

  Future<List<Map<String, dynamic>>> getTransactionsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    if (CloudStore.enabled) {
      return (await getAllInventoryTransactions())
          .where(
            (t) =>
                (t['timestamp'] as int) >= startDate.millisecondsSinceEpoch &&
                (t['timestamp'] as int) <= endDate.millisecondsSinceEpoch,
          )
          .toList();
    }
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
    if (CloudStore.enabled) {
      return await CloudStore.client.rpc(
            'jm_next_sku',
            params: {'p_material': material, 'p_category': category},
          )
          as String;
    }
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
    if (CloudStore.enabled) return CloudStore.inventoryStats();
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
    if (CloudStore.enabled) {
      final items = await CloudStore.inventory();
      final transactions = await getTransactionsByDateRange(startDate, endDate);
      final sold = transactions
          .where((t) => t['action'] == 'sold')
          .map((t) => t['item_uid'])
          .toSet();
      final soldItems = items.where((i) => sold.contains(i['uid']));
      return {
        'soldCount': sold.length,
        'soldWeight': soldItems.fold(
          0.0,
          (s, i) => s + (i['net_weight'] as num).toDouble(),
        ),
        'soldMakingCharges': soldItems.fold(
          0.0,
          (s, i) => s + (i['making_charge'] as num).toDouble(),
        ),
        'addedCount': items
            .where(
              (i) =>
                  (i['created_at'] as int) >=
                      startDate.millisecondsSinceEpoch &&
                  (i['created_at'] as int) <= endDate.millisecondsSinceEpoch,
            )
            .length,
      };
    }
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
    if (CloudStore.enabled) {
      final sold = (await getAllInventoryTransactions())
          .where((t) => t['action'] == 'sold')
          .map((t) => t['item_uid'])
          .toSet();
      final groups = <String, Map<String, dynamic>>{};
      for (final item in await CloudStore.inventory()) {
        if (!sold.contains(item['uid'])) continue;
        final group = groups.putIfAbsent(
          item['category'] as String,
          () => {'category': item['category'], 'count': 0, 'total_weight': 0.0},
        );
        group['count'] = (group['count'] as int) + 1;
        group['total_weight'] =
            (group['total_weight'] as num) + (item['net_weight'] as num);
      }
      return (groups.values.toList()
            ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int)))
          .take(limit)
          .toList();
    }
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
    if (CloudStore.enabled) {
      return CloudStore.client
          .from('jm_customers')
          .select()
          .eq('id', id)
          .maybeSingle();
    }
    final db = await database;
    final maps = await db.query('customers', where: 'id = ?', whereArgs: [id]);

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  // Get customer by ID as Customer object
  Future<Customer?> getCustomerByIdAsCustomer(int id) async {
    if (CloudStore.enabled) {
      final row = await getCustomerById(id);
      return row == null ? null : Customer.fromMap(row);
    }
    final db = await database;
    final maps = await db.query('customers', where: 'id = ?', whereArgs: [id]);

    if (maps.isNotEmpty) {
      return Customer.fromMap(maps.first);
    }
    return null;
  }

  // Get shop settings
  Future<Map<String, dynamic>?> getShopSettings() async {
    if (CloudStore.enabled) return CloudStore.settings();
    final db = await database;
    final maps = await db.query('shop_settings', limit: 1);

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  // Get shop settings as ShopSettings object
  Future<ShopSettings?> getShopSettingsAsObject() async {
    if (CloudStore.enabled) {
      return ShopSettings.fromMap(await CloudStore.settings());
    }
    final db = await database;
    final maps = await db.query('shop_settings', limit: 1);

    if (maps.isNotEmpty) {
      return ShopSettings.fromMap(maps.first);
    }
    return null;
  }

  // Update shop settings
  Future<int> updateShopSettings(Map<String, dynamic> settings) async {
    if (CloudStore.enabled) return CloudStore.updateSettings(settings);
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
    if (CloudStore.enabled) return CloudStore.invoices();
    final db = await database;
    final invoiceMaps = await db.query(
      'invoices',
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

  // Get all invoices as Invoice objects
  Future<List<Invoice>> getAllInvoicesAsInvoiceObjects() async {
    if (CloudStore.enabled) {
      return (await CloudStore.invoices())
          .map(CloudStore.invoiceFromMap)
          .toList();
    }
    final db = await database;
    final invoiceMaps = await db.query(
      'invoices',
      orderBy: 'invoice_date DESC',
    );

    List<Invoice> invoices = [];
    for (final invoiceMap in invoiceMaps) {
      final items = await getInvoiceItems(invoiceMap['id'] as int);
      final invoiceItems = items
          .map((item) => InvoiceItem.fromMap(item))
          .toList();
      final invoice = Invoice.fromMap(invoiceMap, invoiceItems);
      invoices.add(invoice);
    }

    return invoices;
  }

  // Get invoice items by invoice ID
  Future<List<Map<String, dynamic>>> getInvoiceItems(int invoiceId) async {
    if (CloudStore.enabled) {
      return CloudStore.rows(
        'jm_invoice_items',
        field: 'invoice_id',
        equals: invoiceId,
      );
    }
    final db = await database;
    final maps = await db.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
    );
    return maps;
  }

  // Get invoices by customer ID
  Future<List<Map<String, dynamic>>> getInvoicesByCustomer(
    int customerId,
  ) async {
    if (CloudStore.enabled) {
      return (await CloudStore.invoices())
          .where((i) => i['customer_id'] == customerId)
          .toList();
    }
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
  Future<List<Invoice>> getInvoicesByCustomerAsInvoiceObjects(
    int customerId,
  ) async {
    if (CloudStore.enabled) {
      return (await getInvoicesByCustomer(
        customerId,
      )).map(CloudStore.invoiceFromMap).toList();
    }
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
      final invoiceItems = items
          .map((item) => InvoiceItem.fromMap(item))
          .toList();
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
    if (CloudStore.enabled) {
      return (await CloudStore.invoices()).where((i) {
        final date = DateTime.parse(i['invoice_date'] as String);
        return !date.isBefore(startDate) && !date.isAfter(endDate);
      }).toList();
    }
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
    if (CloudStore.enabled) {
      return (await getInvoicesByDateRange(
        startDate,
        endDate,
      )).map(CloudStore.invoiceFromMap).toList();
    }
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
      final invoiceItems = items
          .map((item) => InvoiceItem.fromMap(item))
          .toList();
      final invoice = Invoice.fromMap(invoiceMap, invoiceItems);
      invoices.add(invoice);
    }

    return invoices;
  }

  // Update invoice
  Future<int> updateInvoice(Invoice invoice) async {
    if (CloudStore.enabled) return CloudStore.updatePayment(invoice);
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
    if (CloudStore.enabled) {
      throw StateError('Use the shared bill transaction to save invoices.');
    }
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
    if (CloudStore.enabled) return 'Assigned when saved';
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
    String dateStr = DateTime.now()
        .toString()
        .split(' ')[0]
        .replaceAll('-', '');
    String invoiceNumber =
        'INV-$dateStr-${(maxId + 1).toString().padLeft(3, '0')}';

    return invoiceNumber;
  }

  // Search customers
  Future<List<Customer>> searchCustomers(String query) async {
    if (CloudStore.enabled) {
      final value = query.toLowerCase();
      return (await getAllCustomers())
          .where(
            (c) =>
                c.name.toLowerCase().contains(value) ||
                c.phone.contains(value) ||
                (c.email?.toLowerCase().contains(value) ?? false),
          )
          .toList();
    }
    final db = await database;
    final maps = await db.query(
      'customers',
      where: 'name LIKE ? OR phone LIKE ? OR email LIKE ?',
      whereArgs: ['%$query%', '%$query%', '%$query%'],
      orderBy: 'name',
    );

    return maps.map((map) => Customer.fromMap(map)).toList();
  }

  // Find a customer by their complete phone number, not a partial search match.
  Future<Customer?> getCustomerByPhone(String phone) async {
    if (CloudStore.enabled) {
      final rows = await CloudStore.rows(
        'jm_customers',
        field: 'phone',
        equals: phone.trim(),
      );
      return rows.isEmpty ? null : Customer.fromMap(rows.first);
    }
    final db = await database;
    final maps = await db.query(
      'customers',
      where: 'TRIM(phone) = ?',
      whereArgs: [phone.trim()],
      orderBy: 'id',
      limit: 1,
    );
    return maps.isEmpty ? null : Customer.fromMap(maps.first);
  }

  // Insert customer
  Future<int> insertCustomer(Customer customer) async {
    if (CloudStore.enabled) {
      CloudStore.requireAdmin();
      final data = customer.toMap()..remove('id');
      final row = await CloudStore.client
          .from('jm_customers')
          .insert(data)
          .select('id')
          .single();
      return row['id'] as int;
    }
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
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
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
    final maps = await db.query('products', where: 'id = ?', whereArgs: [id]);
    if (maps.isNotEmpty) {
      return Product.fromMap(maps.first);
    }
    return null;
  }

  // Get dashboard data
  Future<Map<String, dynamic>> getDashboardData() async {
    if (CloudStore.enabled) return CloudStore.dashboard();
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
    final pendingInvoiceAmount =
        pendingInvoiceAmountResult.first['total'] as double? ?? 0.0;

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
    if (CloudStore.enabled) {
      return (await CloudStore.rows(
        'jm_customers',
      )).map(Customer.fromMap).toList();
    }
    final db = await database;
    final maps = await db.query('customers', orderBy: 'name');
    return maps.map((map) => Customer.fromMap(map)).toList();
  }

  // Update customer
  Future<int> updateCustomer(Customer customer) async {
    if (CloudStore.enabled) {
      CloudStore.requireAdmin();
      await CloudStore.client
          .from('jm_customers')
          .update(customer.toMap())
          .eq('id', customer.id!);
      return 1;
    }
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
    if (CloudStore.enabled) {
      CloudStore.requireAdmin();
      await CloudStore.client.from('jm_customers').delete().eq('id', id);
      return 1;
    }
    final db = await database;
    return await db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  // Pawn Customer Operations
  Future<int> insertPawnCustomer(PawnCustomer customer) async {
    final db = await database;
    return await db.insert('pawn_customers', customer.toMap());
  }

  Future<List<Map<String, dynamic>>> getAllPawnCustomers() async {
    final db = await database;
    return await db.query('pawn_customers', orderBy: 'fullName');
  }

  Future<Map<String, dynamic>?> getPawnCustomerById(int id) async {
    final db = await database;
    final maps = await db.query(
      'pawn_customers',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<Map<String, dynamic>?> getPawnCustomerByMobile(String mobile) async {
    final db = await database;
    final maps = await db.query(
      'pawn_customers',
      where: 'mobileNumber = ?',
      whereArgs: [mobile],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> searchPawnCustomers(String query) async {
    final db = await database;
    return await db.query(
      'pawn_customers',
      where: 'fullName LIKE ? OR mobileNumber LIKE ?',
      whereArgs: ['%$query%', '%$query%'],
      orderBy: 'fullName',
    );
  }

  Future<int> updatePawnCustomer(PawnCustomer customer) async {
    final db = await database;
    return await db.update(
      'pawn_customers',
      customer.toMap(),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  Future<int> deletePawnCustomer(int id) async {
    final db = await database;
    return await db.delete('pawn_customers', where: 'id = ?', whereArgs: [id]);
  }

  // Pawn Ticket Operations
  Future<int> insertPawnTicket(PawnTicket ticket) async {
    final db = await database;
    return await db.insert('pawn_tickets', ticket.toMap());
  }

  Future<List<Map<String, dynamic>>> getAllPawnTickets() async {
    final db = await database;
    return await db.query('pawn_tickets', orderBy: 'pawnDate DESC');
  }

  Future<List<Map<String, dynamic>>> getPawnTicketsByStatus(
    PawnStatus status,
  ) async {
    final db = await database;
    return await db.query(
      'pawn_tickets',
      where: 'status = ?',
      whereArgs: [status.toString()],
      orderBy: 'pawnDate DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getPawnTicketsByCustomerId(
    int customerId,
  ) async {
    final db = await database;
    return await db.query(
      'pawn_tickets',
      where: 'customerId = ?',
      whereArgs: [customerId],
      orderBy: 'pawnDate DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getOverduePawnTickets() async {
    final db = await database;
    return await db.query(
      'pawn_tickets',
      where: 'status = ? OR (status = ? AND dueDate < ?)',
      whereArgs: ['overdue', 'active', DateTime.now().millisecondsSinceEpoch],
      orderBy: 'dueDate ASC',
    );
  }

  Future<Map<String, dynamic>?> getPawnTicketById(int id) async {
    final db = await database;
    final maps = await db.query(
      'pawn_tickets',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<Map<String, dynamic>?> getPawnTicketByNumber(
    String ticketNumber,
  ) async {
    final db = await database;
    final maps = await db.query(
      'pawn_tickets',
      where: 'pawnTicketNumber = ?',
      whereArgs: [ticketNumber],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<int> updatePawnTicket(PawnTicket ticket) async {
    final db = await database;
    return await db.update(
      'pawn_tickets',
      ticket.toMap(),
      where: 'id = ?',
      whereArgs: [ticket.id],
    );
  }

  Future<int> updatePawnTicketStatus(int id, PawnStatus status) async {
    final db = await database;
    return await db.update(
      'pawn_tickets',
      {
        'status': status.toString(),
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deletePawnTicket(int id) async {
    final db = await database;
    return await db.delete('pawn_tickets', where: 'id = ?', whereArgs: [id]);
  }

  // Pawn Repayment Operations
  Future<int> insertPawnRepayment(PawnRepayment repayment) async {
    final db = await database;
    return await db.insert('pawn_repayments', repayment.toMap());
  }

  Future<List<Map<String, dynamic>>> getPawnRepaymentsByTicketId(
    int ticketId,
  ) async {
    final db = await database;
    return await db.query(
      'pawn_repayments',
      where: 'pawnTicketId = ?',
      whereArgs: [ticketId],
      orderBy: 'repaymentDate DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllPawnRepayments() async {
    final db = await database;
    return await db.query('pawn_repayments', orderBy: 'repaymentDate DESC');
  }

  Future<double> getTotalRepaymentAmountByTicketId(int ticketId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(totalAmount) as total FROM pawn_repayments WHERE pawnTicketId = ?',
      [ticketId],
    );
    return (result.first['total'] as double?) ?? 0.0;
  }

  Future<double> getTotalInterestRepaymentByTicketId(int ticketId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(interestAmount) as total FROM pawn_repayments WHERE pawnTicketId = ?',
      [ticketId],
    );
    return (result.first['total'] as double?) ?? 0.0;
  }

  Future<double> getTotalPrincipalRepaymentByTicketId(int ticketId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(principalAmount) as total FROM pawn_repayments WHERE pawnTicketId = ?',
      [ticketId],
    );
    return (result.first['total'] as double?) ?? 0.0;
  }

  // Pawn Renewal Operations
  Future<int> insertPawnRenewal(PawnRenewal renewal) async {
    final db = await database;
    return await db.insert('pawn_renewals', renewal.toMap());
  }

  Future<List<Map<String, dynamic>>> getPawnRenewalsByTicketId(
    int ticketId,
  ) async {
    final db = await database;
    return await db.query(
      'pawn_renewals',
      where: 'pawnTicketId = ?',
      whereArgs: [ticketId],
      orderBy: 'renewalDate DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllPawnRenewals() async {
    final db = await database;
    return await db.query('pawn_renewals', orderBy: 'renewalDate DESC');
  }

  // Pawn Closure Operations
  Future<int> insertPawnClosure(PawnClosure closure) async {
    final db = await database;
    return await db.insert('pawn_closures', closure.toMap());
  }

  Future<Map<String, dynamic>?> getPawnClosureByTicketId(int ticketId) async {
    final db = await database;
    final maps = await db.query(
      'pawn_closures',
      where: 'pawnTicketId = ?',
      whereArgs: [ticketId],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getAllPawnClosures() async {
    final db = await database;
    return await db.query('pawn_closures', orderBy: 'closureDate DESC');
  }

  // Pawn Dashboard Statistics
  Future<Map<String, dynamic>> getPawnDashboardData() async {
    final db = await database;

    // Get all tickets to calculate accurate statistics
    final allTicketsResult = await db.query(
      'pawn_tickets',
      orderBy: 'pawnDate DESC',
    );

    int activeLoans = 0;
    int overdueLoans = 0;
    int loansNearingDue = 0;
    double totalPrincipalOutstanding = 0.0;
    double totalInterestOutstanding = 0.0;

    final now = DateTime.now();
    final nextWeek = now.add(Duration(days: 7));

    for (final ticketMap in allTicketsResult) {
      final ticket = PawnTicket.fromMap(ticketMap);

      // Skip closed tickets
      if (ticket.status == PawnStatus.closed ||
          ticket.status == PawnStatus.auctionEligible) {
        continue;
      }

      // Determine actual status based on due date
      bool isOverdue = now.isAfter(ticket.dueDate);
      bool isNearingDue =
          !isOverdue &&
          now.isBefore(ticket.dueDate) &&
          ticket.dueDate.isBefore(nextWeek);

      if (isOverdue) {
        overdueLoans++;
      } else {
        activeLoans++; // Still active (not yet due)
      }

      if (isNearingDue) {
        loansNearingDue++;
      }

      // Calculate principal for active tickets (not overdue)
      if (!isOverdue) {
        totalPrincipalOutstanding += ticket.loanAmountGiven;
      }

      // Calculate interest for all active/overdue tickets
      final days = now.difference(ticket.pawnDate).inDays;

      if (days > 0) {
        double interest = 0.0;
        switch (ticket.interestType) {
          case InterestType.daily:
            // Simple interest: (Principal × Rate × Time) / 100
            // For daily rate: (Principal × (rate/365) × days) / 100
            interest =
                (ticket.loanAmountGiven *
                    (ticket.interestPercentage / 365) *
                    days) /
                100;
            break;
          case InterestType.monthly:
            // Monthly interest: Principal × (rate/100) × months
            final months = days / 30;
            interest =
                ticket.loanAmountGiven *
                (ticket.interestPercentage / 100) *
                months;
            break;
          case InterestType.flat:
            // Flat interest is calculated once regardless of duration
            interest =
                ticket.loanAmountGiven * (ticket.interestPercentage / 100);
            break;
        }

        // Add penal interest if overdue
        if (isOverdue) {
          final overdueDays = now.difference(ticket.dueDate).inDays;
          if (overdueDays > 0) {
            // Penal interest at 1.5x the original rate
            final penalRate = ticket.interestPercentage * 1.5;
            final penalInterest =
                (ticket.loanAmountGiven * (penalRate / 365) * overdueDays) /
                100;
            interest += penalInterest;
          }
        }

        totalInterestOutstanding += interest;
      }
    }

    // Total customers
    final totalCustomersResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM pawn_customers',
    );

    return {
      'activeLoans': activeLoans,
      'overdueLoans': overdueLoans,
      'totalPrincipalOutstanding': totalPrincipalOutstanding,
      'totalInterestOutstanding': totalInterestOutstanding,
      'loansNearingDue': loansNearingDue,
      'totalCustomers': totalCustomersResult.first['count'] ?? 0,
    };
  }

  // Pawn Reports
  Future<List<Map<String, dynamic>>> getPawnTicketsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    return await db.query(
      'pawn_tickets',
      where: 'pawnDate BETWEEN ? AND ?',
      whereArgs: [
        startDate.millisecondsSinceEpoch,
        endDate.millisecondsSinceEpoch,
      ],
      orderBy: 'pawnDate DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getPawnRepaymentsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    return await db.query(
      'pawn_repayments',
      where: 'repaymentDate BETWEEN ? AND ?',
      whereArgs: [
        startDate.millisecondsSinceEpoch,
        endDate.millisecondsSinceEpoch,
      ],
      orderBy: 'repaymentDate DESC',
    );
  }

  // Search pawn tickets by query
  Future<List<Map<String, dynamic>>> searchPawnTickets(String query) async {
    final db = await database;
    return await db.query(
      'pawn_tickets',
      where: 'pawnTicketNumber LIKE ? OR itemName LIKE ?',
      whereArgs: ['%$query%', '%$query%'],
      orderBy: 'pawnDate DESC',
    );
  }

  // User operations
  Future<User?> getUserByUsername(String username) async {
    final db = await database;
    final maps = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [username],
    );

    if (maps.isNotEmpty) {
      return User.fromMap(maps.first);
    }
    return null;
  }

  Future<int> insertUser(User user) async {
    final db = await database;
    return await db.insert('users', user.toMap());
  }

  Future<List<User>> getAllUsers() async {
    final db = await database;
    final maps = await db.query('users', orderBy: 'username ASC');
    return maps.map((map) => User.fromMap(map)).toList();
  }

  Future<int> updateUser(User user) async {
    final db = await database;
    return await db.update(
      'users',
      user.toMap(),
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  Future<int> deleteUser(int userId) async {
    final db = await database;
    return await db.delete('users', where: 'id = ?', whereArgs: [userId]);
  }
}
