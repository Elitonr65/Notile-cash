import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../models/order_model.dart';
import '../../models/bonus_model.dart';
import '../../models/withdrawal_model.dart';

import '../../theme/app_colors.dart';
import '../pedidos/orders_screen.dart';
import '../ganhos/gains_screen.dart';
import '../saques/withdrawals_screen.dart';
import '../relatorios/reports_screen.dart';
import '../calculadora/calculator_screen.dart';
import '../backup/backup_restore_screen.dart';
import '../metas/goals_screen.dart';
import '../calendario/financial_calendar_screen.dart';
import '../comparativos/performance_comparison_screen.dart';
import '../ajuda/help_center_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  void _navigateTo(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _openBackupRestore() {
    Navigator.of(context).pop();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final restored = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const BackupRestoreScreen()),
      );

      if (restored == true && mounted) {
        setState(() {
          _selectedIndex = 0;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Backup restaurado. Dados atualizados.'),
          ),
        );
      }
    });
  }

  void _selectDrawerPage(int index) {
    Navigator.of(context).pop();
    _navigateTo(index);
  }

  void _openDrawerTool({required bool openGoals}) {
    Navigator.of(context).pop();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              openGoals ? const GoalsScreen() : const CalculatorScreen(),
        ),
      );
    });
  }

  void _openHelpCenter() {
    Navigator.of(context).pop();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const HelpCenterScreen()));
    });
  }

  void _openComparisons() {
    Navigator.of(context).pop();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const PerformanceComparisonScreen(),
        ),
      );
    });
  }

  void _openCalendar() {
    Navigator.of(context).pop();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const FinancialCalendarScreen(),
        ),
      );
    });
  }

  Widget _buildCurrentPage() {
    switch (_selectedIndex) {
      case 0:
        return DashboardPage(onNavigate: _navigateTo);
      case 1:
        return const OrdersScreen();
      case 2:
        return const GainsScreen();
      case 3:
        return const WithdrawalsScreen();
      case 4:
        return const ReportsScreen();
      default:
        return DashboardPage(onNavigate: _navigateTo);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (menuContext) => IconButton(
            tooltip: 'Abrir menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () {
              Scaffold.of(menuContext).openDrawer();
            },
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: Colors.white,
                size: 21,
              ),
            ),
            const SizedBox(width: 11),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NOTILE CASH',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  'CONTROLE FINANCEIRO',
                  style: TextStyle(
                    fontSize: 9,
                    color: AppColors.textSecondary,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sobre o NOTILE CASH',
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              showAboutDialog(
                context: context,
                applicationName: 'NOTILE CASH',
                applicationLegalese:
                    'Powered by NOTILE\nSustain Solution Technology',
              );
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: [
                DrawerHeader(
                  margin: EdgeInsets.zero,
                  decoration: const BoxDecoration(color: AppColors.primary),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          width: 43,
                          height: 43,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_rounded,
                            color: Colors.white,
                            size: 25,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'NOTILE CASH',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 19,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const Text(
                          'CONTROLE FINANCEIRO',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 5),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'NAVEGACAO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),

                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: const Text('Inicio'),
                  selected: _selectedIndex == 0,
                  onTap: () => _selectDrawerPage(0),
                ),

                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: const Text('Pedidos'),
                  selected: _selectedIndex == 1,
                  onTap: () => _selectDrawerPage(1),
                ),

                ListTile(
                  leading: const Icon(Icons.card_giftcard_outlined),
                  title: const Text('Ganhos e recompensas'),
                  selected: _selectedIndex == 2,
                  onTap: () => _selectDrawerPage(2),
                ),

                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Saques'),
                  selected: _selectedIndex == 3,
                  onTap: () => _selectDrawerPage(3),
                ),

                ListTile(
                  leading: const Icon(Icons.bar_chart_rounded),
                  title: const Text('Relatorios'),
                  selected: _selectedIndex == 4,
                  onTap: () => _selectDrawerPage(4),
                ),

                const Divider(height: 24),

                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 5),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'ACESSO RAPIDO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),

                ListTile(
                  leading: const Icon(
                    Icons.calendar_month_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Calendário financeiro'),
                  subtitle: const Text('Movimentações por dia e mês'),
                  onTap: _openCalendar,
                ),
                ListTile(
                  leading: const Icon(
                    Icons.compare_arrows_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Comparativos de desempenho'),
                  subtitle: const Text('Evolução financeira entre períodos'),
                  onTap: _openComparisons,
                ),
                ListTile(
                  leading: const Icon(
                    Icons.help_outline_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Central de ajuda'),
                  subtitle: const Text('Dúvidas e orientações do aplicativo'),
                  onTap: _openHelpCenter,
                ),
                ListTile(
                  leading: const Icon(
                    Icons.flag_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Metas financeiras'),
                  subtitle: const Text('Diaria, semanal e mensal'),
                  onTap: () => _openDrawerTool(openGoals: true),
                ),

                ListTile(
                  leading: const Icon(
                    Icons.calculate_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Calculadora financeira'),
                  subtitle: const Text('Valor medio e pedidos por dia'),
                  onTap: () => _openDrawerTool(openGoals: false),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.backup_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Backup e restauração'),
                  subtitle: const Text('Proteger e recuperar seus dados'),
                  onTap: _openBackupRestore,
                ),

                const SizedBox(height: 12),

                const Divider(height: 1),

                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'POWERED BY NOTILE\nSustain Solution Technology',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: _buildCurrentPage(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _navigateTo,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Pedidos',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Ganhos',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Saques',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Relatórios',
          ),
        ],
      ),
    );
  }
}

class DashboardPage extends StatefulWidget {
  final ValueChanged<int> onNavigate;

  const DashboardPage({super.key, required this.onNavigate});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _loading = true;
  String? _error;

  List<OrderModel> _orders = [];
  List<BonusModel> _bonuses = [];
  List<RewardModel> _rewards = [];
  List<WithdrawalModel> _withdrawals = [];

  Map<String, int> _overall = {};
  Map<String, int> _today = {};
  Map<String, int> _week = {};
  Map<String, int> _month = {};

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final database = AppDatabase.instance;
      final now = DateTime.now();

      final todayStart = DateTime(now.year, now.month, now.day);

      final todayEnd = todayStart
          .add(const Duration(days: 1))
          .subtract(const Duration(microseconds: 1));

      final weekStart = todayStart.subtract(
        Duration(days: todayStart.weekday - 1),
      );

      final monthStart = DateTime(now.year, now.month, 1);

      final overall = await database.getFinancialSummary();

      final today = await database.getFinancialSummary(
        start: todayStart,
        end: todayEnd,
      );

      final week = await database.getFinancialSummary(
        start: weekStart,
        end: todayEnd,
      );

      final month = await database.getFinancialSummary(
        start: monthStart,
        end: todayEnd,
      );

      final orders = await database.getOrders();
      final bonuses = await database.getBonuses();
      final rewards = await database.getRewards();
      final withdrawals = await database.getWithdrawals();

      if (!mounted) return;

      setState(() {
        _overall = overall;
        _today = today;
        _week = week;
        _month = month;

        _orders = orders;
        _bonuses = bonuses;
        _rewards = rewards;
        _withdrawals = withdrawals;

        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Não foi possível carregar o painel financeiro.';
        _loading = false;
      });
    }
  }

  int _value(Map<String, int> summary, String key) {
    return summary[key] ?? 0;
  }

  int _income(Map<String, int> summary) {
    return _value(summary, 'orders') +
        _value(summary, 'bonuses') +
        _value(summary, 'rewards');
  }

  String _money(int cents) {
    final raw = (cents.abs() / 100).toStringAsFixed(2);
    final parts = raw.split('.');

    final whole = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    final prefix = cents < 0 ? '-R\$ ' : 'R\$ ';

    return '$prefix$whole,${parts[1]}';
  }

  String _date(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  List<_DailyIncome> get _dailyData {
    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);

    return List.generate(7, (index) {
      final date = today.subtract(Duration(days: 6 - index));

      var orders = 0;
      var bonuses = 0;
      var rewards = 0;

      for (final order in _orders) {
        if (order.status != 'LANCADO') continue;

        final launchedDate = order.launchedAt ?? order.createdAt;

        if (_sameDay(launchedDate, date)) {
          orders += order.amountCents;
        }
      }

      for (final bonus in _bonuses) {
        if (_sameDay(bonus.createdAt, date)) {
          bonuses += bonus.amountCents;
        }
      }

      for (final reward in _rewards) {
        if (_sameDay(reward.createdAt, date)) {
          rewards += reward.amountCents;
        }
      }

      return _DailyIncome(
        date: date,
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
      );
    });
  }

  List<_DashboardMovement> get _recentMovements {
    final movements = <_DashboardMovement>[];

    for (final order in _orders) {
      final date = order.status == 'LANCADO'
          ? order.launchedAt ?? order.createdAt
          : order.createdAt;

      movements.add(
        _DashboardMovement(
          title: 'Pedido #${order.code}',
          subtitle: order.status == 'LANCADO'
              ? 'Pedido lançado'
              : order.status == 'CONFERIDO'
              ? 'Pedido conferido'
              : 'Pedido pendente',
          amountCents: order.amountCents,
          date: date,
          icon: Icons.receipt_long_outlined,
          color: order.status == 'LANCADO'
              ? AppColors.primary
              : order.status == 'CONFERIDO'
              ? Colors.blue.shade700
              : AppColors.warning,
        ),
      );
    }

    for (final bonus in _bonuses) {
      movements.add(
        _DashboardMovement(
          title: bonus.description,
          subtitle: 'Bonus • ${bonus.category}',
          amountCents: bonus.amountCents,
          date: bonus.createdAt,
          icon: Icons.card_giftcard,
          color: AppColors.success,
        ),
      );
    }

    for (final reward in _rewards) {
      movements.add(
        _DashboardMovement(
          title: reward.description,
          subtitle: 'Recompensa',
          amountCents: reward.amountCents,
          date: reward.createdAt,
          icon: Icons.emoji_events_outlined,
          color: AppColors.warning,
        ),
      );
    }

    for (final withdrawal in _withdrawals) {
      movements.add(
        _DashboardMovement(
          title: 'Saque',
          subtitle: withdrawal.notes?.isNotEmpty == true
              ? withdrawal.notes!
              : 'Retirada financeira',
          amountCents: withdrawal.amountCents,
          date: withdrawal.createdAt,
          icon: Icons.south_west_rounded,
          color: AppColors.error,
          isWithdrawal: true,
        ),
      );
    }

    movements.sort((a, b) => b.date.compareTo(a.date));

    return movements.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Olá!',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Acompanhe seus ganhos e movimentações.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 20),

            BalanceCard(
              balanceCents: _value(_overall, 'balance'),
              pendingOrders: _orders
                  .where((order) => order.status == 'PENDENTE')
                  .length,
              checkedOrders: _orders
                  .where((order) => order.status == 'CONFERIDO')
                  .length,
              loading: _loading,
            ),

            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
              TextButton(
                onPressed: _loadDashboard,
                child: const Text('Tentar novamente'),
              ),
            ],

            const SizedBox(height: 24),

            const SectionTitle(title: 'Resumo dos ganhos'),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _PeriodCard(
                    title: 'Hoje',
                    value: _money(_income(_today)),
                    icon: Icons.today_outlined,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _PeriodCard(
                    title: 'Semana',
                    value: _money(_income(_week)),
                    icon: Icons.date_range_outlined,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _PeriodCard(
                    title: 'Mês',
                    value: _money(_income(_month)),
                    icon: Icons.calendar_month_outlined,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            const SectionTitle(title: 'Composição financeira'),
            const SizedBox(height: 12),

            _CompositionCard(
              orders: _value(_overall, 'orders'),
              bonuses: _value(_overall, 'bonuses'),
              rewards: _value(_overall, 'rewards'),
              withdrawals: _value(_overall, 'withdrawals'),
              money: _money,
            ),

            const SizedBox(height: 24),

            const SectionTitle(title: 'Evolução dos últimos 7 dias'),
            const SizedBox(height: 12),

            _DailyIncomeChart(data: _dailyData, money: _money),

            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SectionTitle(title: 'Acesso rápido'),
                IconButton(
                  tooltip: 'Atualizar painel',
                  onPressed: _loadDashboard,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),

            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.85,
              children: [
                ShortcutCard(
                  title: 'Novo pedido',
                  icon: Icons.add_circle_outline,
                  onTap: () => widget.onNavigate(1),
                ),
                ShortcutCard(
                  title: 'Bônus e recompensas',
                  icon: Icons.card_giftcard_outlined,
                  onTap: () => widget.onNavigate(2),
                ),
                ShortcutCard(
                  title: 'Relatórios',
                  icon: Icons.bar_chart_rounded,
                  onTap: () => widget.onNavigate(4),
                ),
                ShortcutCard(
                  title: 'Registrar saque',
                  icon: Icons.account_balance_wallet_outlined,
                  onTap: () => widget.onNavigate(3),
                ),
              ],
            ),

            const SizedBox(height: 24),

            const SectionTitle(title: 'Planejamento financeiro'),

            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.85,
              children: [
                ShortcutCard(
                  title: 'Metas financeiras',
                  icon: Icons.flag_outlined,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GoalsScreen(),
                      ),
                    );
                  },
                ),
                ShortcutCard(
                  title: 'Calculadora financeira',
                  icon: Icons.calculate_outlined,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CalculatorScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SectionTitle(title: 'Últimas movimentações'),
                TextButton(
                  onPressed: () => widget.onNavigate(4),
                  child: const Text('Ver relatórios'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            if (_loading && _recentMovements.isEmpty)
              const Center(child: CircularProgressIndicator())
            else if (_recentMovements.isEmpty)
              const EmptyMovementsCard()
            else
              ..._recentMovements.map(
                (movement) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _MovementTile(
                    movement: movement,
                    money: _money,
                    date: _date,
                  ),
                ),
              ),

            const SizedBox(height: 16),

            const Center(
              child: Text(
                'POWERED BY NOTILE\nSustain Solution Technology',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BalanceCard extends StatefulWidget {
  final int balanceCents;
  final int pendingOrders;
  final int checkedOrders;
  final bool loading;

  const BalanceCard({
    super.key,
    required this.balanceCents,
    required this.pendingOrders,
    required this.checkedOrders,
    required this.loading,
  });

  @override
  State<BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<BalanceCard> {
  bool _hidden = true;

  String _money(int cents) {
    final raw = (cents.abs() / 100).toStringAsFixed(2);
    final parts = raw.split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return '${cents < 0 ? '-R\$ ' : 'R\$ '}$whole,${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final description = widget.balanceCents < 0
        ? 'Os saques superam as receitas registradas.'
        : widget.pendingOrders + widget.checkedOrders > 0
        ? '${widget.pendingOrders} pendente(s) e ${widget.checkedOrders} conferido(s) ainda nao compoem o saldo.'
        : 'Saldo calculado com receitas lançadas e saques.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white70,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'SALDO DISPONÍVEL',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
                ),
              ),
              IconButton(
                tooltip: _hidden ? 'Mostrar saldo' : 'Ocultar saldo',
                onPressed: () => setState(() => _hidden = !_hidden),
                color: Colors.white,
                icon: Icon(
                  _hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 21,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Semantics(
            label: _hidden ? 'Saldo oculto' : 'Saldo disponível',
            child: Text(
              widget.loading
                  ? 'Calculando...'
                  : _hidden
                  ? 'R\$ ••••••'
                  : _money(widget.balanceCents),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            widget.loading ? 'Atualizando dados financeiros.' : description,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _PeriodCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 105),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 19),
          const SizedBox(height: 9),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompositionCard extends StatelessWidget {
  final int orders;
  final int bonuses;
  final int rewards;
  final int withdrawals;
  final String Function(int) money;

  const _CompositionCard({
    required this.orders,
    required this.bonuses,
    required this.rewards,
    required this.withdrawals,
    required this.money,
  });

  @override
  Widget build(BuildContext context) {
    final total = orders + bonuses + rewards;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Distribuição das receitas registradas',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 13,
              child: total == 0
                  ? Container(color: AppColors.border)
                  : Row(
                      children: [
                        if (orders > 0)
                          Expanded(
                            flex: orders,
                            child: Container(color: AppColors.primary),
                          ),
                        if (bonuses > 0)
                          Expanded(
                            flex: bonuses,
                            child: Container(color: AppColors.success),
                          ),
                        if (rewards > 0)
                          Expanded(
                            flex: rewards,
                            child: Container(color: AppColors.warning),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),
          _CompositionLine(
            title: 'Pedidos lançados',
            amount: money(orders),
            color: AppColors.primary,
          ),
          const SizedBox(height: 9),
          _CompositionLine(
            title: 'Bônus',
            amount: money(bonuses),
            color: AppColors.success,
          ),
          const SizedBox(height: 9),
          _CompositionLine(
            title: 'Recompensas',
            amount: money(rewards),
            color: AppColors.warning,
          ),
          const Divider(height: 20),
          _CompositionLine(
            title: 'Saques',
            amount: money(withdrawals),
            color: AppColors.error,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Entradas totais',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                money(total),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompositionLine extends StatelessWidget {
  final String title;
  final String amount;
  final Color color;

  const _CompositionLine({
    required this.title,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
        Text(
          amount,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _DailyIncome {
  final DateTime date;
  final int orders;
  final int bonuses;
  final int rewards;

  const _DailyIncome({
    required this.date,
    required this.orders,
    required this.bonuses,
    required this.rewards,
  });

  int get total => orders + bonuses + rewards;
}

class _DailyIncomeChart extends StatelessWidget {
  final List<_DailyIncome> data;
  final String Function(int) money;

  const _DailyIncomeChart({required this.data, required this.money});

  double _height(int value, double scale) {
    if (value <= 0 || scale <= 0) return 0;

    return (value * scale).clamp(3.0, 108.0).toDouble();
  }

  String _weekday(DateTime date) {
    const labels = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sab'];

    return labels[date.weekday % 7];
  }

  @override
  Widget build(BuildContext context) {
    final maximum = data.fold<int>(
      0,
      (largest, item) => item.total > largest ? item.total : largest,
    );

    final scale = maximum == 0 ? 0.0 : 108.0 / maximum;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Entradas por dia',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 142,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: data.map((item) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  width: 19,
                                  height: _height(item.rewards, scale),
                                  decoration: const BoxDecoration(
                                    color: AppColors.warning,
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(3),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 19,
                                  height: _height(item.bonuses, scale),
                                  color: AppColors.success,
                                ),
                                Container(
                                  width: 19,
                                  height: _height(item.orders, scale),
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.vertical(
                                      bottom: Radius.circular(3),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          _weekday(item.date),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 13,
            runSpacing: 8,
            children: const [
              _ChartLegend(color: AppColors.primary, label: 'Pedidos'),
              _ChartLegend(color: AppColors.success, label: 'Bônus'),
              _ChartLegend(color: AppColors.warning, label: 'Recompensas'),
            ],
          ),
          if (maximum == 0) ...[
            const SizedBox(height: 10),
            const Text(
              'Ainda não existem entradas lançadas neste período.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Total exibido no período: ${money(data.fold<int>(0, (sum, item) => sum + item.total))}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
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
}

class _DashboardMovement {
  final String title;
  final String subtitle;
  final int amountCents;
  final DateTime date;
  final IconData icon;
  final Color color;
  final bool isWithdrawal;

  const _DashboardMovement({
    required this.title,
    required this.subtitle,
    required this.amountCents,
    required this.date,
    required this.icon,
    required this.color,
    this.isWithdrawal = false,
  });
}

class _MovementTile extends StatelessWidget {
  final _DashboardMovement movement;
  final String Function(int) money;
  final String Function(DateTime) date;

  const _MovementTile({
    required this.movement,
    required this.money,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        leading: CircleAvatar(
          backgroundColor: movement.color.withValues(alpha: 0.10),
          child: Icon(movement.icon, color: movement.color),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                movement.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '${movement.isWithdrawal ? '-' : ''}${money(movement.amountCents)}',
              style: TextStyle(
                color: movement.color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
        subtitle: Text(
          '${date(movement.date)} • ${movement.subtitle}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
        ),
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 105),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 19),
          const SizedBox(height: 9),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ShortcutCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const ShortcutCard({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF0FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;

  const SectionTitle({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class EmptyMovementsCard extends StatelessWidget {
  const EmptyMovementsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            color: AppColors.textSecondary,
            size: 32,
          ),
          SizedBox(height: 10),
          Text(
            'Nenhuma movimentação registrada',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Seus pedidos, bônus e saques aparecerão aqui.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class ModulePlaceholderPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const ModulePlaceholderPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0FF),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icon, color: AppColors.primary, size: 40),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              style: const TextStyle(
                fontSize: 23,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0FF),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Text(
                'Módulo em desenvolvimento',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
