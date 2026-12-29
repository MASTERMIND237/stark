import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'models.dart';

class BarService {
  BarService(this.database, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final BarDatabase database;
  final Uuid _uuid;

  Database get _db => database.raw;

  static const _defaultSettings = <String, Object?>{
    'barName': '',
    'barAddress': '',
    'barPhone': '',
    'criticalStockThreshold': 5,
    'backupFrequency': 'never',
    'themeMode': 'light',
    'fontScale': 1.0,
    'lastAutomaticBackupAt': '',
  };

  Map<String, Object?> settings() {
    final stored = {
      for (final row in _db.select('SELECT key, value FROM app_settings'))
        row['key'] as String: row['value'] as String,
    };
    final result = Map<String, Object?>.from(_defaultSettings);
    for (final key in result.keys.toList()) {
      final value = stored[key];
      if (value == null) continue;
      result[key] = switch (key) {
        'criticalStockThreshold' => int.tryParse(value) ?? 5,
        'fontScale' => double.tryParse(value) ?? 1.0,
        _ => value,
      };
    }
    return result;
  }

  Map<String, Object?> updateSettings(Map<String, dynamic> input) {
    final current = settings();
    final barName = (input['barName'] as String? ?? '${current['barName']}')
        .trim();
    final address =
        (input['barAddress'] as String? ?? '${current['barAddress']}').trim();
    final phone = (input['barPhone'] as String? ?? '${current['barPhone']}')
        .trim();
    final threshold =
        input['criticalStockThreshold'] as int? ??
        current['criticalStockThreshold'] as int;
    final frequency =
        input['backupFrequency'] as String? ??
        current['backupFrequency'] as String;
    final themeMode =
        input['themeMode'] as String? ?? current['themeMode'] as String;
    final fontScale =
        (input['fontScale'] as num?)?.toDouble() ??
        current['fontScale'] as double;

    if (barName.length > 120 || address.length > 240 || phone.length > 40) {
      throw const BackendException('Un champ d’identité est trop long.');
    }
    if (threshold < 0 || threshold > 100000) {
      throw const BackendException(
        'Le seuil de stock doit être entre 0 et 100 000.',
      );
    }
    if (!const {'never', 'daily', 'weekly'}.contains(frequency)) {
      throw const BackendException('Fréquence de sauvegarde invalide.');
    }
    if (!const {'light', 'dark'}.contains(themeMode)) {
      throw const BackendException('Thème invalide.');
    }
    if (fontScale < 0.9 || fontScale > 1.3) {
      throw const BackendException(
        'La taille de police doit être entre 90 % et 130 %.',
      );
    }

    final values = <String, Object>{
      'barName': barName,
      'barAddress': address,
      'barPhone': phone,
      'criticalStockThreshold': threshold,
      'backupFrequency': frequency,
      'themeMode': themeMode,
      'fontScale': fontScale,
    };
    _db.execute('BEGIN IMMEDIATE');
    try {
      for (final entry in values.entries) {
        _db.execute(
          'INSERT INTO app_settings (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',
          [entry.key, '${entry.value}'],
        );
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
    return settings();
  }

  void markAutomaticBackup(DateTime at) {
    _db.execute(
      "INSERT INTO app_settings (key, value) VALUES ('lastAutomaticBackupAt', ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
      [at.toUtc().toIso8601String()],
    );
  }

  static const _backupTables = [
    'app_settings',
    'groups',
    'products',
    'orders',
    'order_items',
    'inventory_movements',
  ];

  Map<String, Object?> createBackup() => {
    'format': 'stark-backup',
    'version': 1,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'tables': {
      for (final table in _backupTables)
        table: _db
            .select('SELECT * FROM $table')
            .map((row) => Map<String, Object?>.from(row))
            .toList(),
    },
  };

  Map<String, Object?> restoreBackup(Map<String, dynamic> backup) {
    if (backup['format'] != 'stark-backup' || backup['version'] != 1) {
      throw const BackendException(
        'Ce fichier n’est pas une sauvegarde Stark reconnue.',
      );
    }
    final rawTables = backup['tables'];
    if (rawTables is! Map) {
      throw const BackendException('La sauvegarde ne contient pas les tables.');
    }
    final tables = <String, List<Map<String, dynamic>>>{};
    for (final table in _backupTables) {
      final rows = rawTables[table];
      if (rows is! List || rows.any((row) => row is! Map)) {
        throw BackendException('Données invalides pour la table $table.');
      }
      tables[table] = rows
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    }

    const restoreOrder = [
      'app_settings',
      'groups',
      'products',
      'orders',
      'order_items',
      'inventory_movements',
    ];
    const deleteOrder = [
      'inventory_movements',
      'order_items',
      'orders',
      'groups',
      'products',
      'app_settings',
    ];
    _db.execute('BEGIN IMMEDIATE');
    try {
      for (final table in deleteOrder) {
        _db.execute('DELETE FROM $table');
      }
      for (final table in restoreOrder) {
        final validColumns = _db
            .select('PRAGMA table_info($table)')
            .map((column) => column['name'] as String)
            .toSet();
        for (final row in tables[table]!) {
          if (row.keys.any((key) => !validColumns.contains(key))) {
            throw BackendException(
              'La sauvegarde contient une colonne inconnue dans $table.',
            );
          }
          if (row.isEmpty) continue;
          final columns = row.keys.toList();
          final quotedColumns = columns.map((column) => '"$column"').join(',');
          final placeholders = List.filled(columns.length, '?').join(',');
          _db.execute(
            'INSERT INTO $table ($quotedColumns) VALUES ($placeholders)',
            [for (final column in columns) row[column]],
          );
        }
      }
      _db.execute('COMMIT');
    } catch (error) {
      _db.execute('ROLLBACK');
      if (error is BackendException) rethrow;
      throw BackendException('Restauration impossible : $error');
    }
    return {
      'restored': true,
      'counts': {
        for (final table in _backupTables) table: tables[table]!.length,
      },
    };
  }

  List<Product> listProducts({bool availableOnly = false}) {
    final rows = _db.select(
      'SELECT * FROM products WHERE is_deleted = 0 ${availableOnly ? 'AND is_available = 1' : ''} ORDER BY category, name',
    );
    return rows.map(_productFromRow).toList();
  }

  Map<String, Object?> deleteProduct(String id) {
    final rows = _db.select(
      'SELECT id FROM products WHERE id = ? AND is_deleted = 0',
      [id],
    );
    if (rows.isEmpty) {
      throw const BackendException('Produit introuvable.', statusCode: 404);
    }
    _db.execute(
      'UPDATE products SET is_deleted = 1, updated_at = ? WHERE id = ?',
      [DateTime.now().toUtc().toIso8601String(), id],
    );
    return {'id': id, 'deleted': true};
  }

  Product restoreProduct(String id) {
    final rows = _db.select('SELECT * FROM products WHERE id = ?', [id]);
    if (rows.isEmpty) {
      throw const BackendException('Produit introuvable.', statusCode: 404);
    }
    _db.execute(
      'UPDATE products SET is_deleted = 0, updated_at = ? WHERE id = ?',
      [DateTime.now().toUtc().toIso8601String(), id],
    );
    return _productFromRow(
      _db.select('SELECT * FROM products WHERE id = ?', [id]).single,
    );
  }

  Product createProduct({
    required String name,
    required String category,
    required int salePrice,
    int purchasePrice = 0,
    String? imageData,
    required String stockUnit,
    int lowStockThreshold = 0,
    int stockQuantity = 0,
  }) {
    if (name.trim().isEmpty ||
        category.trim().isEmpty ||
        stockUnit.trim().isEmpty) {
      throw const BackendException(
        'Nom, catégorie et unité sont obligatoires.',
      );
    }
    if (salePrice < 0 ||
        purchasePrice < 0 ||
        lowStockThreshold < 0 ||
        stockQuantity < 0) {
      throw const BackendException(
        'Le prix et le seuil ne peuvent pas être négatifs.',
      );
    }
    _validateImageData(imageData);
    final now = DateTime.now().toUtc().toIso8601String();
    final id = _uuid.v4();
    _db.execute('BEGIN IMMEDIATE');
    try {
      _db.execute(
        'INSERT INTO products (id,name,category,sale_price,purchase_price,image_data,stock_unit,stock_quantity,low_stock_threshold,is_available,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?,1,?,?)',
        [
          id,
          name.trim(),
          _normalizeCategory(category),
          salePrice,
          purchasePrice,
          imageData,
          stockUnit.trim(),
          stockQuantity,
          lowStockThreshold,
          now,
          now,
        ],
      );
      if (stockQuantity > 0)
        _db.execute(
          'INSERT INTO inventory_movements (id,product_id,movement_type,quantity_delta,quantity_after,reason,created_at,source) VALUES (?,?,?,?,?,?,?,?)',
          [
            _uuid.v4(),
            id,
            'restock',
            stockQuantity,
            stockQuantity,
            'Stock initial',
            now,
            'product_creation',
          ],
        );
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
    return _productFromRow(
      _db.select('SELECT * FROM products WHERE id = ?', [id]).single,
    );
  }

  Product updateProduct(
    String id, {
    String? name,
    String? category,
    int? salePrice,
    int? purchasePrice,
    String? imageData,
    String? stockUnit,
    int? lowStockThreshold,
    bool? isAvailable,
  }) {
    final rows = _db.select('SELECT * FROM products WHERE id = ?', [id]);
    if (rows.isEmpty)
      throw const BackendException('Produit introuvable.', statusCode: 404);
    final current = rows.single;
    final nextName = name ?? current['name'] as String;
    final nextCategory = category == null
        ? current['category'] as String
        : _normalizeCategory(category);
    final nextUnit = stockUnit ?? current['stock_unit'] as String;
    final nextPrice = salePrice ?? current['sale_price'] as int;
    final nextPurchasePrice = purchasePrice ?? current['purchase_price'] as int;
    final nextThreshold =
        lowStockThreshold ?? current['low_stock_threshold'] as int;
    final nextImageData = imageData == null
        ? current['image_data'] as String?
        : imageData.isEmpty
        ? null
        : imageData;
    _validateImageData(nextImageData);
    if (nextName.trim().isEmpty ||
        nextCategory.trim().isEmpty ||
        nextUnit.trim().isEmpty)
      throw const BackendException(
        'Nom, catégorie et unité sont obligatoires.',
      );
    if (nextPrice < 0 || nextPurchasePrice < 0 || nextThreshold < 0)
      throw const BackendException(
        'Le prix et le seuil ne peuvent pas être négatifs.',
      );
    _db.execute(
      'UPDATE products SET name=?, category=?, sale_price=?, purchase_price=?, image_data=?, stock_unit=?, low_stock_threshold=?, is_available=?, updated_at=? WHERE id=?',
      [
        nextName.trim(),
        nextCategory.trim(),
        nextPrice,
        nextPurchasePrice,
        nextImageData,
        nextUnit.trim(),
        nextThreshold,
        (isAvailable ?? (current['is_available'] as int == 1)) ? 1 : 0,
        DateTime.now().toUtc().toIso8601String(),
        id,
      ],
    );
    return _productFromRow(
      _db.select('SELECT * FROM products WHERE id=?', [id]).single,
    );
  }

  Product restock(String productId, int quantity, {String? reason}) {
    if (quantity < 1)
      throw const BackendException('La quantité doit être supérieure à zéro.');
    final rows = _db.select('SELECT * FROM products WHERE id = ?', [productId]);
    if (rows.isEmpty)
      throw const BackendException('Produit introuvable.', statusCode: 404);
    final product = rows.single;
    final now = DateTime.now().toUtc().toIso8601String();
    final newStock = (product['stock_quantity'] as int) + quantity;
    _db.execute('BEGIN IMMEDIATE');
    try {
      _db.execute(
        'UPDATE products SET stock_quantity=?,updated_at=? WHERE id=?',
        [newStock, now, productId],
      );
      _db.execute(
        'INSERT INTO inventory_movements (id,product_id,movement_type,quantity_delta,quantity_after,reason,created_at,source) VALUES (?,?,?,?,?,?,?,?)',
        [
          _uuid.v4(),
          productId,
          'restock',
          quantity,
          newStock,
          reason,
          now,
          'manual',
        ],
      );
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
    return _productFromRow(
      _db.select('SELECT * FROM products WHERE id=?', [productId]).single,
    );
  }

  Group closeGroup(String groupId, {String paymentMethod = 'cash'}) {
    final group = getGroup(groupId);
    if (group == null)
      throw const BackendException('Groupe introuvable.', statusCode: 404);
    if (group.status == 'closed') return group;
    if (!{'cash', 'mobile_money'}.contains(paymentMethod)) {
      throw const BackendException('Mode de paiement invalide.');
    }
    _db.execute(
      'UPDATE orders SET payment_method = ? WHERE group_id = ? AND status = \'validated\'',
      [paymentMethod, groupId],
    );
    _db.execute('UPDATE groups SET status = ?, closed_at = ? WHERE id = ?', [
      'closed',
      DateTime.now().toUtc().toIso8601String(),
      groupId,
    ]);
    return getGroup(groupId)!;
  }

  Group reopenGroup(String groupId) {
    final group = getGroup(groupId);
    if (group == null)
      throw const BackendException('Groupe introuvable.', statusCode: 404);
    if (group.status == 'active') return group;
    _db.execute('UPDATE groups SET status = ?, closed_at = NULL WHERE id = ?', [
      'active',
      groupId,
    ]);
    return getGroup(groupId)!;
  }

  Group createGroup({String? name, int? peopleCount}) {
    if (peopleCount != null && peopleCount < 1) {
      throw const BackendException(
        'Le nombre de personnes doit être supérieur à zéro.',
      );
    }
    final businessDay = _businessDay();
    final next =
        _db.select(
              'SELECT COALESCE(MAX(daily_number), 0) + 1 AS number FROM groups WHERE created_at >= ?',
              [_dayStart(businessDay).toIso8601String()],
            ).single['number']
            as int;
    final globalNext =
        _db
                .select(
                  'SELECT COALESCE(MAX(display_number), 0) + 1 AS number FROM groups',
                )
                .single['number']
            as int;
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    _db.execute(
      'INSERT INTO groups (id,display_number,daily_number,name,people_count,status,created_at) VALUES (?,?,?,?,?,?,?)',
      [
        id,
        globalNext,
        next,
        name?.trim().isEmpty == true ? null : name?.trim(),
        peopleCount,
        'active',
        now,
      ],
    );
    return getGroup(id)!;
  }

  List<Group> listGroups({String status = 'active', String? search}) {
    if (!{'active', 'closed'}.contains(status))
      throw const BackendException('Statut de groupe invalide.');
    final query = '''
      SELECT g.*, COALESCE(SUM(CASE WHEN o.status = 'validated' THEN o.total_amount ELSE 0 END), 0) AS total_amount
      FROM groups g LEFT JOIN orders o ON o.group_id = g.id
      WHERE g.status = ? AND g.created_at >= ? AND (? IS NULL OR CAST(g.daily_number AS TEXT) LIKE ? OR LOWER(COALESCE(g.name,'')) LIKE LOWER(?))
      GROUP BY g.id ORDER BY g.daily_number DESC
    ''';
    final term = search?.trim();
    return _db
        .select(query, [
          status,
          _dayStart(_businessDay()).toIso8601String(),
          term?.isEmpty == true ? null : term,
          '%${term ?? ''}%',
          '%${term ?? ''}%',
        ])
        .map(_groupFromRow)
        .toList();
  }

  Map<String, Object?> closeBusinessDay() {
    final day = _businessDay();
    final now = DateTime.now().toUtc().toIso8601String();
    _db.execute(
      "UPDATE groups SET status = 'closed', closed_at = ? WHERE status = 'active' AND created_at >= ?",
      [now, _dayStart(day).toIso8601String()],
    );
    final nextDay = _dayStart(day).add(const Duration(days: 1));
    _db.execute(
      "INSERT INTO app_settings (key, value) VALUES ('business_day', ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
      [nextDay.toIso8601String()],
    );
    _db.execute(
      "INSERT INTO app_settings (key, value) VALUES ('last_closed_day', ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
      [day],
    );
    _db.execute(
      "INSERT INTO app_settings (key, value) VALUES ('last_closed_at', ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
      [now],
    );
    return {'closedDay': day, 'nextBusinessDay': nextDay.toIso8601String()};
  }

  Map<String, Object?> undoCloseBusinessDay() {
    final closedDayRows = _db.select(
      "SELECT value FROM app_settings WHERE key = 'last_closed_day'",
    );
    final closedAtRows = _db.select(
      "SELECT value FROM app_settings WHERE key = 'last_closed_at'",
    );
    if (closedDayRows.isEmpty || closedAtRows.isEmpty)
      throw const BackendException('Aucune clôture de journée annulable.');
    final closedDay = closedDayRows.single['value'] as String;
    final closedAt = closedAtRows.single['value'] as String;
    _db.execute(
      "UPDATE groups SET status = 'active', closed_at = NULL WHERE status = 'closed' AND closed_at = ?",
      [closedAt],
    );
    _db.execute(
      "INSERT INTO app_settings (key, value) VALUES ('business_day', ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
      [closedDay],
    );
    _db.execute(
      "DELETE FROM app_settings WHERE key IN ('last_closed_day', 'last_closed_at')",
    );
    return {'reopenedDay': closedDay, 'undone': true};
  }

  String _businessDay() {
    final rows = _db.select(
      "SELECT value FROM app_settings WHERE key = 'business_day'",
    );
    if (rows.isNotEmpty) return rows.single['value'] as String;
    final firstGroup =
        _db
                .select('SELECT MIN(created_at) AS first_date FROM groups')
                .single['first_date']
            as String?;
    return firstGroup == null
        ? DateTime.now().toUtc().toIso8601String()
        : _dayStart(firstGroup).toIso8601String();
  }

  DateTime _dayStart(String value) => DateTime.parse(value).toUtc();

  Group? getGroup(String id) {
    final rows = _db.select(
      '''SELECT g.*, COALESCE(SUM(CASE WHEN o.status='validated' THEN o.total_amount ELSE 0 END),0) AS total_amount FROM groups g LEFT JOIN orders o ON o.group_id=g.id WHERE g.id=? GROUP BY g.id''',
      [id],
    );
    return rows.isEmpty ? null : _groupFromRow(rows.single);
  }

  Map<String, Object?> groupDetails(String id) {
    final group = getGroup(id);
    if (group == null)
      throw const BackendException('Groupe introuvable.', statusCode: 404);
    final orders = _db
        .select(
          'SELECT * FROM orders WHERE group_id = ? ORDER BY created_at DESC',
          [id],
        )
        .map((order) {
          final items = _db
              .select(
                'SELECT oi.*, p.category FROM order_items oi LEFT JOIN products p ON p.id = oi.product_id WHERE oi.order_id = ? ORDER BY oi.rowid',
                [order['id']],
              )
              .map(
                (item) => <String, Object?>{
                  'id': item['id'],
                  'productId': item['product_id'],
                  'productName': item['product_name_snapshot'],
                  'category': item['category'] ?? 'Autres',
                  'quantity': item['quantity'],
                  'unitPrice': item['unit_price_snapshot'],
                  'lineTotal': item['line_total'],
                },
              )
              .toList();
          return <String, Object?>{
            'id': order['id'],
            'status': order['status'],
            'totalAmount': order['total_amount'],
            'createdAt': order['created_at'],
            'cancelledAt': order['cancelled_at'],
            'cancellationReason': order['cancellation_reason'],
            'items': items,
          };
        })
        .toList();
    return {...group.toJson(), 'orders': orders};
  }

  Map<String, Object?> createOrder(String groupId, List<OrderLineInput> lines) {
    if (lines.isEmpty)
      throw const BackendException(
        'Une commande doit contenir au moins un produit.',
      );
    final group = getGroup(groupId);
    if (group == null)
      throw const BackendException('Groupe introuvable.', statusCode: 404);
    if (group.status != 'active')
      throw const BackendException(
        'Un groupe clôturé ne peut plus recevoir de commande.',
      );
    final merged = <String, int>{};
    for (final line in lines) {
      if (line.quantity < 1)
        throw const BackendException(
          'La quantité doit être supérieure à zéro.',
        );
      merged.update(
        line.productId,
        (value) => value + line.quantity,
        ifAbsent: () => line.quantity,
      );
    }
    final orderId = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    var total = 0;
    _db.execute('BEGIN IMMEDIATE');
    try {
      final snapshots = <Map<String, Object?>>[];
      for (final entry in merged.entries) {
        final rows = _db.select('SELECT * FROM products WHERE id=?', [
          entry.key,
        ]);
        if (rows.isEmpty)
          throw const BackendException('Produit introuvable.', statusCode: 404);
        final product = rows.single;
        if ((product['is_available'] as int) != 1 ||
            (product['is_deleted'] as int) != 0)
          throw const BackendException(
            'Un produit sélectionné n’est plus disponible.',
          );
        final stock = product['stock_quantity'] as int;
        if (stock < entry.value)
          throw BackendException('Stock insuffisant pour ${product['name']}.');
        final lineTotal = entry.value * (product['sale_price'] as int);
        total += lineTotal;
        snapshots.add({
          'product': product,
          'quantity': entry.value,
          'lineTotal': lineTotal,
        });
      }
      _db.execute(
        'INSERT INTO orders (id,group_id,status,total_amount,created_at,validated_at) VALUES (?,?,?,?,?,?)',
        [orderId, groupId, 'validated', total, now, now],
      );
      for (final snapshot in snapshots) {
        final product = snapshot['product'] as Row;
        final quantity = snapshot['quantity'] as int;
        final newStock = (product['stock_quantity'] as int) - quantity;
        _db.execute(
          'INSERT INTO order_items (id,order_id,product_id,product_name_snapshot,quantity,unit_price_snapshot,line_total) VALUES (?,?,?,?,?,?,?)',
          [
            _uuid.v4(),
            orderId,
            product['id'],
            product['name'],
            quantity,
            product['sale_price'],
            snapshot['lineTotal'],
          ],
        );
        _db.execute(
          'UPDATE products SET stock_quantity=?,updated_at=? WHERE id=?',
          [newStock, now, product['id']],
        );
        _db.execute(
          'INSERT INTO inventory_movements (id,product_id,movement_type,quantity_delta,quantity_after,order_id,created_at,source) VALUES (?,?,?,?,?,?,?,?)',
          [
            _uuid.v4(),
            product['id'],
            'sale',
            -quantity,
            newStock,
            orderId,
            now,
            'order',
          ],
        );
      }
      _db.execute('COMMIT');
      return {
        'id': orderId,
        'groupId': groupId,
        'totalAmount': total,
        'status': 'validated',
        'createdAt': now,
      };
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  Map<String, Object?> cancelOrder(String orderId, [String? reason]) {
    final orders = _db.select('SELECT * FROM orders WHERE id = ?', [orderId]);
    if (orders.isEmpty)
      throw const BackendException('Commande introuvable.', statusCode: 404);
    final order = orders.single;
    if (order['status'] == 'cancelled') {
      throw const BackendException('Cette commande est déjà annulée.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    _db.execute('BEGIN IMMEDIATE');
    try {
      final normalizedReason = reason?.trim().isEmpty == true
          ? null
          : reason?.trim();
      _db.execute(
        'UPDATE orders SET status = ?, cancelled_at = ?, cancellation_reason = ? WHERE id = ?',
        ['cancelled', now, normalizedReason, orderId],
      );
      final items = _db.select('SELECT * FROM order_items WHERE order_id = ?', [
        orderId,
      ]);
      for (final item in items) {
        final products = _db.select(
          'SELECT stock_quantity FROM products WHERE id = ?',
          [item['product_id']],
        );
        if (products.isEmpty)
          throw const BackendException(
            'Produit lié à la commande introuvable.',
            statusCode: 409,
          );
        final newStock =
            (products.single['stock_quantity'] as int) +
            (item['quantity'] as int);
        _db.execute(
          'UPDATE products SET stock_quantity = ?, updated_at = ? WHERE id = ?',
          [newStock, now, item['product_id']],
        );
        _db.execute(
          'INSERT INTO inventory_movements (id,product_id,movement_type,quantity_delta,quantity_after,order_id,reason,created_at,source) VALUES (?,?,?,?,?,?,?,?,?)',
          [
            _uuid.v4(),
            item['product_id'],
            'reversal',
            item['quantity'],
            newStock,
            orderId,
            normalizedReason,
            now,
            'order_cancellation',
          ],
        );
      }
      _db.execute('COMMIT');
      return {
        'id': orderId,
        'status': 'cancelled',
        'cancellationReason': normalizedReason,
        'cancelledAt': now,
      };
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  Map<String, Object?> undoOrder(String orderId) {
    final orders = _db.select('SELECT * FROM orders WHERE id = ?', [orderId]);
    if (orders.isEmpty)
      throw const BackendException('Commande introuvable.', statusCode: 404);
    final order = orders.single;
    if (order['status'] != 'validated')
      throw const BackendException(
        'Cette commande ne peut plus être annulée ainsi.',
      );
    _db.execute('BEGIN IMMEDIATE');
    try {
      final items = _db.select('SELECT * FROM order_items WHERE order_id = ?', [
        orderId,
      ]);
      for (final item in items) {
        final product = _db.select(
          'SELECT stock_quantity FROM products WHERE id = ?',
          [item['product_id']],
        ).single;
        final newStock =
            (product['stock_quantity'] as int) + (item['quantity'] as int);
        _db.execute(
          'UPDATE products SET stock_quantity = ?, updated_at = ? WHERE id = ?',
          [
            newStock,
            DateTime.now().toUtc().toIso8601String(),
            item['product_id'],
          ],
        );
      }
      _db.execute('DELETE FROM inventory_movements WHERE order_id = ?', [
        orderId,
      ]);
      _db.execute('DELETE FROM order_items WHERE order_id = ?', [orderId]);
      _db.execute('DELETE FROM orders WHERE id = ?', [orderId]);
      final groupId = order['group_id'] as String;
      final remaining =
          _db.select(
                'SELECT COUNT(*) AS count FROM orders WHERE group_id = ?',
                [groupId],
              ).single['count']
              as int;
      if (remaining == 0)
        _db.execute('DELETE FROM groups WHERE id = ?', [groupId]);
      _db.execute('COMMIT');
      return {'id': orderId, 'groupId': groupId, 'undone': true};
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  Product adjustStock(
    String productId,
    int quantity, {
    required String movementType,
    String? reason,
  }) {
    if (!{'withdrawal', 'adjustment'}.contains(movementType)) {
      throw const BackendException('Type de mouvement invalide.');
    }
    if (movementType == 'withdrawal' && quantity < 1) {
      throw const BackendException(
        'La quantité retirée doit être supérieure à zéro.',
      );
    }
    final rows = _db.select('SELECT * FROM products WHERE id = ?', [productId]);
    if (rows.isEmpty)
      throw const BackendException('Produit introuvable.', statusCode: 404);
    final current = rows.single['stock_quantity'] as int;
    final delta = movementType == 'withdrawal' ? -quantity : quantity;
    final newStock = movementType == 'adjustment' ? quantity : current + delta;
    if (newStock < 0)
      throw const BackendException('Le stock ne peut pas devenir négatif.');
    final now = DateTime.now().toUtc().toIso8601String();
    _db.execute('BEGIN IMMEDIATE');
    try {
      _db.execute(
        'UPDATE products SET stock_quantity = ?, updated_at = ? WHERE id = ?',
        [newStock, now, productId],
      );
      _db.execute(
        'INSERT INTO inventory_movements (id,product_id,movement_type,quantity_delta,quantity_after,reason,created_at,source) VALUES (?,?,?,?,?,?,?,?)',
        [
          _uuid.v4(),
          productId,
          movementType,
          newStock - current,
          newStock,
          reason?.trim().isEmpty == true ? null : reason?.trim(),
          now,
          'manual',
        ],
      );
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
    return _productFromRow(
      _db.select('SELECT * FROM products WHERE id=?', [productId]).single,
    );
  }

  List<Map<String, Object?>> inventoryMovements({String? productId}) {
    final rows = productId == null
        ? _db.select(
            'SELECT * FROM inventory_movements ORDER BY created_at DESC',
          )
        : _db.select(
            'SELECT * FROM inventory_movements WHERE product_id = ? ORDER BY created_at DESC',
            [productId],
          );
    return rows
        .map(
          (row) => <String, Object?>{
            'id': row['id'],
            'productId': row['product_id'],
            'movementType': row['movement_type'],
            'quantityDelta': row['quantity_delta'],
            'quantityAfter': row['quantity_after'],
            'orderId': row['order_id'],
            'reason': row['reason'],
            'createdAt': row['created_at'],
            'source': row['source'],
          },
        )
        .toList();
  }

  Map<String, Object?> dashboard({String period = 'day'}) {
    final start = _startOfPeriod(period);
    final startIso = start.toIso8601String();
    final totals = _db
        .select(
          '''SELECT COALESCE(SUM(total_amount), 0) AS revenue, COUNT(*) AS order_count FROM orders WHERE status = 'validated' AND validated_at >= ?''',
          [startIso],
        )
        .single;
    final topProducts = _db
        .select(
          '''
      SELECT product_name_snapshot AS name, SUM(quantity) AS quantity, SUM(line_total) AS revenue
      FROM order_items oi JOIN orders o ON o.id = oi.order_id
      WHERE o.status = 'validated' AND o.validated_at >= ?
      GROUP BY oi.product_id, product_name_snapshot ORDER BY quantity DESC, revenue DESC LIMIT 10
    ''',
          [startIso],
        )
        .map(
          (row) => {
            'name': row['name'],
            'quantity': row['quantity'],
            'revenue': row['revenue'],
          },
        )
        .toList();
    return {
      'period': period,
      'from': startIso,
      'revenue': totals['revenue'],
      'orderCount': totals['order_count'],
      'averageOrder': (totals['order_count'] as int) == 0
          ? 0
          : (totals['revenue'] as int) ~/ (totals['order_count'] as int),
      'topProducts': topProducts,
    };
  }

  List<Map<String, Object?>> salesHistory({int days = 30}) {
    final safeDays = days.clamp(1, 366).toInt();
    final start = DateTime.now().toUtc().subtract(Duration(days: safeDays));
    final orders = _db.select(
      '''
      SELECT o.*, g.display_number AS group_display_number, g.name AS group_name
      FROM orders o JOIN groups g ON g.id = o.group_id
      WHERE o.status = 'validated' AND o.validated_at >= ?
      ORDER BY o.validated_at DESC
    ''',
      [start.toIso8601String()],
    );
    final byDate = <String, Map<String, Object?>>{};
    for (final order in orders) {
      final createdAt = order['validated_at'] as String;
      final date = createdAt.substring(0, 10);
      final day = byDate.putIfAbsent(
        date,
        () => {
          'date': date,
          'revenue': 0,
          'orderCount': 0,
          'orders': <Map<String, Object?>>[],
        },
      );
      day['revenue'] = (day['revenue'] as int) + (order['total_amount'] as int);
      day['orderCount'] = (day['orderCount'] as int) + 1;
      final items = _db
          .select(
            'SELECT * FROM order_items WHERE order_id = ? ORDER BY rowid',
            [order['id']],
          )
          .map(
            (item) => <String, Object?>{
              'productName': item['product_name_snapshot'],
              'quantity': item['quantity'],
              'lineTotal': item['line_total'],
            },
          )
          .toList();
      (day['orders'] as List<Map<String, Object?>>).add({
        'id': order['id'],
        'createdAt': createdAt,
        'totalAmount': order['total_amount'],
        'groupNumber': order['group_display_number'],
        'groupName': order['group_name'],
        'items': items,
      });
    }
    return byDate.values.toList();
  }

  Map<String, Object?> analytics({String period = 'day'}) {
    final range = _analyticsRange(period);
    final start = range.$1;
    final end = range.$2;
    final startIso = start.toIso8601String();
    final endIso = end.toIso8601String();
    final orderRows = _db.select(
      "SELECT * FROM orders WHERE status = 'validated' AND validated_at >= ? AND validated_at < ? ORDER BY validated_at",
      [startIso, endIso],
    );
    var revenue = 0;
    final series = <String, Map<String, Object?>>{};
    final categoryTotals = <String, Map<String, Object?>>{};
    final productTotals = <String, Map<String, Object?>>{};
    for (final order in orderRows) {
      revenue += order['total_amount'] as int;
      final bucket = _analyticsBucket(order['validated_at'] as String, period);
      final bucketRow = series.putIfAbsent(
        bucket,
        () => {'label': bucket, 'sales': 0, 'revenue': 0},
      );
      bucketRow['sales'] = (bucketRow['sales'] as int) + 1;
      bucketRow['revenue'] =
          (bucketRow['revenue'] as int) + (order['total_amount'] as int);
      final items = _db.select(
        'SELECT oi.*, p.category FROM order_items oi JOIN products p ON p.id = oi.product_id WHERE oi.order_id = ?',
        [order['id']],
      );
      for (final item in items) {
        final category = _analyticsCategory(item['category'] as String);
        final categoryRow = categoryTotals.putIfAbsent(
          category,
          () => {'category': category, 'quantity': 0, 'revenue': 0},
        );
        categoryRow['quantity'] =
            (categoryRow['quantity'] as int) + (item['quantity'] as int);
        categoryRow['revenue'] =
            (categoryRow['revenue'] as int) + (item['line_total'] as int);
        final name = item['product_name_snapshot'] as String;
        final productRow = productTotals.putIfAbsent(
          name,
          () => {
            'name': name,
            'category': category,
            'quantity': 0,
            'revenue': 0,
          },
        );
        productRow['quantity'] =
            (productRow['quantity'] as int) + (item['quantity'] as int);
        productRow['revenue'] =
            (productRow['revenue'] as int) + (item['line_total'] as int);
      }
    }
    final variance = <Map<String, Object?>>[];
    final turnover = <Map<String, Object?>>[];
    for (final product in _db.select(
      'SELECT id, name, category, stock_quantity FROM products',
    )) {
      final sold =
          _db.select(
                "SELECT COALESCE(SUM(oi.quantity), 0) AS value FROM order_items oi JOIN orders o ON o.id = oi.order_id WHERE oi.product_id = ? AND o.status = 'validated' AND o.validated_at >= ? AND o.validated_at < ?",
                [product['id'], startIso, endIso],
              ).single['value']
              as int;
      final restocked =
          _db.select(
                "SELECT COALESCE(SUM(CASE WHEN movement_type = 'restock' THEN quantity_delta ELSE 0 END), 0) AS value FROM inventory_movements WHERE product_id = ? AND created_at >= ? AND created_at < ?",
                [product['id'], startIso, endIso],
              ).single['value']
              as int;
      final adjustment =
          _db.select(
                "SELECT COALESCE(SUM(CASE WHEN movement_type = 'adjustment' THEN quantity_delta ELSE 0 END), 0) AS value FROM inventory_movements WHERE product_id = ? AND created_at >= ? AND created_at < ?",
                [product['id'], startIso, endIso],
              ).single['value']
              as int;
      final theoretical =
          _db.select(
                "SELECT COALESCE(SUM(CASE WHEN movement_type != 'adjustment' THEN quantity_delta ELSE 0 END), 0) AS value FROM inventory_movements WHERE product_id = ?",
                [product['id']],
              ).single['value']
              as int;
      final actual = product['stock_quantity'] as int;
      variance.add({
        'name': product['name'],
        'category': _analyticsCategory(product['category'] as String),
        'theoreticalStock': theoretical,
        'actualStock': actual,
        'variance': actual - theoretical,
        'adjustment': adjustment,
      });
      turnover.add({
        'name': product['name'],
        'category': _analyticsCategory(product['category'] as String),
        'soldQuantity': sold,
        'restockedQuantity': restocked,
        'turnoverRate': restocked == 0 ? sold.toDouble() : sold / restocked,
      });
    }
    final categories = categoryTotals.values.toList()
      ..sort((a, b) => (b['quantity'] as int).compareTo(a['quantity'] as int));
    final products = productTotals.values.toList()
      ..sort((a, b) => (b['quantity'] as int).compareTo(a['quantity'] as int));
    variance.sort(
      (a, b) =>
          (b['variance'] as int).abs().compareTo((a['variance'] as int).abs()),
    );
    turnover.sort(
      (a, b) =>
          (b['turnoverRate'] as double).compareTo(a['turnoverRate'] as double),
    );
    return {
      'period': period,
      'from': startIso,
      'to': endIso,
      'revenue': revenue,
      'orderCount': orderRows.length,
      'averageOrder': orderRows.isEmpty ? 0 : revenue ~/ orderRows.length,
      'salesByPeriod': series.values.toList(),
      'categories': categories,
      'topProducts': products.take(10).toList(),
      'leastProducts': products.reversed.take(10).toList(),
      'stockVariance': variance.take(10).toList(),
      'stockTurnover': turnover.take(10).toList(),
    };
  }

  Map<String, Object?> salesReport({
    required DateTime from,
    required DateTime to,
  }) {
    final start = DateTime.utc(from.year, from.month, from.day);
    final end = DateTime.utc(
      to.year,
      to.month,
      to.day,
    ).add(const Duration(days: 1));
    final orders = _db.select(
      "SELECT id, total_amount, payment_method FROM orders WHERE status = 'validated' AND validated_at >= ? AND validated_at < ?",
      [start.toIso8601String(), end.toIso8601String()],
    );
    final categories = <String, Map<String, Object?>>{};
    final products = <String, Map<String, Object?>>{};
    final payments = <String, int>{'cash': 0, 'mobile_money': 0};
    var gross = 0;
    var cost = 0;
    for (final order in orders) {
      final total = order['total_amount'] as int;
      gross += total;
      final method = order['payment_method'] as String? ?? 'cash';
      payments[method] = (payments[method] ?? 0) + total;
      final items = _db.select(
        'SELECT oi.*, p.category, p.purchase_price FROM order_items oi JOIN products p ON p.id = oi.product_id WHERE oi.order_id = ?',
        [order['id']],
      );
      for (final item in items) {
        final category = _analyticsCategory(item['category'] as String);
        final quantity = item['quantity'] as int;
        final lineRevenue = item['line_total'] as int;
        final lineCost = quantity * (item['purchase_price'] as int);
        cost += lineCost;
        final categoryRow = categories.putIfAbsent(
          category,
          () => {
            'category': category,
            'netRevenue': 0,
            'purchaseCost': 0,
            'quantity': 0,
          },
        );
        categoryRow['netRevenue'] =
            (categoryRow['netRevenue'] as int) + lineRevenue;
        categoryRow['purchaseCost'] =
            (categoryRow['purchaseCost'] as int) + lineCost;
        categoryRow['quantity'] = (categoryRow['quantity'] as int) + quantity;
        final productName = item['product_name_snapshot'] as String;
        final productRow = products.putIfAbsent(
          productName,
          () => {
            'product': productName,
            'category': category,
            'netRevenue': 0,
            'purchaseCost': 0,
            'quantity': 0,
          },
        );
        productRow['netRevenue'] =
            (productRow['netRevenue'] as int) + lineRevenue;
        productRow['purchaseCost'] =
            (productRow['purchaseCost'] as int) + lineCost;
        productRow['quantity'] = (productRow['quantity'] as int) + quantity;
      }
    }
    for (final row in categories.values) {
      row['grossMargin'] =
          (row['netRevenue'] as int) - (row['purchaseCost'] as int);
    }
    for (final row in products.values) {
      row['grossMargin'] =
          (row['netRevenue'] as int) - (row['purchaseCost'] as int);
    }
    final stockVariance = <Map<String, Object?>>[];
    for (final product in _db.select(
      'SELECT id, name, stock_quantity FROM products',
    )) {
      final sold =
          _db.select(
                "SELECT COALESCE(SUM(oi.quantity), 0) AS value FROM order_items oi JOIN orders o ON o.id = oi.order_id WHERE oi.product_id = ? AND o.status = 'validated' AND o.validated_at >= ? AND o.validated_at < ?",
                [product['id'], start.toIso8601String(), end.toIso8601String()],
              ).single['value']
              as int;
      final movements =
          _db.select(
                "SELECT COALESCE(SUM(quantity_delta), 0) AS value FROM inventory_movements WHERE product_id = ? AND created_at >= ? AND created_at < ? AND movement_type != 'adjustment'",
                [product['id'], start.toIso8601String(), end.toIso8601String()],
              ).single['value']
              as int;
      stockVariance.add({
        'product': product['name'],
        'theoreticalConsumption': sold,
        'movementConsumption': -movements,
        'difference': (-movements) - sold,
        'currentStock': product['stock_quantity'],
      });
    }
    return {
      'from': start.toIso8601String(),
      'to': end.toIso8601String(),
      'grossRevenue': gross,
      'netRevenue': gross,
      'orderCount': orders.length,
      'averageOrder': orders.isEmpty ? 0 : gross ~/ orders.length,
      'purchaseCost': cost,
      'grossMargin': gross - cost,
      'payments': payments,
      'categories': categories.values.toList(),
      'products': products.values.toList(),
      'stockVariance': stockVariance,
    };
  }

  (DateTime, DateTime) _analyticsRange(String period) {
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    switch (period) {
      case 'day':
        return (today, today.add(const Duration(days: 1)));
      case 'week':
        return (
          today.subtract(const Duration(days: 6)),
          today.add(const Duration(days: 1)),
        );
      case 'year':
        return (DateTime.utc(now.year, 1, 1), DateTime.utc(now.year + 1, 1, 1));
      default:
        throw const BackendException(
          'Période invalide. Utilisez day, week ou year.',
        );
    }
  }

  String _analyticsBucket(String iso, String period) {
    final date = DateTime.parse(iso).toUtc();
    if (period == 'year')
      return '${date.year}-${date.month.toString().padLeft(2, '0')}';
    return iso.substring(0, 10);
  }

  String _analyticsCategory(String category) => _normalizeCategory(category);

  String _normalizeCategory(String category) {
    final value = category
        .trim()
        .toLowerCase()
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('ë', 'e');
    if (value.contains('bier') || value.contains('beer')) return 'Bières';
    if (value.contains('cocktail')) return 'Cocktails';
    if (value.contains('vin') || value.contains('wine')) return 'Vins';
    if (value.contains('spirit') ||
        value.contains('whisk') ||
        value.contains('rhum') ||
        value.contains('rum') ||
        value.contains('vodka') ||
        value.contains('gin'))
      return 'Spiritueux';
    if (value.contains('soft') ||
        value.contains('soda') ||
        value.contains('jus') ||
        value.contains('juice') ||
        value.contains('eau') ||
        value.contains('water') ||
        value.contains('non alcool'))
      return 'Softs';
    if (value.contains('snack') ||
        value.contains('food') ||
        value.contains('chips'))
      return 'Snacks';
    return category.trim();
  }

  DateTime _startOfPeriod(String period) {
    final now = DateTime.now().toUtc();
    switch (period) {
      case 'day':
        return DateTime.utc(now.year, now.month, now.day);
      case 'week':
        final today = DateTime.utc(now.year, now.month, now.day);
        return today.subtract(Duration(days: today.weekday - DateTime.monday));
      case 'month':
        return DateTime.utc(now.year, now.month);
      default:
        throw const BackendException(
          'Période invalide. Utilisez day, week ou month.',
        );
    }
  }

  Product _productFromRow(Row row) => Product(
    id: row['id'] as String,
    name: row['name'] as String,
    category: row['category'] as String,
    salePrice: row['sale_price'] as int,
    purchasePrice: row['purchase_price'] as int,
    imageData: row['image_data'] as String?,
    stockUnit: row['stock_unit'] as String,
    stockQuantity: row['stock_quantity'] as int,
    lowStockThreshold: row['low_stock_threshold'] as int,
    isAvailable: (row['is_available'] as int) == 1,
  );

  void _validateImageData(String? imageData) {
    if (imageData == null || imageData.isEmpty) return;
    if (!imageData.startsWith('data:image/')) {
      throw const BackendException(
        'L’image du produit doit être une image valide.',
      );
    }
    if (imageData.length > 3 * 1024 * 1024) {
      throw const BackendException(
        'L’image du produit dépasse la limite de 2 Mo.',
      );
    }
  }

  Group _groupFromRow(Row row) => Group(
    id: row['id'] as String,
    displayNumber:
        (row['daily_number'] as int?) ?? (row['display_number'] as int),
    name: row['name'] as String?,
    peopleCount: row['people_count'] as int?,
    status: row['status'] as String,
    totalAmount: row['total_amount'] as int,
    createdAt: row['created_at'] as String,
  );
}
