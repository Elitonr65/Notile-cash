import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../services/goal_notification_service.dart';
import '../../services/work_schedule_calculator.dart';
import '../../theme/app_colors.dart';
import 'work_schedule_calendar_screen.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  final TextEditingController _dailyController = TextEditingController();
  final TextEditingController _weeklyController = TextEditingController();
  final TextEditingController _monthlyController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _alertsEnabled = false;
  String _weeklyMode = 'manual';
  String _monthlyMode = 'manual';
  List<int> _workingWeekdays = List<int>.from(
    WorkScheduleCalculator.defaultWorkingWeekdays,
  );
  Map<String, Map<String, Object?>> _workdayOverrides = {};

  String? _loadError;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _loadGoals();
  }

  @override
  void dispose() {
    _dailyController.dispose();
    _weeklyController.dispose();
    _monthlyController.dispose();
    super.dispose();
  }

  Future<void> _loadGoals() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }

    try {
      final db = AppDatabase.instance;
      final goals = await db.getFinancialGoals();
      final modes = await db.getFinancialGoalModes();
      final weekdays = await db.getWorkingWeekdays();
      final alertsEnabled = await GoalNotificationService.instance
          .areAlertsEnabled();

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekStart = today.subtract(Duration(days: today.weekday - 1));
      final weekEnd = weekStart.add(const Duration(days: 7));
      final monthStart = DateTime(now.year, now.month, 1);
      final monthEnd = DateTime(now.year, now.month + 1, 1);
      final rangeStart = weekStart.isBefore(monthStart)
          ? weekStart
          : monthStart;
      final rangeEnd = weekEnd.isAfter(monthEnd) ? weekEnd : monthEnd;
      final overrides = await db.getWorkdayOverrides(
        start: rangeStart,
        end: rangeEnd.subtract(const Duration(days: 1)),
      );

      if (!mounted) {
        return;
      }
      _dailyController.text = _formatInputCents(goals['daily'] ?? 0);
      _weeklyController.text = _formatInputCents(goals['weekly'] ?? 0);
      _monthlyController.text = _formatInputCents(goals['monthly'] ?? 0);

      setState(() {
        _workingWeekdays = weekdays;
        _workdayOverrides = overrides;
        _weeklyMode = modes['weekly'] ?? 'manual';
        _monthlyMode = modes['monthly'] ?? 'manual';
        _alertsEnabled = alertsEnabled;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadError = 'Não foi possível carregar as metas: $error';
      });
    }
  }

  String _formatInputCents(int cents) {
    final whole = (cents ~/ 100).toString();
    final formattedWhole = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final decimals = (cents % 100).toString().padLeft(2, '0');
    return '$formattedWhole,$decimals';
  }

  String _formatCurrency(int cents) => 'R\$ ${_formatInputCents(cents)}';

  int? _parseCents(String input) {
    var normalized = input.trim().replaceAll('R\$', '').replaceAll(' ', '');
    if (normalized.isEmpty) {
      return null;
    }
    if (normalized.contains(',')) {
      normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
    } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(normalized)) {
      normalized = normalized.replaceAll('.', '');
    }
    final amount = double.tryParse(normalized);
    if (amount == null || !amount.isFinite || amount < 0) {
      return null;
    }
    return (amount * 100).round();
  }

  int get _dailyCents => _parseCents(_dailyController.text) ?? 0;

  int _workingDaysInCurrentWeek() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(Duration(days: today.weekday - 1));
    return WorkScheduleCalculator.countWorkingDays(
      start: start,
      endExclusive: start.add(const Duration(days: 7)),
      workingWeekdays: _workingWeekdays,
      overrides: _workdayOverrides,
    );
  }

  int _workingDaysInCurrentMonth() {
    final now = DateTime.now();
    return WorkScheduleCalculator.countWorkingDays(
      start: DateTime(now.year, now.month, 1),
      endExclusive: DateTime(now.year, now.month + 1, 1),
      workingWeekdays: _workingWeekdays,
      overrides: _workdayOverrides,
    );
  }

  int get _weeklyAutomaticCents => _dailyCents * _workingDaysInCurrentWeek();
  int get _monthlyAutomaticCents => _dailyCents * _workingDaysInCurrentMonth();

  Future<void> _reloadSchedule() async {
    final db = AppDatabase.instance;
    final weekdays = await db.getWorkingWeekdays();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 1);
    final rangeStart = weekStart.isBefore(monthStart) ? weekStart : monthStart;
    final rangeEnd = weekEnd.isAfter(monthEnd) ? weekEnd : monthEnd;
    final overrides = await db.getWorkdayOverrides(
      start: rangeStart,
      end: rangeEnd.subtract(const Duration(days: 1)),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _workingWeekdays = weekdays;
      _workdayOverrides = overrides;
    });
  }

  Future<void> _openWorkCalendar() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const WorkScheduleCalendarScreen()),
    );
    // Recarrega somente a agenda para nao descartar metas ainda nao salvas.
    if (mounted) {
      await _reloadSchedule();
    }
  }

  Future<void> _saveGoals() async {
    if (_saving) {
      return;
    }

    final daily = _parseCents(_dailyController.text);
    final weekly = _parseCents(_weeklyController.text);
    final monthly = _parseCents(_monthlyController.text);

    if (daily == null || weekly == null || monthly == null) {
      setState(() {
        _validationError =
            'Informe valores válidos e não negativos nos campos de metas.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _validationError = null;
    });

    try {
      await AppDatabase.instance.saveFinancialGoals(
        dailyCents: daily,
        weeklyCents: weekly,
        monthlyCents: monthly,
        weeklyMode: _weeklyMode,
        monthlyMode: _monthlyMode,
      );
      await GoalNotificationService.instance.checkGoalsAndNotify();

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Metas financeiras salvas no dispositivo.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _validationError = 'Não foi possível salvar as metas: $error',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _setAlertsEnabled(bool enabled) async {
    final active = await GoalNotificationService.instance.setAlertsEnabled(
      enabled,
    );
    if (!mounted) {
      return;
    }
    setState(() => _alertsEnabled = active);
    final message = !enabled
        ? 'Alertas de metas desativados.'
        : active
        ? 'Alertas de metas ativados neste dispositivo.'
        : 'Permissão não concedida. Verifique as notificações nas configurações do Android.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Widget _goalField({
    required String title,
    required String description,
    required IconData icon,
    required TextEditingController controller,
    bool enabled = true,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.10)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 23),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: controller,
              enabled: enabled,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Valor da meta',
                prefixText: 'R\$ ',
                hintText: '0,00',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: enabled
                    ? const Color(0xFFF4F7FC)
                    : const Color(0xFFEFF1F5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeSwitch({
    required String title,
    required String subtitle,
    required bool automatic,
    required ValueChanged<bool> onChanged,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      child: SwitchListTile(
        value: automatic,
        onChanged: _saving ? null : onChanged,
        activeThumbColor: AppColors.primary,
        title: Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            fontSize: 11,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _automaticPreview(
    String title,
    int amount,
    String detail,
    IconData icon,
  ) {
    return Card(
      color: AppColors.primary.withValues(alpha: 0.06),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.textSecondary,
          ),
        ),
        subtitle: Text(
          detail,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        trailing: Text(
          _formatCurrency(amount),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _scheduleCard() {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.10)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(
          Icons.calendar_month_rounded,
          color: AppColors.primary,
          size: 28,
        ),
        title: const Text(
          'Agenda de trabalho',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Text(
          '${_workingWeekdays.length} dia(s) habitual(is) por semana. ${_workingDaysInCurrentMonth()} dia(s) programado(s) neste mês.',
          style: const TextStyle(
            fontSize: 11,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.primary,
        ),
        onTap: _saving ? null : _openWorkCalendar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Metas financeiras',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 42,
                        color: AppColors.error,
                      ),
                      const SizedBox(height: 12),
                      Text(_loadError!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _loadGoals,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                ),
              )
            : LayoutBuilder(
                builder: (context, _) => Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.flag_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                                SizedBox(height: 13),
                                Text(
                                  'Planeje seus resultados',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 7),
                                Text(
                                  'Defina seus objetivos de ganhos e acompanhe sua evolução conforme seus dias reais de trabalho.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            'CONFIGURACAO DAS METAS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _goalField(
                            title: 'Meta diária',
                            description:
                                'Objetivo de ganhos em cada dia programado como trabalho.',
                            icon: Icons.today_rounded,
                            controller: _dailyController,
                          ),
                          const SizedBox(height: 14),
                          _scheduleCard(),
                          const SizedBox(height: 14),
                          _modeSwitch(
                            title: 'Meta semanal automática',
                            subtitle:
                                'Calcula a meta diária multiplicada pelos dias de trabalho desta semana.',
                            automatic: _weeklyMode == 'auto',
                            onChanged: (value) => setState(
                              () => _weeklyMode = value ? 'auto' : 'manual',
                            ),
                          ),
                          const SizedBox(height: 9),
                          if (_weeklyMode == 'auto')
                            _automaticPreview(
                              'Meta semanal calculada',
                              _weeklyAutomaticCents,
                              '${_workingDaysInCurrentWeek()} dia(s) programado(s) x ${_formatCurrency(_dailyCents)}',
                              Icons.date_range_rounded,
                            )
                          else
                            _goalField(
                              title: 'Meta semanal',
                              description:
                                  'Objetivo de ganhos durante a semana. Definição manual.',
                              icon: Icons.date_range_rounded,
                              controller: _weeklyController,
                            ),
                          const SizedBox(height: 14),
                          _modeSwitch(
                            title: 'Meta mensal automática',
                            subtitle:
                                'Calcula a meta diária multiplicada pelos dias de trabalho deste mes.',
                            automatic: _monthlyMode == 'auto',
                            onChanged: (value) => setState(
                              () => _monthlyMode = value ? 'auto' : 'manual',
                            ),
                          ),
                          const SizedBox(height: 9),
                          if (_monthlyMode == 'auto')
                            _automaticPreview(
                              'Meta mensal calculada',
                              _monthlyAutomaticCents,
                              '${_workingDaysInCurrentMonth()} dia(s) programado(s) x ${_formatCurrency(_dailyCents)}',
                              Icons.calendar_month_rounded,
                            )
                          else
                            _goalField(
                              title: 'Meta mensal',
                              description:
                                  'Objetivo total de ganhos no mês. Definição manual.',
                              icon: Icons.calendar_month_rounded,
                              controller: _monthlyController,
                            ),
                          const SizedBox(height: 14),
                          Card(
                            color: Colors.white,
                            elevation: 0,
                            margin: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(
                                color: AppColors.primary.withValues(
                                  alpha: 0.10,
                                ),
                              ),
                            ),
                            child: SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              secondary: const Icon(
                                Icons.notifications_active_outlined,
                                color: AppColors.primary,
                                size: 26,
                              ),
                              title: const Text(
                                'Alertas de metas',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: const Text(
                                'Receba uma notificação quando atingir suas metas diária, semanal ou mensal.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  height: 1.4,
                                ),
                              ),
                              value: _alertsEnabled,
                              activeThumbColor: AppColors.primary,
                              onChanged: _saving ? null : _setAlertsEnabled,
                            ),
                          ),
                          if (_validationError != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              _validationError!,
                              style: const TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          SizedBox(
                            height: 54,
                            child: FilledButton.icon(
                              onPressed: _saving ? null : _saveGoals,
                              icon: _saving
                                  ? const SizedBox(
                                      width: 19,
                                      height: 19,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: Text(
                                _saving ? 'Salvando...' : 'Salvar metas',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'A agenda e as metas ficam armazenadas localmente no dispositivo. As metas automáticas sao recalculadas conforme os dias de trabalho configurados.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
