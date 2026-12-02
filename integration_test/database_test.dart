import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:notile_cash/database/app_database.dart';
import 'package:notile_cash/models/order_model.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Validacao real do SQLite no Android', (tester) async {
    final repository = AppDatabase.instance;
    final insertedIds = <int>[];

    try {
      final schemaDatabase = await repository.database;

      final versionRows = await schemaDatabase.rawQuery('PRAGMA user_version');
      expect(versionRows, isNotEmpty);
      expect(
        (versionRows.first.values.first as num).toInt(),
        AppDatabase.schemaVersion,
      );

      final tableRows = await schemaDatabase.rawQuery('''
        SELECT name FROM sqlite_master
        WHERE type = 'table' AND name NOT LIKE 'sqlite_%'
      ''');
      final tableNames = tableRows.map((row) => row['name'].toString()).toSet();

      expect(
        tableNames,
        containsAll(['work_schedule_settings', 'workday_overrides']),
      );

      final goalColumns = await schemaDatabase.rawQuery(
        'PRAGMA table_info(financial_goals)',
      );
      final goalColumnNames = goalColumns
          .map((row) => row['name'].toString())
          .toSet();

      expect(
        goalColumnNames,
        containsAll(['weekly_goal_mode', 'monthly_goal_mode']),
      );

      final overridesColumns = await schemaDatabase.rawQuery(
        'PRAGMA table_info(workday_overrides)',
      );
      final overrideColumnNames = overridesColumns
          .map((row) => row['name'].toString())
          .toSet();

      expect(
        overrideColumnNames,
        containsAll([
          'date_key',
          'is_working_day',
          'holiday_name',
          'holiday_confirmed',
          'note',
          'updated_at',
        ]),
      );

      final before = await repository.getFinancialSummary();
      final initialBalance = before['balance']!;

      final nonce = DateTime.now().microsecondsSinceEpoch;
      final orderNumber = 'TEST-$nonce';

      final order = OrderModel(
        orderNumber: orderNumber,
        amountCents: 1234,
        createdAt: DateTime.now(),
        notes: 'Registro temporario de validacao',
      );

      // 1. Cadastro
      final firstId = await repository.insertOrder(order);
      insertedIds.add(firstId);

      expect(firstId, greaterThan(0));
      expect(
        await repository.orderExists(orderNumber, createdAt: order.createdAt),
        isTrue,
      );

      // 2. Consulta
      final orders = await repository.getOrders();
      final saved = orders.firstWhere((item) => item.id == firstId);

      expect(saved.code, order.code);
      expect(saved.amountCents, 1234);
      expect(saved.status, 'PENDENTE');

      // 3. Impedir o mesmo número completo na mesma data local.
      var duplicateRejected = false;

      try {
        await repository.insertOrder(order);
      } on DatabaseException {
        duplicateRejected = true;
      }

      expect(duplicateRejected, isTrue);

      // 4. Permitir o mesmo número completo em outro dia.
      final nextDay = DateTime(
        order.createdAt.year,
        order.createdAt.month,
        order.createdAt.day + 1,
      );
      final nextDayOrder = OrderModel(
        orderNumber: orderNumber,
        amountCents: 500,
        createdAt: nextDay,
      );
      final nextDayId = await repository.insertOrder(nextDayOrder);
      insertedIds.add(nextDayId);
      expect(nextDayId, greaterThan(0));

      // 5. Permitir outro número completo com o mesmo sufixo no mesmo dia.
      final secondOrder = OrderModel(
        orderNumber: 'OUTRO-$nonce',
        amountCents: 750,
        createdAt: DateTime.now(),
      );

      final secondId = await repository.insertOrder(secondOrder);
      insertedIds.add(secondId);

      expect(secondOrder.code, order.code);
      expect(secondId, greaterThan(0));

      // 5. Persistência depois de fechar e reabrir a conexão
      await repository.close();

      final reopenedOrders = await repository.getOrders();

      expect(reopenedOrders.any((item) => item.id == firstId), isTrue);

      // 7. O pedido nao pode ser lancado antes da conferencia.
      expect(await repository.markOrderAsLaunched(firstId), 0);
      expect(await repository.markOrderAsChecked(firstId), 1);

      final checkedOrders = await repository.getOrders(status: 'CONFERIDO');
      final checked = checkedOrders.firstWhere((item) => item.id == firstId);
      expect(checked.status, 'CONFERIDO');
      expect(checked.launchedAt, isNull);

      // 8. Lancar somente depois de conferido.
      expect(await repository.markOrderAsLaunched(firstId), 1);
      final launchedOrders = await repository.getOrders(status: 'LANCADO');
      final launched = launchedOrders.firstWhere((item) => item.id == firstId);
      expect(launched.launchedAt, isNotNull);
      expect(await repository.markOrderAsLaunched(firstId), 0);

      // Receita entra apenas enquanto o pedido estiver LANCADO.
      final launchedSummary = await repository.getFinancialSummary();
      expect(launchedSummary['balance'], initialBalance + 1234);

      // 9. Reverter preservando o evento e retirando do saldo realizado.
      expect(await repository.markOrderAsPending(firstId), 1);
      final pendingOrders = await repository.getOrders(status: 'PENDENTE');
      final pending = pendingOrders.firstWhere((item) => item.id == firstId);
      expect(pending.status, 'PENDENTE');
      expect(pending.launchedAt, isNull);

      final events = await repository.getOrderEvents(firstId);
      expect(
        events.map((event) => event['event_type']),
        containsAll(['CRIADO', 'CONFERIDO', 'LANCADO', 'REVERTIDO']),
      );

      final revertedSummary = await repository.getFinancialSummary();
      expect(revertedSummary['balance'], initialBalance);

      // 9. Consultar as demais tabelas
      await repository.getBonuses();
      await repository.getRewards();
      await repository.getWithdrawals();

      // 10. Conferir que os pedidos ainda nao lancados nao compoem o saldo
      final current = await repository.getFinancialSummary();

      expect(current['balance'], initialBalance);

      // 11. Excluir segundo pedido
      expect(await repository.deleteOrder(secondId), 1);

      insertedIds.remove(secondId);

      final afterSecondDeletion = await repository.getFinancialSummary();

      expect(afterSecondDeletion['balance'], initialBalance);

      // 12. Excluir primeiro pedido
      expect(await repository.deleteOrder(firstId), 1);

      insertedIds.remove(firstId);

      // 13. Excluir pedido de dia diferente e conferir saldo original
      expect(await repository.deleteOrder(nextDayId), 1);
      insertedIds.remove(nextDayId);
      final restored = await repository.getFinancialSummary();

      expect(restored['balance'], initialBalance);
    } finally {
      // Limpar todos os registros temporarios
      for (final id in insertedIds) {
        await repository.deleteOrder(id);
      }

      await repository.close();
    }
  });
}
