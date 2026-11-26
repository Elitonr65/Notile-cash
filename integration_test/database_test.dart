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
      expect(await repository.orderExists(orderNumber), isTrue);

      // 2. Consulta
      final orders = await repository.getOrders();
      final saved = orders.firstWhere((item) => item.id == firstId);

      expect(saved.code, order.code);
      expect(saved.amountCents, 1234);
      expect(saved.status, 'PENDENTE');

      // 3. Impedir duplicidade do numero completo
      var duplicateRejected = false;

      try {
        await repository.insertOrder(order);
      } on DatabaseException {
        duplicateRejected = true;
      }

      expect(duplicateRejected, isTrue);

      // 4. Permitir outro pedido com os mesmos quatro digitos
      final secondOrder = OrderModel(
        orderNumber: 'OUTRO-$nonce',
        amountCents: 750,
        createdAt: DateTime.now(),
      );

      final secondId = await repository.insertOrder(secondOrder);
      insertedIds.add(secondId);

      expect(secondOrder.code, order.code);
      expect(secondId, greaterThan(0));

      // 5. Persistencia depois de fechar e reabrir a conexao
      await repository.close();

      final reopenedOrders = await repository.getOrders();

      expect(reopenedOrders.any((item) => item.id == firstId), isTrue);

      // 6. Marcar como lancado
      expect(await repository.markOrderAsLaunched(firstId), 1);

      final launchedOrders = await repository.getOrders(status: 'LANCADO');

      final launched = launchedOrders.firstWhere((item) => item.id == firstId);

      expect(launched.launchedAt, isNotNull);

      // Impedir segunda marcacao
      expect(await repository.markOrderAsLaunched(firstId), 0);

      // 7. Retornar para pendente
      expect(await repository.markOrderAsPending(firstId), 1);

      final pendingOrders = await repository.getOrders(status: 'PENDENTE');

      final pending = pendingOrders.firstWhere((item) => item.id == firstId);

      expect(pending.status, 'PENDENTE');
      expect(pending.launchedAt, isNull);

      // 8. Consultar as demais tabelas
      await repository.getBonuses();
      await repository.getRewards();
      await repository.getWithdrawals();

      // 9. Conferir saldo dos dois pedidos
      final current = await repository.getFinancialSummary();

      expect(current['balance'], initialBalance + 1984);

      // 10. Excluir segundo pedido
      expect(await repository.deleteOrder(secondId), 1);

      insertedIds.remove(secondId);

      final afterSecondDeletion = await repository.getFinancialSummary();

      expect(afterSecondDeletion['balance'], initialBalance + 1234);

      // 11. Excluir primeiro pedido
      expect(await repository.deleteOrder(firstId), 1);

      insertedIds.remove(firstId);

      // 12. Saldo original restaurado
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
