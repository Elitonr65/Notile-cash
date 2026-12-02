import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/order_model.dart';
import '../models/bonus_model.dart';
import '../models/withdrawal_model.dart';

class AppDatabase {
  AppDatabase._internal();

  static const int schemaVersion = 7;

  static final AppDatabase instance = AppDatabase._internal();

  Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  static Future<void> upgradeDatabaseFileToLatest(String path) async {
    final helper = AppDatabase._internal();
    final db = await openDatabase(
      path,
      version: schemaVersion,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
      onUpgrade: helper._upgradeDatabaseSchema,
    );
    await db.close();
  }

  Future<void> _upgradeDatabaseSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE orders ADD COLUMN order_number TEXT');
      await db.execute('''
        UPDATE orders
        SET order_number = 'LEGACY-' || id || '-' || code
        WHERE order_number IS NULL
      ''');
      await db.execute('''
        CREATE UNIQUE INDEX IF NOT EXISTS idx_orders_order_number
        ON orders(order_number)
      ''');
    }

    if (oldVersion < 3) {
      await _createOrderEvents(db);
    }

    if (oldVersion < 4) {
      final bonusColumns = await db.rawQuery('PRAGMA table_info(bonuses)');
      final hasOrderId = bonusColumns.any(
        (column) => column['name'] == 'order_id',
      );

      if (!hasOrderId) {
        await db.execute('''
          ALTER TABLE bonuses
          ADD COLUMN order_id INTEGER REFERENCES orders(id) ON DELETE SET NULL
        ''');
      }

      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_bonuses_order_id ON bonuses(order_id)',
      );
    }

    if (oldVersion < 5) {
      await _createFinancialGoalsTable(db);
    }

    if (oldVersion < 6) {
      await _upgradeOrdersToV6(db);
    }

    if (oldVersion < 7) {
      await _upgradeWorkScheduleToV7(db);
    }
  }

  Future<void> _upgradeWorkScheduleToV7(DatabaseExecutor db) async {
    final columns = await db.rawQuery('PRAGMA table_info(financial_goals)');
    final hasWeeklyMode = columns.any(
      (column) => column['name'] == 'weekly_goal_mode',
    );
    final hasMonthlyMode = columns.any(
      (column) => column['name'] == 'monthly_goal_mode',
    );

    if (!hasWeeklyMode) {
      await db.execute(
        "ALTER TABLE financial_goals ADD COLUMN weekly_goal_mode TEXT NOT NULL DEFAULT 'manual'",
      );
    }
    if (!hasMonthlyMode) {
      await db.execute(
        "ALTER TABLE financial_goals ADD COLUMN monthly_goal_mode TEXT NOT NULL DEFAULT 'manual'",
      );
    }

    await _createWorkScheduleTables(db);
  }

  Future<void> _createWorkScheduleTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS work_schedule_settings (
        id INTEGER PRIMARY KEY CHECK(id = 1),
        working_weekdays TEXT NOT NULL DEFAULT '[1,2,3,4,5,6]',
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS workday_overrides (
        date_key TEXT PRIMARY KEY,
        is_working_day INTEGER NOT NULL CHECK(is_working_day IN (0, 1)),
        holiday_name TEXT,
        holiday_confirmed INTEGER NOT NULL DEFAULT 0 CHECK(holiday_confirmed IN (0, 1)),
        note TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_workday_overrides_date ON workday_overrides(date_key)',
    );
  }

  Future<void> _upgradeOrdersToV6(DatabaseExecutor db) async {
    // A tabela bonuses referencia orders. Ela e copiada sem FK, removida antes
    // da tabela pai e recriada depois, restaurando os mesmos IDs e order_id.
    await db.execute('DROP TABLE IF EXISTS bonuses_v6_backup');
    await db.execute('''
      CREATE TABLE bonuses_v6_backup (
        id INTEGER PRIMARY KEY,
        description TEXT NOT NULL,
        amount_cents INTEGER NOT NULL,
        category TEXT NOT NULL,
        created_at TEXT NOT NULL,
        notes TEXT,
        order_id INTEGER
      )
    ''');
    await db.execute('''
      INSERT INTO bonuses_v6_backup
        (id, description, amount_cents, category, created_at, notes, order_id)
      SELECT id, description, amount_cents, category, created_at, notes, order_id
      FROM bonuses
    ''');

    await db.execute('DROP TABLE IF EXISTS orders_v6');
    await db.execute('''
      CREATE TABLE orders_v6 (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_number TEXT NOT NULL,
        code TEXT NOT NULL CHECK(
          length(code) = 4 AND code NOT GLOB '*[^0-9]*'
        ),
        amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
        created_at TEXT NOT NULL,
        order_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'PENDENTE'
          CHECK(status IN ('PENDENTE', 'CONFERIDO', 'LANCADO')),
        launched_at TEXT,
        notes TEXT
      )
    ''');
    await db.execute('''
      INSERT INTO orders_v6
        (id, order_number, code, amount_cents, created_at, order_date,
         status, launched_at, notes)
      SELECT id, order_number, code, amount_cents, created_at,
             substr(created_at, 1, 10), status, launched_at, notes
      FROM orders
    ''');

    await db.execute('DROP TABLE bonuses');
    await db.execute('DROP TABLE orders');
    await db.execute('ALTER TABLE orders_v6 RENAME TO orders');

    await db.execute('''
      CREATE TABLE bonuses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL,
        amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
        category TEXT NOT NULL,
        created_at TEXT NOT NULL,
        notes TEXT,
        order_id INTEGER REFERENCES orders(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('''
      INSERT INTO bonuses
        (id, description, amount_cents, category, created_at, notes, order_id)
      SELECT id, description, amount_cents, category, created_at, notes, order_id
      FROM bonuses_v6_backup
    ''');
    await db.execute('DROP TABLE bonuses_v6_backup');

    await db.execute(
      'CREATE INDEX idx_orders_created_at ON orders(created_at)',
    );
    await db.execute('CREATE INDEX idx_orders_status ON orders(status)');
    await db.execute('''
      CREATE UNIQUE INDEX idx_orders_order_date_number_unique
      ON orders(order_date, order_number)
    ''');
    await db.execute(
      'CREATE INDEX idx_bonuses_created_at ON bonuses(created_at)',
    );
    await db.execute('CREATE INDEX idx_bonuses_order_id ON bonuses(order_id)');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_withdrawals_created_at ON withdrawals(created_at)',
    );

    final foreignKeyErrors = await db.rawQuery('PRAGMA foreign_key_check');
    if (foreignKeyErrors.isNotEmpty) {
      throw StateError(
        'Migração v6 encontrou vínculos inválidos: $foreignKeyErrors',
      );
    }
  }

  Future<Database> _initDatabase() async {
    final basePath = await getDatabasesPath();
    final databasePath = p.join(basePath, 'notile_cash.db');

    return openDatabase(
      databasePath,
      version: schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createTables(db);
      },
      onUpgrade: _upgradeDatabaseSchema,
    );
  }

  Future<void> _createTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_number TEXT NOT NULL,
        code TEXT NOT NULL CHECK(
          length(code) = 4 AND code NOT GLOB '*[^0-9]*'
        ),
        amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
        created_at TEXT NOT NULL,
        order_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'PENDENTE'
          CHECK(status IN ('PENDENTE', 'CONFERIDO', 'LANCADO')),
        launched_at TEXT,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE bonuses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL,
        amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
        category TEXT NOT NULL,
        created_at TEXT NOT NULL,
        notes TEXT,
        order_id INTEGER REFERENCES orders(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE rewards (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL,
        amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
        created_at TEXT NOT NULL,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE withdrawals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
        created_at TEXT NOT NULL,
        notes TEXT
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_orders_created_at ON orders(created_at)',
    );

    await db.execute('CREATE INDEX idx_orders_status ON orders(status)');

    await db.execute('''
      CREATE UNIQUE INDEX idx_orders_order_date_number_unique
      ON orders(order_date, order_number)
    ''');

    await db.execute(
      'CREATE INDEX idx_bonuses_created_at ON bonuses(created_at)',
    );

    await db.execute('CREATE INDEX idx_bonuses_order_id ON bonuses(order_id)');

    await db.execute(
      'CREATE INDEX idx_withdrawals_created_at ON withdrawals(created_at)',
    );

    await _createOrderEvents(db);
    await _createFinancialGoalsTable(db);
    await _createWorkScheduleTables(db);
  }

  Future<void> _createFinancialGoalsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS financial_goals (
        id INTEGER PRIMARY KEY CHECK(id = 1),
        daily_goal_cents INTEGER NOT NULL DEFAULT 0 CHECK(daily_goal_cents >= 0),
        weekly_goal_cents INTEGER NOT NULL DEFAULT 0 CHECK(weekly_goal_cents >= 0),
        monthly_goal_cents INTEGER NOT NULL DEFAULT 0 CHECK(monthly_goal_cents >= 0),
        weekly_goal_mode TEXT NOT NULL DEFAULT 'manual',
        monthly_goal_mode TEXT NOT NULL DEFAULT 'manual',
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createOrderEvents(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS order_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        event_type TEXT NOT NULL,
        previous_status TEXT,
        new_status TEXT,
        occurred_at TEXT NOT NULL,
        description TEXT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_order_events_order_id
      ON order_events(order_id)
    ''');
  }

  Future<void> _insertOrderEvent(
    DatabaseExecutor db, {
    required int orderId,
    required String eventType,
    String? previousStatus,
    String? newStatus,
    String? description,
  }) async {
    await db.insert('order_events', {
      'order_id': orderId,
      'event_type': eventType,
      'previous_status': previousStatus,
      'new_status': newStatus,
      'occurred_at': DateTime.now().toIso8601String(),
      'description': description,
    });
  }

  // PEDIDOS

  Future<int> insertOrder(OrderModel order) async {
    final db = await database;

    return db.transaction((txn) async {
      final id = await txn.insert('orders', order.toMap());

      await _insertOrderEvent(
        txn,
        orderId: id,
        eventType: 'CRIADO',
        newStatus: 'PENDENTE',
        description: 'Pedido registrado.',
      );

      return id;
    });
  }

  Future<bool> orderExists(
    String orderNumber, {
    required DateTime createdAt,
    int? excludeId,
  }) async {
    final db = await database;
    final normalized = OrderModel.normalizeOrderNumber(orderNumber);
    final clauses = <String>['order_number = ?', 'order_date = ?'];
    final arguments = <Object?>[normalized, OrderModel.dateKey(createdAt)];

    if (excludeId != null) {
      clauses.add('id <> ?');
      arguments.add(excludeId);
    }

    final result = await db.query(
      'orders',
      columns: ['id'],
      where: clauses.join(' AND '),
      whereArgs: arguments,
      limit: 1,
    );

    return result.isNotEmpty;
  }

  Future<List<OrderModel>> getOrders({String? status}) async {
    final db = await database;

    final maps = await db.query(
      'orders',
      where: status == null ? null : 'status = ?',
      whereArgs: status == null ? null : [status],
      orderBy: 'created_at DESC, id DESC',
    );

    return maps.map(OrderModel.fromMap).toList();
  }

  Future<int> updateOrder(OrderModel order) async {
    final id = order.id;

    if (id == null) {
      throw ArgumentError('Pedido sem identificador.');
    }

    final db = await database;

    return db.transaction((txn) async {
      final previous = await txn.query(
        'orders',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (previous.isEmpty) return 0;

      final oldStatus = previous.first['status'] as String;
      if (oldStatus != order.status) {
        throw StateError(
          'Altere o status somente pelas transições de conferência e lançamento.',
        );
      }

      final changed = await txn.update(
        'orders',
        order.toMap(),
        where: 'id = ?',
        whereArgs: [id],
      );

      if (changed > 0) {
        await _insertOrderEvent(
          txn,
          orderId: id,
          eventType: 'EDITADO',
          previousStatus: oldStatus,
          newStatus: order.status,
          description: 'Dados do pedido atualizados.',
        );
      }

      return changed;
    });
  }

  Future<int> markOrderAsChecked(int id) async {
    final db = await database;

    return db.transaction((txn) async {
      final rows = await txn.query(
        'orders',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (rows.isEmpty) return 0;

      final previousStatus = rows.first['status'] as String;
      if (previousStatus != 'PENDENTE') return 0;

      final changed = await txn.update(
        'orders',
        {'status': 'CONFERIDO'},
        where: 'id = ? AND status = ?',
        whereArgs: [id, 'PENDENTE'],
      );

      if (changed > 0) {
        await _insertOrderEvent(
          txn,
          orderId: id,
          eventType: 'CONFERIDO',
          previousStatus: 'PENDENTE',
          newStatus: 'CONFERIDO',
          description: 'Pedido conferido e aguardando lançamento.',
        );
      }

      return changed;
    });
  }

  Future<int> markOrderAsLaunched(int id) async {
    final db = await database;

    return db.transaction((txn) async {
      final rows = await txn.query(
        'orders',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (rows.isEmpty) return 0;

      final previousStatus = rows.first['status'] as String;

      if (previousStatus != 'CONFERIDO') return 0;

      final now = DateTime.now().toIso8601String();

      final changed = await txn.update(
        'orders',
        {'status': 'LANCADO', 'launched_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );

      if (changed > 0) {
        await _insertOrderEvent(
          txn,
          orderId: id,
          eventType: 'LANCADO',
          previousStatus: previousStatus,
          newStatus: 'LANCADO',
          description: 'Pedido marcado como lançado.',
        );
      }

      return changed;
    });
  }

  Future<int> markOrderAsPending(int id) async {
    final db = await database;

    return db.transaction((txn) async {
      final rows = await txn.query(
        'orders',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (rows.isEmpty) return 0;

      final previousStatus = rows.first['status'] as String;

      if (previousStatus == 'PENDENTE') return 0;

      final changed = await txn.update(
        'orders',
        {'status': 'PENDENTE', 'launched_at': null},
        where: 'id = ?',
        whereArgs: [id],
      );

      if (changed > 0) {
        await _insertOrderEvent(
          txn,
          orderId: id,
          eventType: 'REVERTIDO',
          previousStatus: previousStatus,
          newStatus: 'PENDENTE',
          description: 'Lançamento revertido.',
        );
      }

      return changed;
    });
  }

  Future<List<Map<String, Object?>>> getOrderEvents(int orderId) async {
    final db = await database;

    return db.query(
      'order_events',
      where: 'order_id = ?',
      whereArgs: [orderId],
      orderBy: 'occurred_at DESC, id DESC',
    );
  }

  Future<int> deleteOrder(int id) async {
    final db = await database;

    return db.transaction((txn) async {
      await txn.update(
        'bonuses',
        {'order_id': null},
        where: 'order_id = ?',
        whereArgs: [id],
      );

      await txn.delete('order_events', where: 'order_id = ?', whereArgs: [id]);

      return txn.delete('orders', where: 'id = ?', whereArgs: [id]);
    });
  }

  // BONUS

  Future<int> insertBonus(BonusModel bonus) async {
    final db = await database;
    return db.insert('bonuses', bonus.toMap());
  }

  Future<List<BonusModel>> getBonuses() async {
    final db = await database;

    final maps = await db.query('bonuses', orderBy: 'created_at DESC, id DESC');

    return maps.map(BonusModel.fromMap).toList();
  }

  Future<int> updateBonus(BonusModel bonus) async {
    final id = bonus.id;

    if (id == null) {
      throw ArgumentError('Bônus sem identificador.');
    }

    final db = await database;

    return db.update(
      'bonuses',
      bonus.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteBonus(int id) async {
    final db = await database;

    return db.delete('bonuses', where: 'id = ?', whereArgs: [id]);
  }
  // RECOMPENSAS

  Future<int> insertReward(RewardModel reward) async {
    final db = await database;
    return db.insert('rewards', reward.toMap());
  }

  Future<List<RewardModel>> getRewards() async {
    final db = await database;

    final maps = await db.query('rewards', orderBy: 'created_at DESC, id DESC');

    return maps.map(RewardModel.fromMap).toList();
  }

  Future<int> updateReward(RewardModel reward) async {
    final id = reward.id;

    if (id == null) {
      throw ArgumentError('Recompensa sem identificador.');
    }

    final db = await database;

    return db.update(
      'rewards',
      reward.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteReward(int id) async {
    final db = await database;

    return db.delete('rewards', where: 'id = ?', whereArgs: [id]);
  }
  // SAQUES

  Future<int> insertWithdrawal(WithdrawalModel withdrawal) async {
    final db = await database;
    return db.insert('withdrawals', withdrawal.toMap());
  }

  Future<List<WithdrawalModel>> getWithdrawals() async {
    final db = await database;

    final maps = await db.query(
      'withdrawals',
      orderBy: 'created_at DESC, id DESC',
    );

    return maps.map(WithdrawalModel.fromMap).toList();
  }

  Future<int> updateWithdrawal(WithdrawalModel withdrawal) async {
    final id = withdrawal.id;

    if (id == null) {
      throw ArgumentError('Saque sem identificador.');
    }

    final db = await database;

    return db.update(
      'withdrawals',
      withdrawal.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteWithdrawal(int id) async {
    final db = await database;

    return db.delete('withdrawals', where: 'id = ?', whereArgs: [id]);
  }
  // RESUMO FINANCEIRO

  Future<Map<String, int>> getFinancialSummary({
    DateTime? start,
    DateTime? end,
  }) async {
    final db = await database;

    final startValue = start?.toIso8601String();
    final endValue = end?.toIso8601String();

    Future<int> sumTable(String table) async {
      final isOrders = table == 'orders';

      final dateExpression = isOrders
          ? 'COALESCE(launched_at, created_at)'
          : 'created_at';

      final statusFilter = isOrders ? "AND status = 'LANCADO'" : '';

      final result = await db.rawQuery(
        '''
        SELECT COALESCE(SUM(amount_cents), 0) AS total
        FROM $table
        WHERE (? IS NULL OR $dateExpression >= ?)
          AND (? IS NULL OR $dateExpression <= ?)
          $statusFilter
        ''',
        [startValue, startValue, endValue, endValue],
      );

      return (result.first['total'] as num).toInt();
    }

    final orders = await sumTable('orders');
    final bonuses = await sumTable('bonuses');
    final rewards = await sumTable('rewards');
    final withdrawals = await sumTable('withdrawals');

    return {
      'orders': orders,
      'bonuses': bonuses,
      'rewards': rewards,
      'withdrawals': withdrawals,
      'balance': orders + bonuses + rewards - withdrawals,
    };
  }

  // METAS FINANCEIRAS

  Future<Map<String, int>> getFinancialGoals() async {
    final db = await database;

    final rows = await db.query(
      'financial_goals',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );

    if (rows.isEmpty) {
      return {'daily': 0, 'weekly': 0, 'monthly': 0};
    }

    final row = rows.first;

    return {
      'daily': (row['daily_goal_cents'] as num).toInt(),
      'weekly': (row['weekly_goal_cents'] as num).toInt(),
      'monthly': (row['monthly_goal_cents'] as num).toInt(),
    };
  }

  Future<void> saveFinancialGoals({
    required int dailyCents,
    required int weeklyCents,
    required int monthlyCents,
    String weeklyMode = 'manual',
    String monthlyMode = 'manual',
  }) async {
    if (dailyCents < 0 || weeklyCents < 0 || monthlyCents < 0) {
      throw ArgumentError('As metas não podem ser negativas.');
    }
    if (!const ['manual', 'auto'].contains(weeklyMode) ||
        !const ['manual', 'auto'].contains(monthlyMode)) {
      throw ArgumentError('Modo de meta inválido.');
    }

    final db = await database;

    await db.insert('financial_goals', {
      'id': 1,
      'daily_goal_cents': dailyCents,
      'weekly_goal_cents': weeklyCents,
      'monthly_goal_cents': monthlyCents,
      'weekly_goal_mode': weeklyMode,
      'monthly_goal_mode': monthlyMode,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, String>> getFinancialGoalModes() async {
    final db = await database;
    final rows = await db.query(
      'financial_goals',
      columns: ['weekly_goal_mode', 'monthly_goal_mode'],
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );
    if (rows.isEmpty) return {'weekly': 'manual', 'monthly': 'manual'};
    return {
      'weekly': rows.first['weekly_goal_mode'] as String? ?? 'manual',
      'monthly': rows.first['monthly_goal_mode'] as String? ?? 'manual',
    };
  }

  Future<List<int>> getWorkingWeekdays() async {
    final db = await database;
    final rows = await db.query(
      'work_schedule_settings',
      columns: ['working_weekdays'],
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );
    if (rows.isEmpty) return [1, 2, 3, 4, 5, 6];

    try {
      final decoded = jsonDecode(rows.first['working_weekdays'] as String);
      if (decoded is! List) return [1, 2, 3, 4, 5, 6];
      final values =
          decoded
              .whereType<num>()
              .map((value) => value.toInt())
              .toSet()
              .toList()
            ..sort();
      if (values.isEmpty || values.any((value) => value < 1 || value > 7)) {
        return [1, 2, 3, 4, 5, 6];
      }
      return values;
    } catch (_) {
      return [1, 2, 3, 4, 5, 6];
    }
  }

  Future<void> saveWorkingWeekdays(List<int> weekdays) async {
    final normalized = weekdays.toSet().toList()..sort();
    if (normalized.isEmpty || normalized.any((day) => day < 1 || day > 7)) {
      throw ArgumentError('Selecione pelo menos um dia válido da semana.');
    }
    final db = await database;
    await db.insert('work_schedule_settings', {
      'id': 1,
      'working_weekdays': jsonEncode(normalized),
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, Map<String, Object?>>> getWorkdayOverrides({
    required DateTime start,
    required DateTime end,
  }) async {
    final db = await database;
    final startKey =
        '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    final endKey =
        '${end.year.toString().padLeft(4, '0')}-${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}';
    final rows = await db.query(
      'workday_overrides',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startKey, endKey],
      orderBy: 'date_key',
    );
    return {
      for (final row in rows)
        row['date_key'] as String: Map<String, Object?>.from(row),
    };
  }

  Future<void> saveWorkdayOverride({
    required DateTime date,
    required bool isWorkingDay,
    String? holidayName,
    bool holidayConfirmed = false,
    String? note,
  }) async {
    final db = await database;
    final key =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await db.insert('workday_overrides', {
      'date_key': key,
      'is_working_day': isWorkingDay ? 1 : 0,
      'holiday_name': holidayName,
      'holiday_confirmed': holidayConfirmed ? 1 : 0,
      'note': note,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteWorkdayOverride(DateTime date) async {
    final db = await database;
    final key =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await db.delete(
      'workday_overrides',
      where: 'date_key = ?',
      whereArgs: [key],
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
