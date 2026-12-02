import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../services/goal_notification_service.dart';
import '../../models/order_model.dart';
import '../../theme/app_colors.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<OrderModel> _orders = [];

  bool _loading = true;
  bool _isListView = true;

  String? _error;
  String _filter = 'TODOS';
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final result = await AppDatabase.instance.getOrders();

      if (!mounted) return;

      setState(() {
        _orders = result;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Não foi possível carregar os pedidos.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  List<OrderModel> get _filteredOrders {
    final query = _searchController.text.trim().toLowerCase();

    return _orders.where((order) {
      final matchesStatus = _filter == 'TODOS' || order.status == _filter;

      final amount = (order.amountCents / 100).toStringAsFixed(2);
      final brazilianAmount = amount.replaceAll('.', ',');

      final searchable = [
        order.code,
        order.orderNumber,
        order.amountCents.toString(),
        amount,
        brazilianAmount,
        order.notes ?? '',
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchable.contains(query);

      return matchesStatus && matchesSearch;
    }).toList();
  }

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _isSameCalendarDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  String _formatWeekdayDate(DateTime date) {
    const weekdays = [
      'segunda-feira',
      'terça-feira',
      'quarta-feira',
      'quinta-feira',
      'sexta-feira',
      'sábado',
      'domingo',
    ];

    final weekday = weekdays[date.weekday - 1];
    final capitalized = '${weekday[0].toUpperCase()}${weekday.substring(1)}';

    return '$capitalized, ${_formatDate(date)}';
  }

  Widget _buildDateGroups(List<OrderModel> orders) {
    final grouped = <DateTime, List<OrderModel>>{};

    for (final order in orders) {
      final date = _dateOnly(order.createdAt);

      grouped.putIfAbsent(date, () => <OrderModel>[]).add(order);
    }

    final dates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final hasActiveFilters =
        _filter != 'TODOS' || _searchController.text.trim().isNotEmpty;

    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: dates.length,
        separatorBuilder: (_, _) => const SizedBox(height: 9),
        itemBuilder: (context, index) {
          final date = dates[index];
          final dayOrders = grouped[date]!;

          dayOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));

          final count = dayOrders.length;
          final quantity = count == 1 ? '1 pedido' : '$count pedidos';

          final verb = hasActiveFilters
              ? (count == 1 ? 'encontrado' : 'encontrados')
              : (count == 1 ? 'cadastrado' : 'cadastrados');

          return Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppColors.border),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.10),
                child: Text(
                  date.day.toString().padLeft(2, '0'),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              title: Text(
                _formatWeekdayDate(date),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  '$quantity $verb',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.primary,
                size: 25,
              ),
              onTap: () {
                setState(() {
                  _selectedDate = date;
                });
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _openForm({OrderModel? order}) async {
    final result = await showDialog<_OrderFormResult>(
      context: context,
      builder: (context) => _OrderFormDialog(order: order),
    );

    if (result == null || !mounted) return;

    try {
      final database = AppDatabase.instance;

      final createdAt = order?.createdAt ?? DateTime.now();
      final duplicate = await database.orderExists(
        result.orderNumber,
        createdAt: createdAt,
        excludeId: order?.id,
      );

      if (duplicate) {
        throw StateError('DUPLICATE_ORDER');
      }

      if (order == null) {
        await database.insertOrder(
          OrderModel(
            orderNumber: result.orderNumber,
            amountCents: result.amountCents,
            createdAt: createdAt,
            notes: result.notes,
          ),
        );
      } else {
        await database.updateOrder(
          OrderModel(
            id: order.id,
            orderNumber: result.orderNumber,
            amountCents: result.amountCents,
            createdAt: createdAt,
            status: order.status,
            launchedAt: order.launchedAt,
            notes: result.notes,
          ),
        );
      }

      await GoalNotificationService.instance.checkGoalsAndNotify();

      await _loadOrders();

      if (mounted) {
        _showMessage(
          order == null
              ? 'Pedido registrado com sucesso.'
              : 'Pedido atualizado com sucesso.',
        );
      }
    } catch (error) {
      if (!mounted) return;

      final message = error.toString().toLowerCase();

      _showMessage(
        message.contains('duplicate') || message.contains('unique')
            ? 'Este número de pedido já está cadastrado.'
            : 'Não foi possível salvar o pedido. Verifique os dados.',
        isError: true,
      );
    }
  }

  Future<void> _advanceStatus(OrderModel order) async {
    final id = order.id;
    if (id == null || order.status == 'LANCADO') return;

    try {
      final database = AppDatabase.instance;
      if (order.status == 'PENDENTE') {
        final changed = await database.markOrderAsChecked(id);
        if (changed == 0) {
          _showMessage('O pedido nao esta mais pendente.', isError: true);
          await _loadOrders();
          return;
        }
        _showMessage('Pedido conferido. Aguarda o lancamento.');
      } else if (order.status == 'CONFERIDO') {
        final changed = await database.markOrderAsLaunched(id);
        if (changed == 0) {
          _showMessage(
            'Somente pedidos conferidos podem ser lancados.',
            isError: true,
          );
          await _loadOrders();
          return;
        }
        _showMessage('Pedido lancado com sucesso.');
      }

      await GoalNotificationService.instance.checkGoalsAndNotify();
      await _loadOrders();
    } catch (_) {
      _showMessage(
        'Nao foi possivel avancar o status do pedido.',
        isError: true,
      );
    }
  }

  Future<void> _revertToPending(OrderModel order) async {
    final id = order.id;
    if (id == null || order.status == 'PENDENTE') return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Retornar pedido para pendente?'),
        content: const Text(
          'O pedido voltara para PENDENTE. O historico da alteracao sera preservado e, se ja estava lancado, o valor deixara de compor a receita realizada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Retornar para pendente'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final changed = await AppDatabase.instance.markOrderAsPending(id);
      if (changed > 0) {
        _showMessage('Pedido retornou para pendente.');
        await GoalNotificationService.instance.checkGoalsAndNotify();
      }
      await _loadOrders();
    } catch (_) {
      _showMessage('Nao foi possivel reverter o pedido.', isError: true);
    }
  }

  Future<void> _deleteOrder(OrderModel order) async {
    final id = order.id;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir pedido?'),
        content: Text(
          'Deseja excluir permanentemente o pedido #${order.code} '
          'no valor de ${_formatCents(order.amountCents)}?\n\n'
          'O registro e seu histórico de alterações serão removidos. '
          'Essa operação não poderá ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Excluir definitivamente'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final deleted = await AppDatabase.instance.deleteOrder(id);

      await _loadOrders();

      if (!mounted) return;

      if (deleted > 0) {
        _showMessage('Pedido #${order.code} excluído com sucesso.');
      } else {
        _showMessage('O pedido não foi encontrado.', isError: true);
      }
    } catch (_) {
      if (!mounted) return;

      _showMessage('Não foi possível excluir o pedido.', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) {
        setState(() {
          _filter = value;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = _orders
        .where((item) => item.status == 'PENDENTE')
        .length;
    final checkedCount = _orders
        .where((item) => item.status == 'CONFERIDO')
        .length;
    final launchedCount = _orders
        .where((item) => item.status == 'LANCADO')
        .length;

    final visibleOrders = _filteredOrders;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (_selectedDate != null)
                IconButton(
                  tooltip: 'Voltar para as datas',
                  onPressed: () {
                    setState(() {
                      _selectedDate = null;
                    });
                  },
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.primary,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pedidos registrados',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      _selectedDate == null
                          ? 'Acompanhe e gerencie seus registros.'
                          : _formatWeekdayDate(_selectedDate!),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add, size: 19),
                label: const Text('Novo'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 45),
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: _CountCard(
                  title: 'Total',
                  value: _orders.length,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _CountCard(
                  title: 'Pendentes',
                  value: pendingCount,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _CountCard(
                  title: 'Conferidos',
                  value: checkedCount,
                  color: Colors.blue.shade700,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _CountCard(
                  title: 'Lançados',
                  value: launchedCount,
                  color: AppColors.success,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 8,
            children: [
              _filterChip('Todos', 'TODOS'),
              _filterChip('Pendentes', 'PENDENTE'),
              _filterChip('Conferidos', 'CONFERIDO'),
              _filterChip('Lançados', 'LANCADO'),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Buscar código, pedido, valor...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpar busca',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (_selectedDate != null)
                IconButton(
                  tooltip: _isListView ? 'Exibir cartões' : 'Exibir lista',
                  onPressed: () {
                    setState(() {
                      _isListView = !_isListView;
                    });
                  },
                  icon: Icon(
                    _isListView ? Icons.grid_view : Icons.view_list,
                    color: AppColors.primary,
                    size: 27,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          Expanded(child: _buildContent(visibleOrders)),
        ],
      ),
    );
  }

  Widget _buildContent(List<OrderModel> orders) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 38, color: AppColors.error),
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center),
            TextButton(
              onPressed: _loadOrders,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }

    if (_selectedDate == null && orders.isNotEmpty) {
      return _buildDateGroups(orders);
    }

    if (_selectedDate != null) {
      orders = orders.where((order) {
        return _isSameCalendarDay(order.createdAt, _selectedDate!);
      }).toList();
    }

    if (orders.isEmpty) {
      final hasFilters =
          _selectedDate != null ||
          _filter != 'TODOS' ||
          _searchController.text.isNotEmpty;

      return RefreshIndicator(
        onRefresh: _loadOrders,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 65),
            Icon(
              hasFilters ? Icons.search_off : Icons.receipt_long_outlined,
              size: 52,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                _selectedDate != null
                    ? 'Nenhum pedido nesta data'
                    : hasFilters
                    ? 'Nenhum pedido encontrado'
                    : 'Nenhum pedido registrado',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                _selectedDate != null
                    ? 'Nenhum pedido corresponde aos filtros desta data.'
                    : hasFilters
                    ? 'Tente alterar os filtros ou a busca.'
                    : 'Toque em Novo para registrar seu primeiro pedido.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 9),
        itemBuilder: (context, index) {
          final order = orders[index];

          return _isListView
              ? _buildCompactOrderTile(order)
              : _buildOrderCard(order);
        },
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'PENDENTE':
        return 'Pendente';
      case 'CONFERIDO':
        return 'Conferido';
      case 'LANCADO':
        return 'Lançado';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PENDENTE':
        return AppColors.warning;
      case 'CONFERIDO':
        return Colors.blue.shade700;
      case 'LANCADO':
        return AppColors.success;
      default:
        return AppColors.textSecondary;
    }
  }

  Widget _buildCompactOrderTile(OrderModel order) {
    final statusColor = _statusColor(order.status);
    final date = _formatDate(order.createdAt);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        leading: CircleAvatar(
          radius: 21,
          backgroundColor: statusColor.withValues(alpha: 0.12),
          child: Text(
            order.code,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ),
        title: Text('Pedido #${order.code}'),
        subtitle: Text(
          '$date • ${_statusLabel(order.status)}'
          '${order.notes?.isNotEmpty == true ? ' • ${order.notes}' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PopupMenuButton<String>(
              tooltip: 'Mais ações',
              onSelected: (action) {
                if (action == 'edit') {
                  _openForm(order: order);
                } else if (action == 'advance') {
                  _advanceStatus(order);
                } else {
                  _revertToPending(order);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 19),
                      SizedBox(width: 10),
                      Text('Editar'),
                    ],
                  ),
                ),
                if (order.status != 'LANCADO')
                  PopupMenuItem(
                    value: 'advance',
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline, size: 19),
                        const SizedBox(width: 10),
                        Text(
                          order.status == 'PENDENTE'
                              ? 'Marcar como conferido'
                              : 'Marcar como lançado',
                        ),
                      ],
                    ),
                  ),
                if (order.status != 'PENDENTE')
                  const PopupMenuItem(
                    value: 'pending',
                    child: Row(
                      children: [
                        Icon(Icons.undo, size: 19),
                        SizedBox(width: 10),
                        Text('Voltar para pendente'),
                      ],
                    ),
                  ),
              ],
            ),
            IconButton(
              tooltip: 'Excluir pedido',
              visualDensity: VisualDensity.compact,
              onPressed: () => _deleteOrder(order),
              icon: const Icon(
                Icons.delete_outline,
                color: AppColors.error,
                size: 21,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(OrderModel order) {
    final canAdvance = order.status != 'LANCADO';
    final nextLabel = order.status == 'PENDENTE'
        ? 'Marcar como conferido'
        : 'Marcar como lançado';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${order.code}',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _StatusBadge(status: order.status),
              IconButton(
                tooltip: 'Editar pedido',
                onPressed: () => _openForm(order: order),
                icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
              ),
              IconButton(
                tooltip: 'Excluir pedido',
                onPressed: () => _deleteOrder(order),
                icon: const Icon(Icons.delete_outline, color: AppColors.error),
              ),
            ],
          ),
          Text(
            _formatCents(order.amountCents),
            style: const TextStyle(
              color: AppColors.success,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Registrado em ${_formatDate(order.createdAt)}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          if (order.status == 'CONFERIDO') ...[
            const SizedBox(height: 4),
            const Text(
              'Conferido. Aguardando lançamento financeiro.',
              style: TextStyle(color: Colors.blue, fontSize: 11),
            ),
          ],
          if (order.launchedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              'Lançado em ${_formatDateTime(order.launchedAt!)}',
              style: const TextStyle(color: AppColors.success, fontSize: 11),
            ),
          ],
          if (order.notes?.isNotEmpty == true) ...[
            const SizedBox(height: 7),
            Text(
              order.notes!,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
          if (canAdvance) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _advanceStatus(order),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: Text(nextLabel),
              ),
            ),
          ],
          if (order.status != 'PENDENTE') ...[
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _revertToPending(order),
                icon: const Icon(Icons.undo, size: 18),
                label: const Text('Voltar para pendente'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'PENDENTE' => 'Pendente',
      'CONFERIDO' => 'Conferido',
      'LANCADO' => 'Lançado',
      _ => status,
    };
    final color = switch (status) {
      'PENDENTE' => AppColors.warning,
      'CONFERIDO' => Colors.blue.shade700,
      'LANCADO' => AppColors.success,
      _ => AppColors.textSecondary,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  final String title;
  final int value;
  final Color color;

  const _CountCard({
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value.toString(),
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderFormResult {
  final String orderNumber;
  final int amountCents;
  final String? notes;

  const _OrderFormResult({
    required this.orderNumber,
    required this.amountCents,
    this.notes,
  });
}

class _OrderFormDialog extends StatefulWidget {
  final OrderModel? order;

  const _OrderFormDialog({this.order});

  @override
  State<_OrderFormDialog> createState() => _OrderFormDialogState();
}

class _OrderFormDialogState extends State<_OrderFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _numberController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  String? _previewCode;

  @override
  void initState() {
    super.initState();

    final order = widget.order;

    _numberController = TextEditingController(text: order?.orderNumber ?? '');

    _amountController = TextEditingController(
      text: order == null ? '' : _formatInputAmount(order.amountCents),
    );

    _notesController = TextEditingController(text: order?.notes ?? '');

    if (order != null) {
      _previewCode = order.code;
    }
  }

  @override
  void dispose() {
    _numberController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _updatePreview(String value) {
    try {
      final code = OrderModel.codeFromOrderNumber(value);

      setState(() {
        _previewCode = code;
      });
    } catch (_) {
      setState(() {
        _previewCode = null;
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final cents = _parseCents(_amountController.text);

    if (cents == null) return;

    Navigator.of(context).pop(
      _OrderFormResult(
        orderNumber: _numberController.text,
        amountCents: cents,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.order != null;

    return AlertDialog(
      title: Text(editing ? 'Editar pedido' : 'Novo pedido'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Número do pedido',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: _numberController,
                onChanged: _updatePreview,
                decoration: const InputDecoration(
                  hintText: 'Digite o número completo',
                  prefixIcon: Icon(Icons.receipt_long_outlined),
                ),
                validator: (value) {
                  try {
                    OrderModel.codeFromOrderNumber(value ?? '');
                    return null;
                  } catch (_) {
                    return 'Informe um número com pelo menos 4 dígitos.';
                  }
                },
              ),
              if (_previewCode != null) ...[
                const SizedBox(height: 9),
                Container(
                  padding: const EdgeInsets.all(11),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF0FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Código identificado: $_previewCode',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 17),
              const Text(
                'Valor do pedido',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  hintText: '0,00',
                  prefixText: 'R\$ ',
                  prefixIcon: Icon(Icons.attach_money),
                ),
                validator: (value) {
                  final cents = _parseCents(value ?? '');

                  if (cents == null || cents <= 0) {
                    return 'Informe um valor válido.';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 17),
              const Text(
                'Observações (opcional)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Detalhes adicionais',
                  prefixIcon: Icon(Icons.notes),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save_outlined, size: 18),
          label: const Text('Salvar'),
        ),
      ],
    );
  }
}

int? _parseCents(String value) {
  var normalized = value
      .trim()
      .replaceAll('R\$', '')
      .replaceAll('r\$', '')
      .replaceAll(' ', '');

  if (normalized.contains(',')) {
    normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
  }

  final amount = double.tryParse(normalized);

  if (amount == null || !amount.isFinite || amount <= 0) {
    return null;
  }

  return (amount * 100).round();
}

String _formatCents(int cents) {
  final raw = (cents / 100).toStringAsFixed(2);
  final parts = raw.split('.');

  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );

  return 'R\$ $whole,${parts[1]}';
}

String _formatInputAmount(int cents) {
  return (cents / 100).toStringAsFixed(2).replaceAll('.', ',');
}

String _formatDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}

String _formatDateTime(DateTime date) {
  return '${_formatDate(date)} '
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';
}
