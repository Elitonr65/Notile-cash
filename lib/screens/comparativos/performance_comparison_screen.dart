import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../models/order_model.dart';
import '../../models/bonus_model.dart';
import '../../models/withdrawal_model.dart';
import '../../theme/app_colors.dart';

class _PeriodMetrics {
  int orders = 0;
  int bonuses = 0;
  int rewards = 0;
  int withdrawals = 0;

  int ordersCount = 0;
  int pendingCount = 0;
  int pendingAmount = 0;
  int checkedCount = 0;
  int checkedAmount = 0;

  int get income => orders + bonuses + rewards;

  int get balance => income - withdrawals;

  int get averageTicket {
    if (ordersCount == 0) return 0;
    return orders ~/ ordersCount;
  }
}

class PerformanceComparisonScreen extends StatefulWidget {
  const PerformanceComparisonScreen({super.key});

  @override
  State<PerformanceComparisonScreen> createState() =>
      _PerformanceComparisonScreenState();
}

class _PerformanceComparisonScreenState
    extends State<PerformanceComparisonScreen> {
  static const List<String> _months = [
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

  static const List<String> _shortMonths = [
    'JAN',
    'FEV',
    'MAR',
    'ABR',
    'MAI',
    'JUN',
    'JUL',
    'AGO',
    'SET',
    'OUT',
    'NOV',
    'DEZ',
  ];

  DateTime _selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );

  final int _referenceDay = DateTime.now().day;

  List<OrderModel> _orders = [];
  List<BonusModel> _bonuses = [];
  List<RewardModel> _rewards = [];
  List<WithdrawalModel> _withdrawals = [];

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // ----------------------------------------------------------
  // CARREGAR DADOS
  // ----------------------------------------------------------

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

      if (!mounted) return;

      setState(() {
        _orders = orders;
        _bonuses = bonuses;
        _rewards = rewards;
        _withdrawals = withdrawals;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = 'Não foi possível carregar os comparativos: $error';
        _loading = false;
      });
    }
  }

  // ----------------------------------------------------------
  // DEFINICAO DOS PERIODOS COMPARADOS
  // ----------------------------------------------------------

  int _daysInMonth(DateTime month) {
    return DateTime(month.year, month.month + 1, 0).day;
  }

  Map<String, DateTime> _periodBounds() {
    final previousMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month - 1,
      1,
    );

    final currentDay = math.min(_referenceDay, _daysInMonth(_selectedMonth));

    final previousDay = math.min(_referenceDay, _daysInMonth(previousMonth));

    return {
      'currentStart': DateTime(_selectedMonth.year, _selectedMonth.month, 1),
      'currentEnd': DateTime(
        _selectedMonth.year,
        _selectedMonth.month,
        currentDay,
        23,
        59,
        59,
        999,
      ),
      'previousStart': DateTime(previousMonth.year, previousMonth.month, 1),
      'previousEnd': DateTime(
        previousMonth.year,
        previousMonth.month,
        previousDay,
        23,
        59,
        59,
        999,
      ),
    };
  }

  bool _isWithin(DateTime date, DateTime start, DateTime end) {
    return !date.isBefore(start) && !date.isAfter(end);
  }

  // ----------------------------------------------------------
  // CALCULO DO DESEMPENHO
  // ----------------------------------------------------------

  _PeriodMetrics _calculatePeriod(DateTime start, DateTime end) {
    final result = _PeriodMetrics();

    // PEDIDOS
    for (final order in _orders) {
      if (order.status == 'LANCADO') {
        final effectiveDate = order.launchedAt ?? order.createdAt;

        if (_isWithin(effectiveDate, start, end)) {
          result.orders += order.amountCents;
          result.ordersCount++;
        }
      } else if (order.status == 'PENDENTE' &&
          _isWithin(order.createdAt, start, end)) {
        result.pendingCount++;
        result.pendingAmount += order.amountCents;
      } else if (order.status == 'CONFERIDO' &&
          _isWithin(order.createdAt, start, end)) {
        result.checkedCount++;
        result.checkedAmount += order.amountCents;
      }
    }

    // BONUS
    for (final bonus in _bonuses) {
      if (_isWithin(bonus.createdAt, start, end)) {
        result.bonuses += bonus.amountCents;
      }
    }

    // RECOMPENSAS
    for (final reward in _rewards) {
      if (_isWithin(reward.createdAt, start, end)) {
        result.rewards += reward.amountCents;
      }
    }

    // SAQUES
    for (final withdrawal in _withdrawals) {
      if (_isWithin(withdrawal.createdAt, start, end)) {
        result.withdrawals += withdrawal.amountCents;
      }
    }

    return result;
  }

  _PeriodMetrics get _currentMetrics {
    final bounds = _periodBounds();

    return _calculatePeriod(bounds['currentStart']!, bounds['currentEnd']!);
  }

  _PeriodMetrics get _previousMetrics {
    final bounds = _periodBounds();

    return _calculatePeriod(bounds['previousStart']!, bounds['previousEnd']!);
  }

  // ----------------------------------------------------------
  // FORMATACAO
  // ----------------------------------------------------------

  String _formatCurrency(int cents) {
    final sign = cents < 0 ? '- ' : '';
    final absolute = cents.abs();

    final whole = (absolute ~/ 100).toString();

    final formattedWhole = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    final decimals = (absolute % 100).toString().padLeft(2, '0');

    return '$sign'
        'R\$ $formattedWhole,$decimals';
  }

  String _monthName(DateTime date) {
    return '${_months[date.month - 1]} ${date.year}';
  }

  String _periodLabel(DateTime month, int day) {
    return '01 a ${day.toString().padLeft(2, '0')} '
        '${_shortMonths[month.month - 1]}/${month.year}';
  }

  String _variation(
    num current,
    num previous, {
    required bool positiveWhenHigher,
  }) {
    if (previous == 0) {
      return current == 0 ? 'Sem movimentação' : 'Novo período';
    }

    final difference = current - previous;
    final percentage = difference / previous.abs() * 100;

    final prefix = percentage > 0 ? '+' : '';

    return '$prefix${percentage.toStringAsFixed(1)}%';
  }

  Color _variationColor(
    num current,
    num previous, {
    required bool positiveWhenHigher,
  }) {
    if (current == previous) return AppColors.textSecondary;

    final increased = current > previous;

    final positive = positiveWhenHigher ? increased : !increased;

    return positive ? Colors.green.shade700 : Colors.red.shade700;
  }

  // ----------------------------------------------------------
  // CARTAO DE COMPARACAO
  // ----------------------------------------------------------

  Widget _comparisonCard({
    required String title,
    required num current,
    required num previous,
    required String currentText,
    required String previousText,
    required bool positiveWhenHigher,
    IconData? icon,
  }) {
    final color = _variationColor(
      current,
      previous,
      positiveWhenHigher: positiveWhenHigher,
    );

    final variation = _variation(
      current,
      previous,
      positiveWhenHigher: positiveWhenHigher,
    );

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: AppColors.primary, size: 17),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              currentText,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Anterior: $previousText',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Icon(
                current == previous
                    ? Icons.remove_rounded
                    : current > previous
                    ? Icons.trending_up_rounded
                    : Icons.trending_down_rounded,
                color: color,
                size: 16,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  variation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // GRADE DOS INDICADORES
  // ----------------------------------------------------------

  Widget _buildMetricsGrid() {
    final current = _currentMetrics;
    final previous = _previousMetrics;

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.20,
      children: [
        _comparisonCard(
          title: 'Entradas totais',
          current: current.income,
          previous: previous.income,
          currentText: _formatCurrency(current.income),
          previousText: _formatCurrency(previous.income),
          positiveWhenHigher: true,
          icon: Icons.south_west_rounded,
        ),
        _comparisonCard(
          title: 'Saídas',
          current: current.withdrawals,
          previous: previous.withdrawals,
          currentText: _formatCurrency(current.withdrawals),
          previousText: _formatCurrency(previous.withdrawals),
          positiveWhenHigher: false,
          icon: Icons.north_east_rounded,
        ),
        _comparisonCard(
          title: 'Saldo líquido',
          current: current.balance,
          previous: previous.balance,
          currentText: _formatCurrency(current.balance),
          previousText: _formatCurrency(previous.balance),
          positiveWhenHigher: true,
          icon: Icons.account_balance_wallet_rounded,
        ),
        _comparisonCard(
          title: 'Pedidos lançados',
          current: current.ordersCount,
          previous: previous.ordersCount,
          currentText: current.ordersCount.toString(),
          previousText: previous.ordersCount.toString(),
          positiveWhenHigher: true,
          icon: Icons.receipt_long_rounded,
        ),
        _comparisonCard(
          title: 'Ticket médio',
          current: current.averageTicket,
          previous: previous.averageTicket,
          currentText: _formatCurrency(current.averageTicket),
          previousText: _formatCurrency(previous.averageTicket),
          positiveWhenHigher: true,
          icon: Icons.trending_up_rounded,
        ),
        _comparisonCard(
          title: 'Pedidos pendentes',
          current: current.pendingCount,
          previous: previous.pendingCount,
          currentText: current.pendingCount.toString(),
          previousText: previous.pendingCount.toString(),
          positiveWhenHigher: false,
          icon: Icons.hourglass_top_rounded,
        ),
        _comparisonCard(
          title: 'Pedidos conferidos',
          current: current.checkedCount,
          previous: previous.checkedCount,
          currentText: current.checkedCount.toString(),
          previousText: previous.checkedCount.toString(),
          positiveWhenHigher: false,
          icon: Icons.fact_check_outlined,
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // BARRAS COMPARATIVAS
  // ----------------------------------------------------------

  Widget _buildBar({
    required int value,
    required int maximum,
    required Color color,
  }) {
    final fraction = maximum <= 0 ? 0.0 : (value / maximum).clamp(0.0, 1.0);

    return Container(
      height: 10,
      decoration: BoxDecoration(
        color: AppColors.border.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: fraction,
        alignment: Alignment.centerLeft,
        child: Container(color: color),
      ),
    );
  }

  Widget _comparisonBarRow({
    required String title,
    required int current,
    required int previous,
    required int maximum,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                _formatCurrency(current),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildBar(value: current, maximum: maximum, color: AppColors.primary),
          const SizedBox(height: 5),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Período anterior',
                  style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
                ),
              ),
              Text(
                _formatCurrency(previous),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          _buildBar(
            value: previous,
            maximum: maximum,
            color: Colors.blueGrey.shade300,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryComparison() {
    final current = _currentMetrics;
    final previous = _previousMetrics;

    final maximum = [
      current.orders,
      current.bonuses,
      current.rewards,
      current.withdrawals,
      previous.orders,
      previous.bonuses,
      previous.rewards,
      previous.withdrawals,
    ].reduce(math.max);

    final safeMaximum = maximum <= 0 ? 1 : maximum;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'COMPARAÇÃO POR CATEGORIA',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.7,
                fontWeight: FontWeight.w900,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 15),
            _comparisonBarRow(
              title: 'Pedidos',
              current: current.orders,
              previous: previous.orders,
              maximum: safeMaximum,
            ),
            _comparisonBarRow(
              title: 'Bônus',
              current: current.bonuses,
              previous: previous.bonuses,
              maximum: safeMaximum,
            ),
            _comparisonBarRow(
              title: 'Recompensas',
              current: current.rewards,
              previous: previous.rewards,
              maximum: safeMaximum,
            ),
            _comparisonBarRow(
              title: 'Saques',
              current: current.withdrawals,
              previous: previous.withdrawals,
              maximum: safeMaximum,
            ),
            const SizedBox(height: 3),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _legend('Período selecionado', AppColors.primary),
                _legend('Período anterior', Colors.blueGrey.shade300),
              ],
            ),
          ],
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
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // ANALISE AUTOMATICA DO RESULTADO
  // ----------------------------------------------------------

  Widget _buildInsight() {
    final current = _currentMetrics;
    final previous = _previousMetrics;

    final difference = current.balance - previous.balance;

    String message;
    IconData icon;
    Color color;

    if (difference > 0) {
      message =
          'Seu saldo líquido aumentou em '
          '${_formatCurrency(difference)} em relação ao período anterior.';
      icon = Icons.trending_up_rounded;
      color = Colors.green.shade700;
    } else if (difference < 0) {
      message =
          'Seu saldo líquido diminuiu em '
          '${_formatCurrency(difference.abs())} em relação ao período anterior.';
      icon = Icons.trending_down_rounded;
      color = Colors.red.shade700;
    } else {
      message = 'Seu saldo líquido permaneceu igual ao período anterior.';
      icon = Icons.compare_arrows_rounded;
      color = AppColors.primary;
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 23),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // RESUMO DE PEDIDOS PENDENTES
  // ----------------------------------------------------------

  Widget _buildPendingSummary() {
    final current = _currentMetrics;
    final previous = _previousMetrics;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.hourglass_top_rounded,
                  color: Colors.orange,
                  size: 19,
                ),
                SizedBox(width: 8),
                Text(
                  'PEDIDOS AGUARDANDO CONCLUSÃO',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: _pendingColumn(
                    'Período selecionado',
                    current.pendingCount,
                    current.pendingAmount,
                    current.checkedCount,
                    current.checkedAmount,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _pendingColumn(
                    'Período anterior',
                    previous.pendingCount,
                    previous.pendingAmount,
                    previous.checkedCount,
                    previous.checkedAmount,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            const Text(
              'Pedidos PENDENTES e CONFERIDOS só entram na receita quando forem LANÇADOS.',
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pendingColumn(
    String label,
    int pendingCount,
    int pendingAmount,
    int checkedCount,
    int checkedAmount,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 7),
        Text(
          'Pendentes: $pendingCount',
          style: TextStyle(
            color: Colors.orange.shade800,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          _formatCurrency(pendingAmount),
          style: TextStyle(color: Colors.orange.shade800, fontSize: 11),
        ),
        const SizedBox(height: 7),
        Text(
          'Conferidos: $checkedCount',
          style: TextStyle(
            color: Colors.blue.shade700,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          _formatCurrency(checkedAmount),
          style: TextStyle(color: Colors.blue.shade700, fontSize: 11),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // NAVEGACAO ENTRE PERIODOS
  // ----------------------------------------------------------

  void _changeMonth(int amount) {
    final next = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + amount,
      1,
    );

    final currentMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);

    if (next.isAfter(currentMonth)) return;

    setState(() {
      _selectedMonth = next;
    });
  }

  // ----------------------------------------------------------
  // CORPO PRINCIPAL
  // ----------------------------------------------------------

  Widget _buildBody() {
    final previousMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month - 1,
      1,
    );

    final bounds = _periodBounds();

    final currentDay = bounds['currentEnd']!.day;
    final previousDay = bounds['previousEnd']!.day;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 28),
        children: [
          Card(
            color: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Comparar mês anterior',
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _monthName(_selectedMonth),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'COMPARATIVO MENSAL',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 9,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Próximo mês',
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                    color:
                        _selectedMonth.year == DateTime.now().year &&
                            _selectedMonth.month == DateTime.now().month
                        ? AppColors.textSecondary.withValues(alpha: 0.3)
                        : AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'PERÍODO SELECIONADO',
                          style: TextStyle(
                            fontSize: 9,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        _periodLabel(_selectedMonth, currentDay),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  const Divider(height: 1),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'PERÍODO ANTERIOR',
                          style: TextStyle(
                            fontSize: 9,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        _periodLabel(previousMonth, previousDay),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 17),
          const Text(
            'INDICADORES DE DESEMPENHO',
            style: TextStyle(
              color: AppColors.textSecondary,
              letterSpacing: 0.7,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          _buildMetricsGrid(),
          const SizedBox(height: 20),
          _buildCategoryComparison(),
          const SizedBox(height: 15),
          _buildPendingSummary(),
          const SizedBox(height: 15),
          _buildInsight(),
          const SizedBox(height: 12),
          const Text(
            'Os comparativos utilizam os registros financeiros locais. '
            'Somente pedidos lançados entram nas receitas. '
            'O período anterior utiliza a mesma quantidade de dias, '
            'limitada ao último dia daquele mês.',
            style: TextStyle(
              fontSize: 10,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FA),
      appBar: AppBar(
        title: const Text(
          'Comparativos de desempenho',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 38,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _loadData,
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            )
          : _buildBody(),
    );
  }
}
