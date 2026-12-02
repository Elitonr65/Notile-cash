import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../theme/app_colors.dart';

enum _CalendarEntryType {
  launchedOrder,
  pendingOrder,
  checkedOrder,
  bonus,
  reward,
  withdrawal,
}

class _CalendarEntry {
  final DateTime date;
  final int amountCents;
  final _CalendarEntryType type;
  final String title;
  final String subtitle;

  const _CalendarEntry({
    required this.date,
    required this.amountCents,
    required this.type,
    required this.title,
    required this.subtitle,
  });

  bool get isIncome =>
      type == _CalendarEntryType.launchedOrder ||
      type == _CalendarEntryType.bonus ||
      type == _CalendarEntryType.reward;

  bool get isAwaitingCompletion =>
      type == _CalendarEntryType.pendingOrder ||
      type == _CalendarEntryType.checkedOrder;

  bool get isWithdrawal => type == _CalendarEntryType.withdrawal;
}

class FinancialCalendarScreen extends StatefulWidget {
  const FinancialCalendarScreen({super.key});

  @override
  State<FinancialCalendarScreen> createState() =>
      _FinancialCalendarScreenState();
}

class _FinancialCalendarScreenState extends State<FinancialCalendarScreen> {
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

  static const List<String> _weekdays = [
    'SEG',
    'TER',
    'QUA',
    'QUI',
    'SEX',
    'SÁB',
    'DOM',
  ];

  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);

  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());

  List<_CalendarEntry> _entries = [];

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (_entries.isEmpty && mounted) {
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

      final loaded = <_CalendarEntry>[];

      // PEDIDOS
      for (final order in orders) {
        final launched = order.status == 'LANCADO';
        final checked = order.status == 'CONFERIDO';

        loaded.add(
          _CalendarEntry(
            date: launched
                ? (order.launchedAt ?? order.createdAt)
                : order.createdAt,
            amountCents: order.amountCents,
            type: launched
                ? _CalendarEntryType.launchedOrder
                : checked
                ? _CalendarEntryType.checkedOrder
                : _CalendarEntryType.pendingOrder,
            title: 'Pedido #${order.orderNumber}',
            subtitle: launched
                ? 'Pedido lançado'
                : checked
                ? 'Pedido conferido • aguardando lançamento'
                : 'Pedido pendente • aguardando conferência',
          ),
        );
      }

      // BONUS
      for (final bonus in bonuses) {
        loaded.add(
          _CalendarEntry(
            date: bonus.createdAt,
            amountCents: bonus.amountCents,
            type: _CalendarEntryType.bonus,
            title: bonus.description,
            subtitle: 'Bônus • ${bonus.category}',
          ),
        );
      }

      // RECOMPENSAS
      for (final reward in rewards) {
        loaded.add(
          _CalendarEntry(
            date: reward.createdAt,
            amountCents: reward.amountCents,
            type: _CalendarEntryType.reward,
            title: reward.description,
            subtitle: 'Recompensa',
          ),
        );
      }

      // SAQUES
      for (final withdrawal in withdrawals) {
        loaded.add(
          _CalendarEntry(
            date: withdrawal.createdAt,
            amountCents: withdrawal.amountCents,
            type: _CalendarEntryType.withdrawal,
            title: 'Saque',
            subtitle: withdrawal.notes?.trim().isNotEmpty == true
                ? withdrawal.notes!
                : 'Retirada registrada',
          ),
        );
      }

      loaded.sort((a, b) => b.date.compareTo(a.date));

      if (!mounted) return;

      setState(() {
        _entries = loaded;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = 'Não foi possível carregar o calendário: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ----------------------------------------------------------
  // FUNCOES DE DATA E CONSULTA
  // ----------------------------------------------------------

  bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _sameMonth(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month;
  }

  List<_CalendarEntry> _forMonth(DateTime month) {
    return _entries.where((entry) => _sameMonth(entry.date, month)).toList();
  }

  List<_CalendarEntry> _forDay(DateTime day) {
    return _entries.where((entry) => _sameDay(entry.date, day)).toList();
  }

  int _sum(Iterable<_CalendarEntry> entries) {
    return entries.fold<int>(0, (total, entry) => total + entry.amountCents);
  }

  int _income(Iterable<_CalendarEntry> entries) {
    return _sum(entries.where((entry) => entry.isIncome));
  }

  int _outgoing(Iterable<_CalendarEntry> entries) {
    return _sum(entries.where((entry) => entry.isWithdrawal));
  }

  int _pending(Iterable<_CalendarEntry> entries) {
    return _sum(entries.where((entry) => entry.isAwaitingCompletion));
  }

  // ----------------------------------------------------------
  // FORMATACAO
  // ----------------------------------------------------------

  String _formatCurrency(int cents) {
    final whole = (cents.abs() ~/ 100).toString();

    final formattedWhole = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    final decimals = (cents.abs() % 100).toString().padLeft(2, '0');

    return 'R\$ $formattedWhole,$decimals';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _monthTitle(DateTime date) {
    return '${_months[date.month - 1]} ${date.year}';
  }

  String _weekdayDate(DateTime date) {
    const names = [
      'segunda-feira',
      'terça-feira',
      'quarta-feira',
      'quinta-feira',
      'sexta-feira',
      'sábado',
      'domingo',
    ];

    final name = names[date.weekday - 1];

    return '${name[0].toUpperCase()}'
        '${name.substring(1)}, ${_formatDate(date)}';
  }

  List<DateTime> _calendarDays() {
    final firstDay = DateTime(_visibleMonth.year, _visibleMonth.month, 1);

    final firstCell = firstDay.subtract(Duration(days: firstDay.weekday - 1));

    return List.generate(42, (index) => firstCell.add(Duration(days: index)));
  }

  // ----------------------------------------------------------
  // NAVEGACAO DO CALENDARIO
  // ----------------------------------------------------------

  void _changeMonth(int amount) {
    final next = DateTime(_visibleMonth.year, _visibleMonth.month + amount, 1);

    setState(() {
      _visibleMonth = next;
      _selectedDate = next;
    });
  }

  void _goToToday() {
    final today = DateUtils.dateOnly(DateTime.now());

    setState(() {
      _visibleMonth = DateTime(today.year, today.month, 1);
      _selectedDate = today;
    });
  }

  // ----------------------------------------------------------
  // CORES E ICONES DAS MOVIMENTACOES
  // ----------------------------------------------------------

  Color _entryColor(_CalendarEntry entry) {
    switch (entry.type) {
      case _CalendarEntryType.launchedOrder:
      case _CalendarEntryType.bonus:
      case _CalendarEntryType.reward:
        return Colors.green.shade700;

      case _CalendarEntryType.withdrawal:
        return Colors.red.shade700;

      case _CalendarEntryType.pendingOrder:
        return Colors.orange.shade800;

      case _CalendarEntryType.checkedOrder:
        return Colors.blue.shade700;
    }
  }

  IconData _entryIcon(_CalendarEntry entry) {
    switch (entry.type) {
      case _CalendarEntryType.launchedOrder:
        return Icons.receipt_long_rounded;

      case _CalendarEntryType.pendingOrder:
        return Icons.hourglass_top_rounded;

      case _CalendarEntryType.checkedOrder:
        return Icons.fact_check_outlined;

      case _CalendarEntryType.bonus:
        return Icons.card_giftcard_rounded;

      case _CalendarEntryType.reward:
        return Icons.stars_rounded;

      case _CalendarEntryType.withdrawal:
        return Icons.account_balance_wallet_rounded;
    }
  }

  // ----------------------------------------------------------
  // COMPONENTE DE RESUMO FINANCEIRO
  // ----------------------------------------------------------

  Widget _metric({
    required String label,
    required int cents,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _formatCurrency(cents),
                  style: TextStyle(
                    fontSize: 13,
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthSummary(List<_CalendarEntry> entries) {
    final income = _income(entries);
    final outgoing = _outgoing(entries);
    final pending = _pending(entries);
    final balance = income - outgoing;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'RESUMO DO MÊS',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _metric(
                  label: 'Entradas',
                  cents: income,
                  color: Colors.green.shade700,
                ),
                const SizedBox(width: 7),
                _metric(
                  label: 'Saídas',
                  cents: outgoing,
                  color: Colors.red.shade700,
                ),
                const SizedBox(width: 7),
                _metric(
                  label: 'Saldo',
                  cents: balance,
                  color: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Icon(
                  Icons.hourglass_top_rounded,
                  size: 15,
                  color: Colors.orange.shade800,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Pedidos aguardando conclusão: ${_formatCurrency(pending)}',
                    style: TextStyle(
                      color: Colors.orange.shade900,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // DIAS DA SEMANA
  // ----------------------------------------------------------

  Widget _buildWeekdayHeader() {
    return Row(
      children: _weekdays.map((day) {
        return Expanded(
          child: Center(
            child: Text(
              day,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ----------------------------------------------------------
  // CELULA DO DIA
  // ----------------------------------------------------------

  Widget _buildDayCell(DateTime date) {
    final inMonth = _sameMonth(date, _visibleMonth);
    final selected = _sameDay(date, _selectedDate);
    final today = _sameDay(date, DateTime.now());

    final dayEntries = _forDay(date);

    final markerColors = <Color>{
      for (final entry in dayEntries) _entryColor(entry),
    }.toList();

    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          setState(() {
            _selectedDate = DateUtils.dateOnly(date);

            if (!inMonth) {
              _visibleMonth = DateTime(date.year, date.month, 1);
            }
          });
        },
        child: Container(
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected || today
                  ? AppColors.primary
                  : AppColors.border.withValues(alpha: 0.45),
              width: selected || today ? 1.4 : 0.6,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                date.day.toString(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected || today
                      ? FontWeight.w900
                      : FontWeight.w600,
                  color: !inMonth
                      ? AppColors.textSecondary.withValues(alpha: 0.35)
                      : selected
                      ? AppColors.primary
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              SizedBox(
                height: 7,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ...markerColors
                        .take(3)
                        .map(
                          (color) => Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    if (dayEntries.length > 3)
                      const Text(
                        '+',
                        style: TextStyle(
                          fontSize: 7,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // GRADE DO CALENDARIO
  // ----------------------------------------------------------

  Widget _buildCalendarGrid() {
    final days = _calendarDays();

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 14, 7, 10),
        child: Column(
          children: [
            _buildWeekdayHeader(),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: days.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 0.88,
              ),
              itemBuilder: (context, index) {
                return _buildDayCell(days[index]);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // LEGENDA
  // ----------------------------------------------------------

  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildLegend() {
    return Wrap(
      spacing: 13,
      runSpacing: 9,
      children: [
        _legendItem('Entradas', Colors.green.shade700),
        _legendItem('Saídas', Colors.red.shade700),
        _legendItem('Pendentes', Colors.orange.shade800),
        _legendItem('Conferidos', Colors.blue.shade700),
      ],
    );
  }

  // ----------------------------------------------------------
  // DETALHAMENTO DO DIA SELECIONADO
  // ----------------------------------------------------------

  Widget _buildDayDetails(List<_CalendarEntry> entries) {
    final income = _income(entries);
    final outgoing = _outgoing(entries);
    final pending = _pending(entries);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.event_note_rounded,
              color: AppColors.primary,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _weekdayDate(_selectedDate),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _metric(
              label: 'Entradas',
              cents: income,
              color: Colors.green.shade700,
            ),
            const SizedBox(width: 7),
            _metric(
              label: 'Saídas',
              cents: outgoing,
              color: Colors.red.shade700,
            ),
            const SizedBox(width: 7),
            _metric(
              label: 'Saldo',
              cents: income - outgoing,
              color: AppColors.primary,
            ),
          ],
        ),
        if (pending > 0) ...[
          const SizedBox(height: 9),
          Text(
            'Pedidos aguardando conclusão: ${_formatCurrency(pending)}',
            style: TextStyle(
              color: Colors.orange.shade900,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (entries.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 32,
                  color: AppColors.textSecondary,
                ),
                SizedBox(height: 8),
                Text(
                  'Nenhuma movimentação nesta data.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          )
        else
          ...entries.map(_buildEntryTile),
      ],
    );
  }

  // ----------------------------------------------------------
  // ITEM DE MOVIMENTACAO
  // ----------------------------------------------------------

  Widget _buildEntryTile(_CalendarEntry entry) {
    final color = _entryColor(entry);

    final amountPrefix = entry.isIncome
        ? '+ '
        : entry.isWithdrawal
        ? '- '
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        leading: CircleAvatar(
          radius: 19,
          backgroundColor: color.withValues(alpha: 0.10),
          child: Icon(_entryIcon(entry), size: 18, color: color),
        ),
        title: Text(
          entry.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Text(
          entry.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
        trailing: SizedBox(
          width: 112,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$amountPrefix${_formatCurrency(entry.amountCents)}',
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (entry.isAwaitingCompletion)
                Text(
                  entry.type == _CalendarEntryType.pendingOrder
                      ? 'PENDENTE'
                      : 'CONFERIDO',
                  style: TextStyle(
                    color: color,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // CONTEUDO PRINCIPAL
  // ----------------------------------------------------------

  Widget _buildBody() {
    final monthlyEntries = _forMonth(_visibleMonth);
    final dailyEntries = _forDay(_selectedDate);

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
              borderRadius: BorderRadius.circular(17),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Mês anterior',
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _monthTitle(_visibleMonth),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        TextButton(
                          onPressed: _goToToday,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 1,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'IR PARA HOJE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Próximo mês',
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 13),
          _buildMonthSummary(monthlyEntries),
          const SizedBox(height: 13),
          _buildCalendarGrid(),
          const SizedBox(height: 10),
          _buildLegend(),
          const SizedBox(height: 22),
          _buildDayDetails(dailyEntries),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // TELA
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FA),
      appBar: AppBar(
        title: const Text(
          'Calendário financeiro',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading && _entries.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _entries.isEmpty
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
                      style: const TextStyle(fontSize: 13),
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
