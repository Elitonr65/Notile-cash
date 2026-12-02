import 'package:flutter_test/flutter_test.dart';
import 'package:notile_cash/models/order_model.dart';

void main() {
  group('Identificação dos pedidos', () {
    test('extrai os quatro últimos dígitos numéricos', () {
      final order = OrderModel(
        orderNumber: '1000025712659-FSU',
        amountCents: 1198,
        createdAt: DateTime(2026, 11, 25),
      );

      expect(order.code, '2659');
    });

    test('aceita dois números diferentes com o mesmo sufixo', () {
      final first = OrderModel(
        orderNumber: '1000025712659-FSU',
        amountCents: 1198,
        createdAt: DateTime(2026, 11, 25),
      );

      final second = OrderModel(
        orderNumber: '2000025712659-FSU',
        amountCents: 750,
        createdAt: DateTime(2026, 11, 25),
      );

      expect(first.code, second.code);
      expect(first.orderNumber, isNot(second.orderNumber));
    });

    test('rejeita número com menos de quatro dígitos', () {
      expect(
        () => OrderModel(
          orderNumber: '123',
          amountCents: 500,
          createdAt: DateTime(2026, 11, 25),
        ),
        throwsArgumentError,
      );
    });

    test('rejeita valor igual a zero', () {
      expect(
        () => OrderModel(
          orderNumber: '123456',
          amountCents: 0,
          createdAt: DateTime(2026, 11, 25),
        ),
        throwsArgumentError,
      );
    });

    test('normaliza espaços e letras para comparação', () {
      final order = OrderModel(
        orderNumber: ' 1000025712659-fsu ',
        amountCents: 1198,
        createdAt: DateTime(2026, 11, 25),
      );

      expect(order.orderNumber, '1000025712659-FSU');
      expect(order.code, '2659');
    });

    test('dateKey preserva a data do calendario local', () {
      expect(OrderModel.dateKey(DateTime(2026, 11, 25, 23, 59)), '2026-11-25');
    });

    test('aceita pedido no estado CONFERIDO', () {
      final order = OrderModel(
        orderNumber: '12345678',
        amountCents: 1000,
        createdAt: DateTime(2026, 11, 25),
        status: 'CONFERIDO',
      );

      expect(order.status, 'CONFERIDO');
    });
    test('converte valores para centavos sem arredondamento', () {
      final order = OrderModel(
        orderNumber: '123456',
        amountCents: 1198,
        createdAt: DateTime(2026, 11, 25),
      );

      expect(order.amount, 11.98);
    });
  });
}
