import 'package:sqlite3/sqlite3.dart';

class BarDatabase {
  BarDatabase(String path) : _db = sqlite3.open(path) {
    _configure();
  }

  final Database _db;

  void _configure() {
    _db.execute('PRAGMA foreign_keys = ON');
    _db.execute('PRAGMA journal_mode = WAL');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS groups (
        id TEXT PRIMARY KEY,
        display_number INTEGER NOT NULL UNIQUE,
        name TEXT,
        people_count INTEGER CHECK (people_count IS NULL OR people_count >= 1),
        status TEXT NOT NULL CHECK (status IN ('active', 'closed')),
        created_at TEXT NOT NULL,
        closed_at TEXT
      )
    ''');
    final groupColumns = _db
        .select('PRAGMA table_info(groups)')
        .map((row) => row['name'])
        .toSet();
    if (!groupColumns.contains('daily_number')) {
      _db.execute('ALTER TABLE groups ADD COLUMN daily_number INTEGER');
      _db.execute(
        'UPDATE groups SET daily_number = display_number WHERE daily_number IS NULL',
      );
    }
    _db.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        sale_price INTEGER NOT NULL CHECK (sale_price >= 0),
        purchase_price INTEGER NOT NULL DEFAULT 0,
        image_data TEXT,
        stock_unit TEXT NOT NULL,
        stock_quantity INTEGER NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
        low_stock_threshold INTEGER NOT NULL DEFAULT 0 CHECK (low_stock_threshold >= 0),
        is_available INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    final productColumns = _db
        .select('PRAGMA table_info(products)')
        .map((row) => row['name'])
        .toSet();
    if (!productColumns.contains('purchase_price')) {
      _db.execute(
        'ALTER TABLE products ADD COLUMN purchase_price INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!productColumns.contains('image_data')) {
      _db.execute('ALTER TABLE products ADD COLUMN image_data TEXT');
    }
    if (!productColumns.contains('is_deleted')) {
      _db.execute(
        'ALTER TABLE products ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
      );
    }
    _db.execute('''
      CREATE TABLE IF NOT EXISTS orders (
        id TEXT PRIMARY KEY,
        group_id TEXT NOT NULL REFERENCES groups(id),
        status TEXT NOT NULL CHECK (status IN ('validated', 'cancelled')),
        total_amount INTEGER NOT NULL CHECK (total_amount >= 0),
        payment_method TEXT NOT NULL DEFAULT 'cash',
        created_at TEXT NOT NULL,
        validated_at TEXT NOT NULL,
        cancelled_at TEXT,
        cancellation_reason TEXT
      )
    ''');
    final orderColumns = _db
        .select('PRAGMA table_info(orders)')
        .map((row) => row['name'])
        .toSet();
    if (!orderColumns.contains('payment_method')) {
      _db.execute(
        "ALTER TABLE orders ADD COLUMN payment_method TEXT NOT NULL DEFAULT 'cash'",
      );
    }
    _db.execute('''
      CREATE TABLE IF NOT EXISTS order_items (
        id TEXT PRIMARY KEY,
        order_id TEXT NOT NULL REFERENCES orders(id),
        product_id TEXT NOT NULL REFERENCES products(id),
        product_name_snapshot TEXT NOT NULL,
        quantity INTEGER NOT NULL CHECK (quantity > 0),
        unit_price_snapshot INTEGER NOT NULL CHECK (unit_price_snapshot >= 0),
        line_total INTEGER NOT NULL CHECK (line_total >= 0)
      )
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS inventory_movements (
        id TEXT PRIMARY KEY,
        product_id TEXT NOT NULL REFERENCES products(id),
        movement_type TEXT NOT NULL,
        quantity_delta INTEGER NOT NULL,
        quantity_after INTEGER NOT NULL CHECK (quantity_after >= 0),
        order_id TEXT REFERENCES orders(id),
        reason TEXT,
        created_at TEXT NOT NULL,
        source TEXT NOT NULL
      )
    ''');
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_groups_status ON groups(status)',
    );
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_orders_group ON orders(group_id)',
    );
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_movements_product ON inventory_movements(product_id)',
    );
  }

  Database get raw => _db;

  void close() => _db.close();
}
