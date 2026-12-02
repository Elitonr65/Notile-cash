import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../models/bonus_model.dart';
import '../../models/order_model.dart';
import '../../models/withdrawal_model.dart';
import '../../theme/app_colors.dart';
import '../calculadora/calculator_screen.dart';
import '../metas/goals_screen.dart';
import '../../services/financial_export_service.dart';

enum _ReportPeriod { today, lastSevenDays, currentMonth, all, custom }

enum _ReportKind { order, bonus, reward, withdrawal }

class ReportsScreen extends StatefulWidget {
  final bool openGoalsOnStart;

  const ReportsScreen({super.key, this.openGoalsOnStart = false});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _loading = true;
  bool _exportingData = false;
  String? _error;

  List<OrderModel> _orders = [];
  List<BonusModel> _bonuses = [];
  List<RewardModel> _rewards = [];
  List<WithdrawalModel> _withdrawals = [];
  Map<String, int> _goals = {'daily': 0, 'weekly': 0, 'monthly': 0};

  _ReportPeriod _period = _ReportPeriod.currentMonth;

  DateTime? _customStart;
  DateTime? _customEnd;

  @override
  @override
  void initState() {
    super.initState();

    if (widget.openGoalsOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;

        await _loadData();

        if (!mounted) return;

        await _editGoals();
      });
    } else {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final database = AppDatabase.instance;

      final orders = await database.getOrders();
      final bonuses = await database.getBonuses();
      final rewards = await database.getRewards();
      final withdrawals = await database.getWithdrawals();
      final goals = await database.getFinancialGoals();

      if (!mounted) return;

      setState(() {
        _orders = orders;
        _bonuses = bonuses;
        _rewards = rewards;
        _withdrawals = withdrawals;
        _goals = goals;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  DateTime? get _startDate {
    final now = DateTime.now();

    switch (_period) {
      case _ReportPeriod.today:
        return DateTime(now.year, now.month, now.day);

      case _ReportPeriod.lastSevenDays:
        return DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 6));

      case _ReportPeriod.currentMonth:
        return DateTime(now.year, now.month, 1);

      case _ReportPeriod.all:
        return null;

      case _ReportPeriod.custom:
        return _customStart;
    }
  }

  DateTime? get _endDate {
    if (_period == _ReportPeriod.custom) {
      return _customEnd;
    }

    if (_period == _ReportPeriod.all) {
      return null;
    }

    return DateTime.now();
  }

  bool _isWithinPeriod(DateTime date) {
    final start = _startDate;
    final end = _endDate;

    if (start != null && date.isBefore(start)) {
      return false;
    }

    if (end != null) {
      final endOfDay = DateTime(end.year, end.month, end.day, 23, 59, 59, 999);

      if (date.isAfter(endOfDay)) {
        return false;
      }
    }

    return true;
  }

  List<_ReportMovement> get _movements {
    final result = <_ReportMovement>[];

    for (final order in _orders) {
      // Pedidos pendentes não representam entrada financeira.
      if (order.status != 'LANCADO') continue;

      final date = order.launchedAt ?? order.createdAt;

      if (!_isWithinPeriod(date)) continue;

      result.add(
        _ReportMovement(
          title: 'Pedido #${order.code}',
          subtitle: 'Pedido lançado',
          amountCents: order.amountCents,
          date: date,
          kind: _ReportKind.order,
        ),
      );
    }

    for (final bonus in _bonuses) {
      if (!_isWithinPeriod(bonus.createdAt)) continue;

      result.add(
        _ReportMovement(
          title: bonus.description,
          subtitle: 'Bônus • ${bonus.category}',
          amountCents: bonus.amountCents,
          date: bonus.createdAt,
          kind: _ReportKind.bonus,
        ),
      );
    }

    for (final reward in _rewards) {
      if (!_isWithinPeriod(reward.createdAt)) continue;

      result.add(
        _ReportMovement(
          title: reward.description,
          subtitle: 'Recompensa',
          amountCents: reward.amountCents,
          date: reward.createdAt,
          kind: _ReportKind.reward,
        ),
      );
    }

    for (final withdrawal in _withdrawals) {
      if (!_isWithinPeriod(withdrawal.createdAt)) continue;

      result.add(
        _ReportMovement(
          title: 'Saque',
          subtitle: withdrawal.notes?.trim().isNotEmpty == true
              ? withdrawal.notes!
              : 'Retirada de saldo',
          amountCents: withdrawal.amountCents,
          date: withdrawal.createdAt,
          kind: _ReportKind.withdrawal,
        ),
      );
    }

    result.sort((a, b) => b.date.compareTo(a.date));

    return result;
  }

  int _sumKind(_ReportKind kind) {
    return _movements
        .where((movement) => movement.kind == kind)
        .fold<int>(0, (sum, movement) => sum + movement.amountCents);
  }

  int get _ordersTotal => _sumKind(_ReportKind.order);

  int get _bonusesTotal => _sumKind(_ReportKind.bonus);

  int get _rewardsTotal => _sumKind(_ReportKind.reward);

  int get _withdrawalsTotal => _sumKind(_ReportKind.withdrawal);

  int get _totalEntries => _ordersTotal + _bonusesTotal + _rewardsTotal;

  int get _periodResult => _totalEntries - _withdrawalsTotal;

  int get _pendingOrders {
    return _orders.where((order) {
      return order.status == 'PENDENTE' && _isWithinPeriod(order.createdAt);
    }).length;
  }

  int get _checkedOrders {
    return _orders.where((order) {
      return order.status == 'CONFERIDO' && _isWithinPeriod(order.createdAt);
    }).length;
  }

  List<_DailyPoint> get _dailyPoints {
    final end = _endDate ?? DateTime.now();
    final lastDay = DateTime(end.year, end.month, end.day);

    final points = <_DailyPoint>[];

    for (int index = 6; index >= 0; index--) {
      final date = lastDay.subtract(Duration(days: index));

      int orders = 0;
      int bonuses = 0;
      int rewards = 0;
      int withdrawals = 0;

      for (final movement in _movements) {
        if (!_sameDay(movement.date, date)) continue;

        switch (movement.kind) {
          case _ReportKind.order:
            orders += movement.amountCents;
            break;

          case _ReportKind.bonus:
            bonuses += movement.amountCents;
            break;

          case _ReportKind.reward:
            rewards += movement.amountCents;
            break;

          case _ReportKind.withdrawal:
            withdrawals += movement.amountCents;
            break;
        }
      }

      points.add(
        _DailyPoint(
          date: date,
          orders: orders,
          bonuses: bonuses,
          rewards: rewards,
          withdrawals: withdrawals,
        ),
      );
    }

    return points;
  }

  bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatCents(int cents) {
    final absolute = cents.abs();
    final whole = (absolute ~/ 100).toString();
    final decimal = (absolute % 100).toString().padLeft(2, '0');

    final grouped = whole.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]}.',
    );

    final sign = cents < 0 ? '-' : '';

    return '$sign\u0052\$ $grouped,$decimal';
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  String _formatDay(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month';
  }

  String get _periodDescription {
    switch (_period) {
      case _ReportPeriod.today:
        return 'Hoje';

      case _ReportPeriod.lastSevenDays:
        return 'Últimos 7 dias';

      case _ReportPeriod.currentMonth:
        return 'Este mês';

      case _ReportPeriod.all:
        return 'Todo o período';

      case _ReportPeriod.custom:
        if (_customStart == null || _customEnd == null) {
          return 'Período personalizado';
        }

        return '${_formatDate(_customStart!)} até ${_formatDate(_customEnd!)}';
    }
  }

  Future<void> _selectCustomPeriod() async {
    final now = DateTime.now();

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _customStart != null && _customEnd != null
          ? DateTimeRange(start: _customStart!, end: _customEnd!)
          : null,
      helpText: 'Selecione o período do relatório',
      saveText: 'Aplicar',
      cancelText: 'Cancelar',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: AppColors.primary),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;

    setState(() {
      _customStart = DateTime(
        picked.start.year,
        picked.start.month,
        picked.start.day,
      );

      _customEnd = DateTime(picked.end.year, picked.end.month, picked.end.day);

      _period = _ReportPeriod.custom;
    });
  }

  void _setPeriod(_ReportPeriod period) {
    if (period == _ReportPeriod.custom) {
      _selectCustomPeriod();
      return;
    }

    setState(() {
      _period = period;
    });
  }

  int? _parseCents(String value, {bool allowZero = true}) {
    var normalized = value
        .trim()
        .replaceAll('R\$', '')
        .replaceAll('r\$', '')
        .replaceAll(' ', '');

    if (normalized.isEmpty) {
      return allowZero ? 0 : null;
    }

    if (normalized.contains(',')) {
      normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
    }

    final amount = double.tryParse(normalized);
    if (amount == null || !amount.isFinite || amount < 0) return null;
    if (!allowZero && amount == 0) return null;

    return (amount * 100).round();
  }

  String _formatInputCents(int cents) {
    return (cents / 100).toStringAsFixed(2).replaceAll('.', ',');
  }

  int _incomeBetween(DateTime start, DateTime end) {
    var total = 0;

    for (final order in _orders) {
      if (order.status != 'LANCADO') continue;
      final date = order.launchedAt ?? order.createdAt;
      if (!date.isBefore(start) && !date.isAfter(end)) {
        total += order.amountCents;
      }
    }

    for (final bonus in _bonuses) {
      if (!bonus.createdAt.isBefore(start) && !bonus.createdAt.isAfter(end)) {
        total += bonus.amountCents;
      }
    }

    for (final reward in _rewards) {
      if (!reward.createdAt.isBefore(start) && !reward.createdAt.isAfter(end)) {
        total += reward.amountCents;
      }
    }

    return total;
  }

  Widget _goalCard({
    required String title,
    required int current,
    required int target,
    required Color color,
    required IconData icon,
  }) {
    final progress = target <= 0
        ? 0.0
        : (current / target).clamp(0.0, 1.0).toDouble();
    final percent = target <= 0 ? 0 : (current * 100 / target).round();

    return _ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                target <= 0 ? 'Sem meta' : '$percent%',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: color,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: AppColors.background,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            target <= 0
                ? 'Acumulado: ${_formatCents(current)} • Defina uma meta para acompanhar.'
                : '${_formatCents(current)} de ${_formatCents(target)}',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          if (target > 0 && current >= target) ...[
            const SizedBox(height: 5),
            Text(
              'Meta atingida!',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGoalsSection() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(
      Duration(days: todayStart.weekday - 1),
    );
    final monthStart = DateTime(now.year, now.month, 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _sectionTitle(
                'Metas de ganhos',
                subtitle:
                    'Progresso calculado com pedidos lançados, bônus e recompensas',
              ),
            ),
            IconButton(
              tooltip: 'Editar metas',
              onPressed: _openGoalsScreen,
              icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
            ),
          ],
        ),
        _goalCard(
          title: 'Meta diária',
          current: _incomeBetween(todayStart, now),
          target: _goals['daily'] ?? 0,
          color: AppColors.primary,
          icon: Icons.today_rounded,
        ),
        const SizedBox(height: 9),
        _goalCard(
          title: 'Meta semanal',
          current: _incomeBetween(weekStart, now),
          target: _goals['weekly'] ?? 0,
          color: AppColors.success,
          icon: Icons.date_range_rounded,
        ),
        const SizedBox(height: 9),
        _goalCard(
          title: 'Meta mensal',
          current: _incomeBetween(monthStart, now),
          target: _goals['monthly'] ?? 0,
          color: AppColors.warning,
          icon: Icons.calendar_month_rounded,
        ),
      ],
    );
  }

  Future<void> _editGoals() async {
    var dailyText = _formatInputCents(_goals['daily'] ?? 0);
    var weeklyText = _formatInputCents(_goals['weekly'] ?? 0);
    var monthlyText = _formatInputCents(_goals['monthly'] ?? 0);

    String? validationError;

    final values = await showDialog<Map<String, int>>(
      context: context,
      builder: (dialogContext) => Material(
        type: MaterialType.transparency,
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.flag_outlined, color: AppColors.primary),
                SizedBox(width: 9),
                Expanded(child: Text('Configurar metas')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Configure seus objetivos financeiros diarios, semanais e mensais.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),

                  _goalInput(
                    'Meta diaria',
                    dailyText,
                    (value) => dailyText = value,
                  ),

                  const SizedBox(height: 12),

                  _goalInput(
                    'Meta semanal',
                    weeklyText,
                    (value) => weeklyText = value,
                  ),

                  const SizedBox(height: 12),

                  _goalInput(
                    'Meta mensal',
                    monthlyText,
                    (value) => monthlyText = value,
                  ),

                  if (validationError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      validationError!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: () {
                  final daily = _parseCents(dailyText);
                  final weekly = _parseCents(weeklyText);
                  final monthly = _parseCents(monthlyText);

                  if (daily == null || weekly == null || monthly == null) {
                    setDialogState(() {
                      validationError =
                          'Informe valores válidos e não negativos.';
                    });
                    return;
                  }

                  Navigator.pop(dialogContext, {
                    'daily': daily,
                    'weekly': weekly,
                    'monthly': monthly,
                  });
                },
                icon: const Icon(Icons.save_outlined),
                label: const Text('Salvar metas'),
              ),
            ],
          ),
        ),
      ),
    );

    if (values == null || !mounted) return;

    try {
      await AppDatabase.instance.saveFinancialGoals(
        dailyCents: values['daily']!,
        weeklyCents: values['weekly']!,
        monthlyCents: values['monthly']!,
      );

      if (!mounted) return;

      setState(() {
        _goals = values;
      });

      _showMessage('Metas salvas no dispositivo.');
    } catch (error) {
      if (mounted) {
        _showMessage('Não foi possível salvar as metas: $error', isError: true);
      }
    }
  }

  Widget _goalInput(
    String label,
    String initialValue,
    ValueChanged<String> onChanged,
  ) {
    return TextFormField(
      initialValue: initialValue,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        prefixText: 'R\$ ',
        hintText: '0,00',
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildSimulatorSection() {
    return _ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Calculadora financeira',
            subtitle:
                'Projete sua receita usando valor medio por pedido e pedidos por dia',
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openSimulator,
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Abrir calculadora completa'),
            ),
          ),
        ],
      ),
    );
  }

  void _openGoalsScreen() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const GoalsScreen()));
  }

  void _openSimulator() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CalculatorScreen()));
  }

  String _pdfFilename() {
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    return 'notile_cash_relatorio_$stamp';
  }

  Future<Uint8List> _generatePdf() async {
    final pdf = pw.Document();
    final movements = _movements;
    final now = DateTime.now();

    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    final weekStart = todayStart.subtract(
      Duration(days: todayStart.weekday - 1),
    );

    final monthStart = DateTime(now.year, now.month, 1);

    final dailyCurrent = _incomeBetween(todayStart, todayEnd);
    final weeklyCurrent = _incomeBetween(weekStart, todayEnd);
    final monthlyCurrent = _incomeBetween(monthStart, todayEnd);

    final dailyGoal = _goals['daily'] ?? 0;
    final weeklyGoal = _goals['weekly'] ?? 0;
    final monthlyGoal = _goals['monthly'] ?? 0;

    String goalProgress(int current, int target) {
      if (target <= 0) return 'Meta não definida';
      final percent = (current * 100 / target).round();
      return '$percent% concluida';
    }

    pw.Widget metricCard(
      String label,
      String value,
      String detail,
      PdfColor accent,
    ) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey100,
          border: pw.Border.all(color: accent, width: 1.2),
          borderRadius: pw.BorderRadius.circular(9),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 8,
                color: PdfColors.grey700,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 7),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 15,
                color: accent,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              detail,
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
            ),
          ],
        ),
      );
    }

    pw.Widget sectionTitle(String title, String subtitle) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 8, top: 13),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blue900,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              subtitle,
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
      );
    }

    final summaryRows = <List<String>>[
      ['Indicador', 'Valor'],
      ['Pedidos lançados', _formatCents(_ordersTotal)],
      ['Bonus', _formatCents(_bonusesTotal)],
      ['Recompensas', _formatCents(_rewardsTotal)],
      ['Entradas totais', _formatCents(_totalEntries)],
      ['Saques', _formatCents(_withdrawalsTotal)],
      ['Resultado do período', _formatCents(_periodResult)],
    ];

    final goalRows = <List<String>>[
      ['Meta', 'Acumulado', 'Objetivo', 'Progresso'],
      [
        'Diaria',
        _formatCents(dailyCurrent),
        _formatCents(dailyGoal),
        goalProgress(dailyCurrent, dailyGoal),
      ],
      [
        'Semanal',
        _formatCents(weeklyCurrent),
        _formatCents(weeklyGoal),
        goalProgress(weeklyCurrent, weeklyGoal),
      ],
      [
        'Mensal',
        _formatCents(monthlyCurrent),
        _formatCents(monthlyGoal),
        goalProgress(monthlyCurrent, monthlyGoal),
      ],
    ];

    final movementRows = <List<String>>[
      ['Data', 'Movimentacao', 'Categoria', 'Valor'],
      ...movements.map((movement) {
        final category = switch (movement.kind) {
          _ReportKind.order => 'Pedido lançado',
          _ReportKind.bonus => 'Bonus',
          _ReportKind.reward => 'Recompensa',
          _ReportKind.withdrawal => 'Saque',
        };

        final sign = movement.kind == _ReportKind.withdrawal ? '-' : '+';

        return [
          _formatDate(movement.date),
          movement.title,
          category,
          '$sign${_formatCents(movement.amountCents)}',
        ];
      }),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 35),
        maxPages: 100,

        header: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.blue800, width: 1.5),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'NOTILE CASH',
                  style: pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.blue900,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'RELATORIO FINANCEIRO',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          );
        },

        footer: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey300, width: 0.7),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'POWERED BY NOTILE - Sustain Solution Technology',
                  style: const pw.TextStyle(
                    fontSize: 7,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.Text(
                  'Pagina ${context.pageNumber} de ${context.pagesCount}',
                  style: const pw.TextStyle(
                    fontSize: 7,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          );
        },

        build: (context) => [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue900,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'NOTILE CASH',
                  style: pw.TextStyle(
                    fontSize: 23,
                    color: PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  'RELATORIO FINANCEIRO',
                  style: pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 13),
                pw.Text(
                  'Período: $_periodDescription',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.white,
                  ),
                ),
                pw.Text(
                  'Emitido em: ${_formatDate(now)}',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.white,
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 14),

          pw.Text(
            'INDICADORES PRINCIPAIS',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue900,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: metricCard(
                  'Entradas',
                  _formatCents(_totalEntries),
                  'Ganhos no período',
                  PdfColors.green800,
                ),
              ),
              pw.SizedBox(width: 7),
              pw.Expanded(
                child: metricCard(
                  'Saques',
                  _formatCents(_withdrawalsTotal),
                  'Valores retirados',
                  PdfColors.red800,
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 7),

          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: metricCard(
                  'Resultado',
                  _formatCents(_periodResult),
                  'Entradas menos saques',
                  _periodResult >= 0 ? PdfColors.blue800 : PdfColors.red800,
                ),
              ),
              pw.SizedBox(width: 7),
              pw.Expanded(
                child: metricCard(
                  'Pendentes',
                  _pendingOrders.toString(),
                  'Aguardando conferência',
                  PdfColors.orange800,
                ),
              ),
              pw.SizedBox(width: 7),
              pw.Expanded(
                child: metricCard(
                  'Conferidos',
                  _checkedOrders.toString(),
                  'Aguardando lançamento',
                  PdfColors.blue800,
                ),
              ),
            ],
          ),

          sectionTitle(
            'Resumo financeiro',
            'Composição das movimentações do período selecionado',
          ),

          pw.TableHelper.fromTextArray(
            context: context,
            data: summaryRows,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue900),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(
              fontSize: 8,
              color: PdfColors.grey900,
            ),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 7,
            ),
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(2.5),
              1: const pw.FlexColumnWidth(1.2),
            },
          ),

          sectionTitle(
            'Acompanhamento de metas',
            'Progresso calculado com pedidos lançados, bônus e recompensas',
          ),

          pw.TableHelper.fromTextArray(
            context: context,
            data: goalRows,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue900),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(
              fontSize: 8,
              color: PdfColors.grey900,
            ),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 8,
            ),
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          ),

          sectionTitle(
            'Historico de movimentacoes',
            '${movements.length} movimentações encontradas no período',
          ),

          if (movements.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(15),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(7),
              ),
              child: pw.Text(
                'Nenhuma movimentação encontrada no período selecionado.',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              context: context,
              data: movementRows,
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.blue900,
              ),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(
                fontSize: 7.5,
                color: PdfColors.grey900,
              ),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 6,
              ),
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(62),
                1: const pw.FlexColumnWidth(2.8),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1.2),
              },
            ),

          pw.SizedBox(height: 12),

          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(7),
            ),
            child: pw.Text(
              'Documento gerado pelo NOTILE CASH. '
              'Os valores representam os registros existentes no aplicativo '
              'para o período selecionado.',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  Future<void> _printReport() async {
    try {
      final bytes = await _generatePdf();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: _pdfFilename(),
      );
    } catch (error) {
      if (mounted) {
        _showMessage('Não foi possível imprimir: $error', isError: true);
      }
    }
  }

  Future<void> _shareReport() async {
    try {
      final bytes = await _generatePdf();
      await Printing.sharePdf(bytes: bytes, filename: '${_pdfFilename()}.pdf');
    } catch (error) {
      if (mounted) {
        _showMessage('Não foi possível compartilhar: $error', isError: true);
      }
    }
  }

  Future<void> _saveReport() async {
    try {
      final bytes = await _generatePdf();

      final String? savedPath = await FileSaver.instance.saveAs(
        name: _pdfFilename(),
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );

      if (!mounted) return;

      if (savedPath == null || savedPath.isEmpty) {
        _showMessage('Salvamento cancelado.');
      } else {
        _showMessage('PDF salvo com sucesso.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Não foi possível salvar o PDF: $error', isError: true);
      }
    }
  }

  Future<void> _saveFinancialExport({required bool asExcel}) async {
    if (_loading || _exportingData) return;

    setState(() {
      _exportingData = true;
    });

    try {
      // Mantém exatamente o período selecionado no relatório.
      // Pedidos pendentes também são exportados, com seu status.
      final orders = _orders
          .where((item) => _isWithinPeriod(item.createdAt))
          .toList();

      final bonuses = _bonuses
          .where((item) => _isWithinPeriod(item.createdAt))
          .toList();

      final rewards = _rewards
          .where((item) => _isWithinPeriod(item.createdAt))
          .toList();

      final withdrawals = _withdrawals
          .where((item) => _isWithinPeriod(item.createdAt))
          .toList();

      final bytes = asExcel
          ? FinancialExportService.generateExcel(
              orders: orders,
              bonuses: bonuses,
              rewards: rewards,
              withdrawals: withdrawals,
            )
          : FinancialExportService.generateCsv(
              orders: orders,
              bonuses: bonuses,
              rewards: rewards,
              withdrawals: withdrawals,
              periodDescription: _periodDescription,
            );

      final String? savedPath = await FileSaver.instance.saveAs(
        name: '${_pdfFilename()}_dados',
        bytes: bytes,
        fileExtension: asExcel ? 'xlsx' : 'csv',
        mimeType: asExcel ? MimeType.microsoftExcel : MimeType.csv,
      );

      if (!mounted) return;

      if (savedPath == null || savedPath.isEmpty) {
        _showMessage('Salvamento cancelado.');
      } else {
        _showMessage(
          asExcel
              ? 'Arquivo Excel exportado com sucesso.'
              : 'Arquivo CSV exportado com sucesso.',
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível exportar os dados: $error',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _exportingData = false;
        });
      }
    }
  }

  Future<void> _saveCsvExport() async {
    await _saveFinancialExport(asExcel: false);
  }

  Future<void> _saveExcelExport() async {
    await _saveFinancialExport(asExcel: true);
  }

  Widget _buildExportActions() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: _printReport,
          icon: const Icon(Icons.print_outlined, size: 17),
          label: const Text('Imprimir'),
        ),
        OutlinedButton.icon(
          onPressed: _shareReport,
          icon: const Icon(Icons.share_outlined, size: 17),
          label: const Text('Compartilhar'),
        ),
        OutlinedButton.icon(
          onPressed: _saveReport,
          icon: const Icon(Icons.download_outlined, size: 17),
          label: const Text('Salvar PDF'),
        ),
        OutlinedButton.icon(
          onPressed: _exportingData ? null : _saveCsvExport,
          icon: const Icon(Icons.table_chart_outlined, size: 17),
          label: const Text('Exportar CSV'),
        ),
        OutlinedButton.icon(
          onPressed: _exportingData ? null : _saveExcelExport,
          icon: const Icon(Icons.grid_on, size: 17),
          label: const Text('Exportar Excel'),
        ),
      ],
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPeriodFilters() {
    return Material(
      color: Colors.transparent,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _periodChip('Hoje', _ReportPeriod.today),
          _periodChip('7 dias', _ReportPeriod.lastSevenDays),
          _periodChip('Este mês', _ReportPeriod.currentMonth),
          _periodChip('Tudo', _ReportPeriod.all),
          _periodChip('Personalizado', _ReportPeriod.custom),
        ],
      ),
    );
  }

  Widget _periodChip(String label, _ReportPeriod period) {
    return ChoiceChip(
      label: Text(label),
      selected: _period == period,
      onSelected: (_) => _setPeriod(period),
      selectedColor: AppColors.primary.withValues(alpha: 0.12),
      backgroundColor: AppColors.surface,
      side: BorderSide(
        color: _period == period ? AppColors.primary : AppColors.border,
      ),
      labelStyle: TextStyle(
        color: _period == period ? AppColors.primary : AppColors.textSecondary,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
    );
  }

  Widget _buildSummaryCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: width,
              child: _SummaryCard(
                title: 'Entradas',
                value: _formatCents(_totalEntries),
                icon: Icons.trending_up_rounded,
                color: AppColors.success,
              ),
            ),
            SizedBox(
              width: width,
              child: _SummaryCard(
                title: 'Saques',
                value: _formatCents(_withdrawalsTotal),
                icon: Icons.account_balance_wallet_outlined,
                color: AppColors.error,
              ),
            ),
            SizedBox(
              width: width,
              child: _SummaryCard(
                title: 'Resultado do período',
                value: _formatCents(_periodResult),
                icon: Icons.account_balance_rounded,
                color: AppColors.primary,
              ),
            ),
            SizedBox(
              width: width,
              child: _SummaryCard(
                title: 'Aguardando conferência',
                value: _pendingOrders.toString(),
                icon: Icons.pending_actions_rounded,
                color: AppColors.warning,
                isCount: true,
              ),
            ),
            SizedBox(
              width: width,
              child: _SummaryCard(
                title: 'Conferidos / aguardando lançamento',
                value: _checkedOrders.toString(),
                icon: Icons.fact_check_outlined,
                color: Colors.blue.shade700,
                isCount: true,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCompositionChart() {
    final maxValue = math.max(
      1,
      math.max(_ordersTotal, math.max(_bonusesTotal, _rewardsTotal)),
    );

    return _ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Composição das entradas',
            subtitle: 'Participação de cada categoria no período',
          ),
          _CategoryBar(
            label: 'Pedidos lançados',
            amount: _ordersTotal,
            maximum: maxValue,
            color: AppColors.primary,
            formattedAmount: _formatCents(_ordersTotal),
          ),
          const SizedBox(height: 16),
          _CategoryBar(
            label: 'Bônus',
            amount: _bonusesTotal,
            maximum: maxValue,
            color: AppColors.success,
            formattedAmount: _formatCents(_bonusesTotal),
          ),
          const SizedBox(height: 16),
          _CategoryBar(
            label: 'Recompensas',
            amount: _rewardsTotal,
            maximum: maxValue,
            color: AppColors.warning,
            formattedAmount: _formatCents(_rewardsTotal),
          ),
          const SizedBox(height: 14),
          const Divider(color: AppColors.border),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Total de entradas',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _formatCents(_totalEntries),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyChart() {
    final points = _dailyPoints;

    final maximum = points.fold<int>(
      0,
      (current, point) => math.max(current, point.total),
    );

    return _ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Movimentações diárias',
            subtitle: 'Últimos 7 dias dentro do período selecionado',
          ),
          Row(
            children: [
              _LegendItem(color: AppColors.primary, label: 'Pedidos'),
              const SizedBox(width: 12),
              _LegendItem(color: AppColors.success, label: 'Bônus'),
              const SizedBox(width: 12),
              _LegendItem(color: AppColors.warning, label: 'Recompensas'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [_LegendItem(color: AppColors.error, label: 'Saques')],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 136,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: points.map((point) {
                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              _barSegment(
                                point.orders,
                                maximum,
                                AppColors.primary,
                              ),
                              _barSegment(
                                point.bonuses,
                                maximum,
                                AppColors.success,
                              ),
                              _barSegment(
                                point.rewards,
                                maximum,
                                AppColors.warning,
                              ),
                              _barSegment(
                                point.withdrawals,
                                maximum,
                                AppColors.error,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _formatDay(point.date),
                        style: const TextStyle(
                          fontSize: 9,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          if (maximum == 0) ...[
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Sem movimentações neste intervalo.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _barSegment(int amount, int maximum, Color color) {
    if (amount <= 0 || maximum <= 0) {
      return const SizedBox.shrink();
    }

    final height = (76 * amount / maximum).clamp(2.0, 76.0);

    return Container(
      width: 11,
      height: height,
      margin: const EdgeInsets.only(bottom: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildMovements() {
    final movements = _movements;

    return _ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Histórico de movimentações',
            subtitle: '${movements.length} movimentação(ões) no período',
          ),
          if (movements.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 36,
                      color: AppColors.textSecondary,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Nenhuma movimentação encontrada.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else
            ...movements.map(_buildMovementTile),
        ],
      ),
    );
  }

  Widget _buildMovementTile(_ReportMovement movement) {
    final isWithdrawal = movement.kind == _ReportKind.withdrawal;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: movement.color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(movement.icon, color: movement.color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  movement.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${movement.subtitle} • ${_formatDate(movement.date)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isWithdrawal ? '-' : '+'}${_formatCents(movement.amountCents)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isWithdrawal ? AppColors.error : AppColors.success,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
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
            const Text(
              'Não foi possível carregar os relatórios.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null &&
        _orders.isEmpty &&
        _bonuses.isEmpty &&
        _rewards.isEmpty &&
        _withdrawals.isEmpty) {
      return _buildError();
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          const Text(
            'Relatórios',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Análise financeira • $_periodDescription',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          _buildPeriodFilters(),
          const SizedBox(height: 14),
          _buildExportActions(),
          const SizedBox(height: 20),
          _buildGoalsSection(),
          const SizedBox(height: 16),
          _buildSimulatorSection(),
          const SizedBox(height: 20),
          _buildSummaryCards(),
          const SizedBox(height: 22),
          _buildCompositionChart(),
          const SizedBox(height: 16),
          _buildDailyChart(),
          const SizedBox(height: 16),
          _buildMovements(),
          const SizedBox(height: 22),
          const Center(
            child: Text(
              'POWERED BY NOTILE — Sustain Solution Technology',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9,
                letterSpacing: 0.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportMovement {
  final String title;
  final String subtitle;
  final int amountCents;
  final DateTime date;
  final _ReportKind kind;

  const _ReportMovement({
    required this.title,
    required this.subtitle,
    required this.amountCents,
    required this.date,
    required this.kind,
  });

  Color get color {
    switch (kind) {
      case _ReportKind.order:
        return AppColors.primary;
      case _ReportKind.bonus:
        return AppColors.success;
      case _ReportKind.reward:
        return AppColors.warning;
      case _ReportKind.withdrawal:
        return AppColors.error;
    }
  }

  IconData get icon {
    switch (kind) {
      case _ReportKind.order:
        return Icons.receipt_long_rounded;
      case _ReportKind.bonus:
        return Icons.card_giftcard_rounded;
      case _ReportKind.reward:
        return Icons.stars_rounded;
      case _ReportKind.withdrawal:
        return Icons.account_balance_wallet_rounded;
    }
  }
}

class _DailyPoint {
  final DateTime date;
  final int orders;
  final int bonuses;
  final int rewards;
  final int withdrawals;

  const _DailyPoint({
    required this.date,
    required this.orders,
    required this.bonuses,
    required this.rewards,
    required this.withdrawals,
  });

  int get total => orders + bonuses + rewards + withdrawals;
}

class _ReportCard extends StatelessWidget {
  final Widget child;

  const _ReportCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final bool isCount;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.isCount = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isCount ? 22 : 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  final String label;
  final int amount;
  final int maximum;
  final Color color;
  final String formattedAmount;

  const _CategoryBar({
    required this.label,
    required this.amount,
    required this.maximum,
    required this.color,
    required this.formattedAmount,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              formattedAmount,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: maximum <= 0 ? 0 : amount / maximum,
            minHeight: 8,
            backgroundColor: AppColors.background,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 9, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
