import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import 'goal_progress_calculator.dart';
import 'work_schedule_calculator.dart';

class GoalNotificationService {
  GoalNotificationService._();

  static final GoalNotificationService instance = GoalNotificationService._();

  static const String _alertsEnabledKey = 'notile_cash_goal_alerts_enabled';

  static const String _dailyPeriodKey = 'notile_cash_goal_alert_daily';
  static const String _weeklyPeriodKey = 'notile_cash_goal_alert_weekly';
  static const String _monthlyPeriodKey = 'notile_cash_goal_alert_monthly';

  static const String _channelId = 'notile_cash_goal_achievements';

  static const int _dailyNotificationId = 9101;
  static const int _weeklyNotificationId = 9102;
  static const int _monthlyNotificationId = 9103;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<void>? _initialization;

  bool _initialized = false;
  bool _checking = false;
  bool _checkAgain = false;

  Future<void> initialize() {
    if (_initialized) {
      return Future<void>.value();
    }

    return _initialization ??= _initializePlugin();
  }

  Future<void> _initializePlugin() async {
    try {
      await _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notile_cash'),
        ),
      );

      _initialized = true;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<bool> areAlertsEnabled() async {
    return await _preferences.getBool(_alertsEnabledKey) ?? false;
  }

  Future<bool> setAlertsEnabled(bool enabled) async {
    if (!enabled) {
      await _preferences.setBool(_alertsEnabledKey, false);
      return false;
    }

    try {
      await initialize();

      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (android == null) {
        await _preferences.setBool(_alertsEnabledKey, false);
        return false;
      }

      var permissionGranted = await android.areNotificationsEnabled() ?? false;

      // A solicitação de permissão só acontece após a ação do usuário
      // ao ativar o controle na tela de metas.
      if (!permissionGranted) {
        permissionGranted =
            await android.requestNotificationsPermission() ?? false;
      }

      if (!permissionGranted) {
        await _preferences.setBool(_alertsEnabledKey, false);
        return false;
      }

      await _preferences.setBool(_alertsEnabledKey, true);

      // Caso a meta já tenha sido atingida, a checagem ocorre
      // imediatamente após a ativação.
      await checkGoalsAndNotify();

      return true;
    } catch (error) {
      debugPrint('NOTILE CASH | Não foi possível ativar alertas: $error');
      await _preferences.setBool(_alertsEnabledKey, false);
      return false;
    }
  }

  Future<void> checkGoalsAndNotify() async {
    if (_checking) {
      _checkAgain = true;
      return;
    }

    _checking = true;

    try {
      do {
        _checkAgain = false;
        await _evaluateGoals();
      } while (_checkAgain);
    } catch (error) {
      // A falha na notificação nunca deve desfazer uma gravação financeira.
      debugPrint('NOTILE CASH | Falha ao verificar metas: $error');
    } finally {
      _checking = false;
    }
  }

  Future<void> _evaluateGoals() async {
    final enabled = await areAlertsEnabled();

    if (!enabled) return;

    await initialize();

    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    final permissionGranted = await android?.areNotificationsEnabled() ?? false;

    if (!permissionGranted) {
      await _preferences.setBool(_alertsEnabledKey, false);
      return;
    }

    final database = AppDatabase.instance;

    final goals = await database.getFinancialGoals();
    final orders = await database.getOrders();
    final bonuses = await database.getBonuses();
    final rewards = await database.getRewards();

    final now = DateTime.now();

    final progress = GoalProgressCalculator.calculate(
      now: now,
      orders: orders,
      bonuses: bonuses,
      rewards: rewards,
    );

    final goalModes = await database.getFinancialGoalModes();
    final workingWeekdays = await database.getWorkingWeekdays();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final nextWeekStart = weekStart.add(const Duration(days: 7));
    final monthStart = DateTime(now.year, now.month, 1);
    final nextMonthStart = DateTime(now.year, now.month + 1, 1);
    final rangeStart = weekStart.isBefore(monthStart) ? weekStart : monthStart;
    final rangeEnd = nextWeekStart.isAfter(nextMonthStart)
        ? nextWeekStart
        : nextMonthStart;
    final workdayOverrides = await database.getWorkdayOverrides(
      start: rangeStart,
      end: rangeEnd.subtract(const Duration(days: 1)),
    );

    final isWorkingToday = WorkScheduleCalculator.isWorkingDay(
      date: today,
      workingWeekdays: workingWeekdays,
      overrides: workdayOverrides,
    );
    final dailyGoal = goals['daily'] ?? 0;
    final weeklyTarget = goalModes['weekly'] == 'auto'
        ? dailyGoal *
              WorkScheduleCalculator.countWorkingDays(
                start: weekStart,
                endExclusive: nextWeekStart,
                workingWeekdays: workingWeekdays,
                overrides: workdayOverrides,
              )
        : (goals['weekly'] ?? 0);
    final monthlyTarget = goalModes['monthly'] == 'auto'
        ? dailyGoal *
              WorkScheduleCalculator.countWorkingDays(
                start: monthStart,
                endExclusive: nextMonthStart,
                workingWeekdays: workingWeekdays,
                overrides: workdayOverrides,
              )
        : (goals['monthly'] ?? 0);

    await _notifyIfAchieved(
      preferenceKey: _dailyPeriodKey,
      periodKey: progress.dailyPeriodKey,
      notificationId: _dailyNotificationId,
      title: 'Meta diária alcançada!',
      body:
          'Você atingiu ${_formatCents(progress.dailyIncomeCents)} em ganhos hoje. Parabéns!',
      current: progress.dailyIncomeCents,
      target: isWorkingToday ? dailyGoal : 0,
    );

    await _notifyIfAchieved(
      preferenceKey: _weeklyPeriodKey,
      periodKey: progress.weeklyPeriodKey,
      notificationId: _weeklyNotificationId,
      title: 'Meta semanal alcançada!',
      body:
          'Você atingiu ${_formatCents(progress.weeklyIncomeCents)} em ganhos nesta semana. Parabéns!',
      current: progress.weeklyIncomeCents,
      target: weeklyTarget,
    );

    await _notifyIfAchieved(
      preferenceKey: _monthlyPeriodKey,
      periodKey: progress.monthlyPeriodKey,
      notificationId: _monthlyNotificationId,
      title: 'Meta mensal alcançada!',
      body:
          'Você atingiu ${_formatCents(progress.monthlyIncomeCents)} em ganhos neste mês. Parabéns!',
      current: progress.monthlyIncomeCents,
      target: monthlyTarget,
    );
  }

  Future<void> _notifyIfAchieved({
    required String preferenceKey,
    required String periodKey,
    required int notificationId,
    required String title,
    required String body,
    required int current,
    required int target,
  }) async {
    if (target <= 0 || current < target) return;

    final lastNotifiedPeriod = await _preferences.getString(preferenceKey);

    if (lastNotifiedPeriod == periodKey) return;

    const notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'Conquistas de metas',
        channelDescription:
            'Avisos quando suas metas financeiras são alcançadas.',
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_notile_cash',
      ),
    );

    await _notifications.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
    );

    // Marca o período somente depois que o plugin aceitou a notificação.
    await _preferences.setString(preferenceKey, periodKey);
  }

  String _formatCents(int cents) {
    final absolute = cents.abs();
    final whole = (absolute ~/ 100).toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    final decimal = (absolute % 100).toString().padLeft(2, '0');
    final sign = cents < 0 ? '-' : '';

    return 'R\$ $sign$whole,$decimal';
  }
}
