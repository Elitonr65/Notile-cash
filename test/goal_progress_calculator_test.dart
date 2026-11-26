import 'package:flutter_test/flutter_test.dart';

import 'package:notile_cash/models/order_model.dart';
import 'package:notile_cash/models/bonus_model.dart';
import 'package:notile_cash/services/goal_progress_calculator.dart';

void main() {
  group('GoalProgressCalculator', () {
    final now = DateTime(2026, 11, 26, 15, 30);

    final orders = <OrderModel>[
      // Pedido lançado hoje, mesmo tendo sido cadastrado antes.
      OrderModel(
        id: 1,
        orderNumber: 'ORD-1001',
        amountCents: 5000,
        createdAt: DateTime(2026, 11, 20, 10),
        launchedAt: DateTime(2026, 11, 26, 9),
        status: 'LANCADO',
      ),

      // Pedido lançado na quarta-feira: entra na semana e no mês.
      OrderModel(
        id: 2,
        orderNumber: 'ORD-1002',
        amountCents: 4000,
        createdAt: DateTime(2026, 11, 24, 10),
        launchedAt: DateTime(2026, 11, 25, 10),
        status: 'LANCADO',
      ),

      // Pedido pendente: não deve contar como ganho.
      OrderModel(
        id: 3,
        orderNumber: 'ORD-1003',
        amountCents: 90000,
        createdAt: DateTime(2026, 11, 26, 10),
        status: 'PENDENTE',
      ),

      // Pedido lançado no domingo anterior: entra apenas no mês.
      OrderModel(
        id: 4,
        orderNumber: 'ORD-1004',
        amountCents: 7000,
        createdAt: DateTime(2026, 11, 22, 10),
        status: 'LANCADO',
      ),
    ];

    final bonuses = <BonusModel>[
      BonusModel(
        id: 1,
        description: 'Bônus de hoje',
        amountCents: 2000,
        category: 'Geral',
        createdAt: DateTime(2026, 11, 26, 11),
      ),
      BonusModel(
        id: 2,
        description: 'Bônus da semana anterior',
        amountCents: 1000,
        category: 'Geral',
        createdAt: DateTime(2026, 11, 21, 11),
      ),
    ];

    final rewards = <RewardModel>[
      RewardModel(
        id: 1,
        description: 'Recompensa de hoje',
        amountCents: 3000,
        createdAt: DateTime(2026, 11, 26, 12),
      ),
    ];

    test('contabiliza ganhos diários, semanais e mensais', () {
      final result = GoalProgressCalculator.calculate(
        now: now,
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
      );

      expect(result.dailyIncomeCents, 10000);
      expect(result.weeklyIncomeCents, 14000);
      expect(result.monthlyIncomeCents, 22000);
    });

    test('usa segunda-feira como início da semana', () {
      final result = GoalProgressCalculator.calculate(
        now: now,
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
      );

      expect(result.weeklyPeriodKey, '20261123');
    });

    test('gera identificadores de períodos corretos', () {
      final result = GoalProgressCalculator.calculate(
        now: now,
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
      );

      expect(result.dailyPeriodKey, '20261126');
      expect(result.weeklyPeriodKey, '20261123');
      expect(result.monthlyPeriodKey, '20261101');
    });

    test('pedido pendente não entra na soma de ganhos', () {
      final onlyPending = [
        OrderModel(
          id: 10,
          orderNumber: 'ORD-1010',
          amountCents: 100000,
          createdAt: now,
          status: 'PENDENTE',
        ),
      ];

      final result = GoalProgressCalculator.calculate(
        now: now,
        orders: onlyPending,
        bonuses: const [],
        rewards: const [],
      );

      expect(result.dailyIncomeCents, 0);
      expect(result.weeklyIncomeCents, 0);
      expect(result.monthlyIncomeCents, 0);
    });
  });
}
