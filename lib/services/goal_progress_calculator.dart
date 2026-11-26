import '../models/order_model.dart';
import '../models/bonus_model.dart';

class GoalProgressSnapshot {
  final int dailyIncomeCents;
  final int weeklyIncomeCents;
  final int monthlyIncomeCents;

  final String dailyPeriodKey;
  final String weeklyPeriodKey;
  final String monthlyPeriodKey;

  const GoalProgressSnapshot({
    required this.dailyIncomeCents,
    required this.weeklyIncomeCents,
    required this.monthlyIncomeCents,
    required this.dailyPeriodKey,
    required this.weeklyPeriodKey,
    required this.monthlyPeriodKey,
  });
}

class GoalProgressCalculator {
  static GoalProgressSnapshot calculate({
    required DateTime now,
    required List<OrderModel> orders,
    required List<BonusModel> bonuses,
    required List<RewardModel> rewards,
  }) {
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));

    final weekStart = todayStart.subtract(
      Duration(days: todayStart.weekday - 1),
    );
    final nextWeekStart = weekStart.add(const Duration(days: 7));

    final monthStart = DateTime(now.year, now.month, 1);
    final nextMonthStart = DateTime(now.year, now.month + 1, 1);

    return GoalProgressSnapshot(
      dailyIncomeCents: _sumIncome(
        start: todayStart,
        end: tomorrowStart,
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
      ),
      weeklyIncomeCents: _sumIncome(
        start: weekStart,
        end: nextWeekStart,
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
      ),
      monthlyIncomeCents: _sumIncome(
        start: monthStart,
        end: nextMonthStart,
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
      ),
      dailyPeriodKey: _dateKey(todayStart),
      weeklyPeriodKey: _dateKey(weekStart),
      monthlyPeriodKey: _dateKey(monthStart),
    );
  }

  static int _sumIncome({
    required DateTime start,
    required DateTime end,
    required List<OrderModel> orders,
    required List<BonusModel> bonuses,
    required List<RewardModel> rewards,
  }) {
    var total = 0;

    // Pedidos pendentes não representam ganhos.
    // Para pedidos lançados, considera a data do lançamento.
    for (final order in orders) {
      if (order.status != 'LANCADO') continue;

      final effectiveDate = order.launchedAt ?? order.createdAt;

      if (_isWithin(effectiveDate, start, end)) {
        total += order.amountCents;
      }
    }

    for (final bonus in bonuses) {
      if (_isWithin(bonus.createdAt, start, end)) {
        total += bonus.amountCents;
      }
    }

    for (final reward in rewards) {
      if (_isWithin(reward.createdAt, start, end)) {
        total += reward.amountCents;
      }
    }

    // Saques não entram no cálculo das metas de ganhos.
    return total;
  }

  static bool _isWithin(DateTime value, DateTime start, DateTime end) {
    return !value.isBefore(start) && value.isBefore(end);
  }

  static String _dateKey(DateTime date) {
    final year = date.year.toString();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year$month$day';
  }
}
