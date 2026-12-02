import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../services/work_schedule_calculator.dart';
import '../../theme/app_colors.dart';

class WorkScheduleCalendarScreen extends StatefulWidget {
  const WorkScheduleCalendarScreen({super.key});

  @override
  State<WorkScheduleCalendarScreen> createState() =>
      _WorkScheduleCalendarScreenState();
}

class _WorkScheduleCalendarScreenState
    extends State<WorkScheduleCalendarScreen> {
  static const _weekdayLabels = [
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sab',
    'Dom',
  ];
  static const _monthNames = [
    'Janeiro',
    'Fevereiro',
    'Março',
    'Abril',
    'Maio',
    'Junho',
    'Julho',
    'Agosto',
    'Setembro',
    'Outubro',
    'Novembro',
    'Dezembro',
  ];

  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  List<int> _workingWeekdays = List<int>.from(
    WorkScheduleCalculator.defaultWorkingWeekdays,
  );
  Map<String, Map<String, Object?>> _overrides = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final db = AppDatabase.instance;
      final weekdays = await db.getWorkingWeekdays();
      final overrides = await _loadMonthOverrides(db);
      if (!mounted) {
        return;
      }
      setState(() {
        _workingWeekdays = weekdays;
        _overrides = overrides;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível carregar a agenda: $error')),
      );
    }
  }

  Future<Map<String, Map<String, Object?>>> _loadMonthOverrides(
    AppDatabase db,
  ) {
    final start = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final end = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0);
    return db.getWorkdayOverrides(start: start, end: end);
  }

  Future<void> _changeMonth(int amount) async {
    setState(() {
      _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + amount,
        1,
      );
      _loading = true;
    });
    try {
      final overrides = await _loadMonthOverrides(AppDatabase.instance);
      if (!mounted) {
        return;
      }
      setState(() {
        _overrides = overrides;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível carregar o mes: $error')),
      );
    }
  }

  Future<void> _toggleWeekday(int weekday, bool selected) async {
    final next = List<int>.from(_workingWeekdays);
    if (selected) {
      if (!next.contains(weekday)) {
        next.add(weekday);
      }
    } else {
      next.remove(weekday);
    }
    if (next.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mantenha pelo menos um dia habitual de trabalho.'),
        ),
      );
      return;
    }

    setState(() {
      _saving = true;
      _workingWeekdays = next..sort();
    });
    try {
      await AppDatabase.instance.saveWorkingWeekdays(_workingWeekdays);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível salvar os dias: $error')),
      );
      await _load();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  List<DateTime?> _calendarDays() {
    final first = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final totalDays = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    final leading = first.weekday - 1;
    final cellCount = ((leading + totalDays + 6) ~/ 7) * 7;
    return List<DateTime?>.generate(cellCount, (index) {
      final day = index - leading + 1;
      if (day < 1 || day > totalDays) {
        return null;
      }
      return DateTime(_visibleMonth.year, _visibleMonth.month, day);
    });
  }

  int get _unconfirmedHolidays {
    var count = 0;
    final totalDays = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    for (var day = 1; day <= totalDays; day++) {
      final date = DateTime(_visibleMonth.year, _visibleMonth.month, day);
      if (WorkScheduleCalculator.holidayName(date) == null) {
        continue;
      }
      final override = _overrides[WorkScheduleCalculator.dateKey(date)];
      if (override == null ||
          (override['holiday_confirmed'] as num? ?? 0) != 1) {
        count++;
      }
    }
    return count;
  }

  Future<void> _editDay(DateTime date) async {
    final holiday = WorkScheduleCalculator.holidayName(date);
    final key = WorkScheduleCalculator.dateKey(date);
    final existing = _overrides[key];
    final current = WorkScheduleCalculator.isWorkingDay(
      date: date,
      workingWeekdays: _workingWeekdays,
      overrides: _overrides,
    );

    final decision = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          holiday ??
              'Configurar dia ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}',
        ),
        content: Text(
          holiday != null
              ? 'Este dia está identificado como feriado nacional. Você vai trabalhar nesta data?'
              : 'Este dia está configurado como ${current ? 'dia de trabalho' : 'folga'}. Deseja alterar a agenda? ',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'cancel'),
            child: const Text('Cancelar'),
          ),
          if (existing != null)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'restore'),
              child: const Text('Restaurar padrao'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'off'),
            child: Text(holiday != null ? 'Não vou trabalhar' : 'Marcar folga'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'work'),
            child: Text(holiday != null ? 'Vou trabalhar' : 'Marcar trabalho'),
          ),
        ],
      ),
    );

    if (decision == null || decision == 'cancel' || !mounted) {
      return;
    }
    setState(() => _saving = true);
    try {
      if (decision == 'restore') {
        await AppDatabase.instance.deleteWorkdayOverride(date);
      } else {
        await AppDatabase.instance.saveWorkdayOverride(
          date: date,
          isWorkingDay: decision == 'work',
          holidayName: holiday,
          holidayConfirmed: holiday != null,
        );
      }
      final refreshed = await _loadMonthOverrides(AppDatabase.instance);
      if (!mounted) {
        return;
      }
      setState(() => _overrides = refreshed);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível salvar a data: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _reviewHolidays() async {
    final totalDays = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    final dates = <DateTime>[];
    for (var day = 1; day <= totalDays; day++) {
      final date = DateTime(_visibleMonth.year, _visibleMonth.month, day);
      if (WorkScheduleCalculator.holidayName(date) == null) {
        continue;
      }
      final override = _overrides[WorkScheduleCalculator.dateKey(date)];
      if (override == null ||
          (override['holiday_confirmed'] as num? ?? 0) != 1) {
        dates.add(date);
      }
    }
    for (final date in dates) {
      if (!mounted) {
        return;
      }
      await _editDay(date);
    }
  }

  Widget _dayCell(DateTime? date) {
    if (date == null) {
      return const SizedBox(height: 52);
    }
    final holiday = WorkScheduleCalculator.holidayName(date);
    final isWorking = WorkScheduleCalculator.isWorkingDay(
      date: date,
      workingWeekdays: _workingWeekdays,
      overrides: _overrides,
    );
    final override = _overrides[WorkScheduleCalculator.dateKey(date)];
    final needsDecision =
        holiday != null &&
        (override == null || (override['holiday_confirmed'] as num? ?? 0) != 1);

    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: _saving ? null : () => _editDay(date),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: isWorking
              ? AppColors.primary.withValues(alpha: 0.10)
              : Colors.white,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: needsDecision
                ? Colors.orange.shade500
                : holiday != null
                ? Colors.orange.shade200
                : isWorking
                ? AppColors.primary.withValues(alpha: 0.35)
                : AppColors.border,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isWorking ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            if (holiday != null)
              Icon(
                Icons.celebration_outlined,
                size: 11,
                color: Colors.orange.shade800,
              )
            else
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: isWorking ? AppColors.primary : AppColors.border,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel =
        '${_monthNames[_visibleMonth.month - 1]} ${_visibleMonth.year}';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Agenda de trabalho'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Concluir'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'DIAS HABITUAIS',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Selecione os dias em que normalmente trabalha. Você ainda pode alterar datas individuais no calendario.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: List.generate(7, (index) {
                                final day = index + 1;
                                return FilterChip(
                                  label: Text(_weekdayLabels[index]),
                                  selected: _workingWeekdays.contains(day),
                                  onSelected: _saving
                                      ? null
                                      : (value) => _toggleWeekday(day, value),
                                  selectedColor: AppColors.primary.withValues(
                                    alpha: 0.14,
                                  ),
                                  checkmarkColor: AppColors.primary,
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  onPressed: _saving
                                      ? null
                                      : () => _changeMonth(-1),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                ),
                                Expanded(
                                  child: Text(
                                    monthLabel,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: _saving
                                      ? null
                                      : () => _changeMonth(1),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: _weekdayLabels
                                  .map(
                                    (label) => Expanded(
                                      child: Center(
                                        child: Text(
                                          label,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 8),
                            GridView.count(
                              crossAxisCount: 7,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: 6,
                              mainAxisSpacing: 6,
                              childAspectRatio: 1.0,
                              children: _calendarDays().map(_dayCell).toList(),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                _legend('Dia de trabalho', AppColors.primary),
                                _legend('Folga', AppColors.border),
                                _legend('Feriado', Colors.orange.shade600),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_unconfirmedHolidays > 0) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: Colors.orange.shade50,
                        elevation: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                Icons.event_busy_outlined,
                                color: Colors.orange.shade900,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '$_unconfirmedHolidays feriado(s) aguardando confirmação de trabalho neste mês.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange.shade900,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _saving ? null : _reviewHolidays,
                                child: const Text('Revisar'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Text(
                      'Feriados nacionais são identificados automáticamente. Pontos facultativos e feriados locais podem ser tratados como excecoes diretamente no calendario.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.45,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _legend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
