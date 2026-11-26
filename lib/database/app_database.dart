import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/order_model.dart';
import '../models/bonus_model.dart';
import '../models/withdrawal_model.dart';

class AppDatabase {
  AppDatabase._internal();

  static final AppDatabase instance = AppDatabase._internal();

  Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final basePath = await getDatabasesPath();
    final databasePath = p.join(basePath, 'notile_cash.db');

    return openDatabase(
      databasePath,
      version: 5,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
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
          // A coluna pode existir em bancos criados por versoes anteriores.
          // Verificar antes de executar ALTER TABLE evita duplicidade.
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
      },
    );
  }

  Future<void> _createTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_number TEXT NOT NULL UNIQUE,
        code TEXT NOT NULL CHECK(
          length(code) = 4 AND code NOT GLOB '*[^0-9]*'
        ),
        amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
        created_at TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'PENDENTE'
          CHECK(status IN ('PENDENTE', 'LANCADO')),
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

    await db.execute(
      'CREATE INDEX idx_bonuses_created_at ON bonuses(created_at)',
    );

    await db.execute('CREATE INDEX idx_bonuses_order_id ON bonuses(order_id)');

    await db.execute(
      'CREATE INDEX idx_withdrawals_created_at ON withdrawals(created_at)',
    );

    await _createOrderEvents(db);
    await _createFinancialGoalsTable(db);
  }

  Future<void> _createFinancialGoalsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS financial_goals (
        id INTEGER PRIMARY KEY CHECK(id = 1),
        daily_goal_cents INTEGER NOT NULL DEFAULT 0 CHECK(daily_goal_cents >= 0),
        weekly_goal_cents INTEGER NOT NULL DEFAULT 0 CHECK(weekly_goal_cents >= 0),
        monthly_goal_cents INTEGER NOT NULL DEFAULT 0 CHECK(monthly_goal_cents >= 0),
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

  Future<bool> orderExists(String orderNumber) async {
    final db = await database;

    final normalized = OrderModel.normalizeOrderNumber(orderNumber);

    final result = await db.query(
      'orders',
      columns: ['id'],
      where: 'order_number = ?',
      whereArgs: [normalized],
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

      if (previousStatus == 'LANCADO') return 0;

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
  }) async {
    if (dailyCents < 0 || weeklyCents < 0 || monthlyCents < 0) {
      throw ArgumentError('As metas nao podem ser negativas.');
    }

    final db = await database;

    await db.insert('financial_goals', {
      'id': 1,
      'daily_goal_cents': dailyCents,
      'weekly_goal_cents': weeklyCents,
      'monthly_goal_cents': monthlyCents,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
