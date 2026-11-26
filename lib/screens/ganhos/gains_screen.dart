import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../services/goal_notification_service.dart';
import '../../models/bonus_model.dart';
import '../../models/order_model.dart';
import '../../theme/app_colors.dart';

enum _GainType { bonus, reward }

class GainsScreen extends StatefulWidget {
  const GainsScreen({super.key});

  @override
  State<GainsScreen> createState() => _GainsScreenState();
}

class _GainsScreenState extends State<GainsScreen> {
  List<BonusModel> _bonuses = [];
  List<RewardModel> _rewards = [];
  List<OrderModel> _orders = [];

  bool _loading = true;
  String? _error;

  _GainType _selectedType = _GainType.bonus;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final bonuses = await AppDatabase.instance.getBonuses();
      final rewards = await AppDatabase.instance.getRewards();
      final orders = await AppDatabase.instance.getOrders();

      if (!mounted) return;

      setState(() {
        _bonuses = bonuses;
        _rewards = rewards;
        _orders = orders;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Não foi possível carregar os ganhos.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  int get _bonusTotal =>
      _bonuses.fold(0, (sum, item) => sum + item.amountCents);

  int get _rewardTotal =>
      _rewards.fold(0, (sum, item) => sum + item.amountCents);

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _sameCalendarDay(DateTime first, DateTime second) {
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

  Widget _buildDateGroups(List<DateTime> dates) {
    final grouped = <DateTime, int>{};

    for (final value in dates) {
      final day = _dateOnly(value);
      grouped[day] = (grouped[day] ?? 0) + 1;
    }

    final orderedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: orderedDates.length,
        separatorBuilder: (_, _) => const SizedBox(height: 9),
        itemBuilder: (context, index) {
          final date = orderedDates[index];
          final count = grouped[date]!;
          return Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 6,
              ),
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.10),
                child: Text(
                  date.day.toString().padLeft(2, '0'),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              title: Text(
                _formatWeekdayDate(date),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                count == 1
                    ? '1 registro cadastrado'
                    : '$count registros cadastrados',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.primary,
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

  Future<void> _openForm({
    bool createBonus = true,
    BonusModel? bonus,
    RewardModel? reward,
  }) async {
    final isBonus = bonus != null || (reward == null && createBonus);
    final orders = await AppDatabase.instance.getOrders();
    if (!mounted) return;

    final result = await showDialog<_GainFormResult>(
      context: context,
      builder: (_) => _GainFormDialog(
        isBonus: isBonus,
        bonus: bonus,
        reward: reward,
        orders: orders,
      ),
    );

    if (result == null || !mounted) return;

    try {
      final editing = bonus != null || reward != null;

      if (bonus != null) {
        final model = BonusModel(
          id: bonus.id,
          description: result.description,
          amountCents: result.amountCents,
          category: result.category,
          createdAt: result.createdAt,
          notes: result.notes,
          orderId: result.orderId,
        );

        await AppDatabase.instance.updateBonus(model);
      } else if (reward != null) {
        final model = RewardModel(
          id: reward.id,
          description: result.description,
          amountCents: result.amountCents,
          createdAt: result.createdAt,
          notes: result.notes,
        );

        await AppDatabase.instance.updateReward(model);
      } else if (createBonus) {
        final model = BonusModel(
          description: result.description,
          amountCents: result.amountCents,
          category: result.category,
          createdAt: result.createdAt,
          notes: result.notes,
          orderId: result.orderId,
        );

        await AppDatabase.instance.insertBonus(model);
      } else {
        final model = RewardModel(
          description: result.description,
          amountCents: result.amountCents,
          createdAt: result.createdAt,
          notes: result.notes,
        );

        await AppDatabase.instance.insertReward(model);
      }

      await GoalNotificationService.instance.checkGoalsAndNotify();

      await _loadData();

      if (mounted) {
        _showMessage(
          editing
              ? 'Registro atualizado com sucesso.'
              : 'Registro salvo com sucesso.',
        );
      }
    } catch (_) {
      if (!mounted) return;

      _showMessage('Não foi possível salvar o registro.', isError: true);
    }
  }

  Future<bool> _confirmDelete(String description) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir registro?'),
        content: Text(
          'Deseja excluir "$description" permanentemente? '
          'Esta operação não poderá ser desfeita.',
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
            icon: const Icon(Icons.delete_outline),
            label: const Text('Excluir'),
          ),
        ],
      ),
    );

    return result == true;
  }

  Future<void> _deleteBonus(BonusModel bonus) async {
    final id = bonus.id;
    if (id == null) return;

    if (!await _confirmDelete(bonus.description)) return;
    if (!mounted) return;

    try {
      final deleted = await AppDatabase.instance.deleteBonus(id);

      await _loadData();

      if (!mounted) return;

      _showMessage(
        deleted > 0 ? 'Bônus excluído.' : 'Registro não encontrado.',
        isError: deleted == 0,
      );
    } catch (_) {
      if (!mounted) return;
      _showMessage('Falha ao excluir bônus.', isError: true);
    }
  }

  Future<void> _deleteReward(RewardModel reward) async {
    final id = reward.id;
    if (id == null) return;

    if (!await _confirmDelete(reward.description)) return;
    if (!mounted) return;

    try {
      final deleted = await AppDatabase.instance.deleteReward(id);

      await _loadData();

      if (!mounted) return;

      _showMessage(
        deleted > 0 ? 'Recompensa excluída.' : 'Registro não encontrado.',
        isError: deleted == 0,
      );
    } catch (_) {
      if (!mounted) return;
      _showMessage('Falha ao excluir recompensa.', isError: true);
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

  @override
  Widget build(BuildContext context) {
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
                      'Ganhos',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      _selectedDate == null
                          ? 'Gerencie seus bônus e recompensas.'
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
                onPressed: () =>
                    _openForm(createBonus: _selectedType == _GainType.bonus),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Novo'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _SummaryCard(
                  title: 'Total de bônus',
                  amountCents: _bonusTotal,
                  color: AppColors.primary,
                  icon: Icons.card_giftcard,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _SummaryCard(
                  title: 'Recompensas',
                  amountCents: _rewardTotal,
                  color: AppColors.success,
                  icon: Icons.emoji_events_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<_GainType>(
            segments: const [
              ButtonSegment(
                value: _GainType.bonus,
                label: Text('Bônus'),
                icon: Icon(Icons.card_giftcard),
              ),
              ButtonSegment(
                value: _GainType.reward,
                label: Text('Recompensas'),
                icon: Icon(Icons.emoji_events_outlined),
              ),
            ],
            selected: {_selectedType},
            onSelectionChanged: (selection) {
              setState(() {
                _selectedType = selection.first;
                _selectedDate = null;
              });
            },
          ),
          const SizedBox(height: 12),
          Expanded(child: _buildContent()),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'POWERED BY NOTILE\nSustain Solution Technology',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(
              onPressed: _loadData,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }

    return _selectedType == _GainType.bonus
        ? _buildBonusList()
        : _buildRewardList();
  }

  Widget _buildEmptyList(String message) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 65),
          const Icon(
            Icons.receipt_long_outlined,
            size: 50,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Toque em Novo para registrar.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBonusList() {
    if (_bonuses.isEmpty) {
      return _buildEmptyList('Nenhum bônus registrado.');
    }

    if (_selectedDate == null) {
      return _buildDateGroups(_bonuses.map((item) => item.createdAt).toList());
    }

    final visibleBonuses = _bonuses
        .where((item) => _sameCalendarDay(item.createdAt, _selectedDate!))
        .toList();

    if (visibleBonuses.isEmpty) {
      return _buildEmptyList('Nenhum bônus registrado nesta data.');
    }

    visibleBonuses.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: visibleBonuses.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final bonus = visibleBonuses[index];
          OrderModel? linkedOrder;

          for (final order in _orders) {
            if (order.id != null && order.id == bonus.orderId) {
              linkedOrder = order;
              break;
            }
          }

          return _gainTile(
            description: bonus.description,
            amountCents: bonus.amountCents,
            date: bonus.createdAt,
            detail: [
              bonus.category,
              if (linkedOrder != null) 'Pedido #${linkedOrder.code}',
              if (bonus.notes?.isNotEmpty == true) bonus.notes!,
            ].join(' • '),
            onEdit: () => _openForm(bonus: bonus),
            onDelete: () => _deleteBonus(bonus),
          );
        },
      ),
    );
  }

  Widget _buildRewardList() {
    if (_rewards.isEmpty) {
      return _buildEmptyList('Nenhuma recompensa registrada.');
    }

    if (_selectedDate == null) {
      return _buildDateGroups(_rewards.map((item) => item.createdAt).toList());
    }

    final visibleRewards = _rewards
        .where((item) => _sameCalendarDay(item.createdAt, _selectedDate!))
        .toList();

    if (visibleRewards.isEmpty) {
      return _buildEmptyList('Nenhuma recompensa registrada nesta data.');
    }

    visibleRewards.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: visibleRewards.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final reward = visibleRewards[index];

          return _gainTile(
            description: reward.description,
            amountCents: reward.amountCents,
            date: reward.createdAt,
            detail: reward.notes ?? 'Recompensa',
            onEdit: () => _openForm(createBonus: false, reward: reward),
            onDelete: () => _deleteReward(reward),
          );
        },
      ),
    );
  }

  Widget _gainTile({
    required String description,
    required int amountCents,
    required DateTime date,
    required String detail,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFEAF0FF),
          child: Icon(
            _selectedType == _GainType.bonus
                ? Icons.card_giftcard
                : Icons.emoji_events_outlined,
            color: AppColors.primary,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              _formatCents(amountCents),
              style: const TextStyle(
                color: AppColors.success,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
        subtitle: Text(
          '${_formatDate(date)} • $detail',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              onEdit();
            } else {
              onDelete();
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 19),
                  SizedBox(width: 9),
                  Text('Editar'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppColors.error, size: 19),
                  SizedBox(width: 9),
                  Text('Excluir', style: TextStyle(color: AppColors.error)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final int amountCents;
  final Color color;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.amountCents,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 7),
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatCents(amountCents),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GainFormResult {
  final String description;
  final int amountCents;
  final DateTime createdAt;
  final String category;
  final String? notes;
  final int? orderId;

  const _GainFormResult({
    required this.description,
    required this.amountCents,
    required this.createdAt,
    required this.category,
    this.notes,
    this.orderId,
  });
}

class _GainFormDialog extends StatefulWidget {
  final bool isBonus;
  final BonusModel? bonus;
  final RewardModel? reward;
  final List<OrderModel> orders;

  const _GainFormDialog({
    required this.isBonus,
    this.bonus,
    this.reward,
    required this.orders,
  });

  @override
  State<_GainFormDialog> createState() => _GainFormDialogState();
}

class _GainFormDialogState extends State<_GainFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _descriptionController;
  late final TextEditingController _amountController;
  late final TextEditingController _categoryController;
  late final TextEditingController _notesController;

  late DateTime _date;
  int? _selectedOrderId;

  @override
  void initState() {
    super.initState();

    final bonus = widget.bonus;
    final reward = widget.reward;

    _descriptionController = TextEditingController(
      text: bonus?.description ?? reward?.description ?? '',
    );

    final existingAmount = bonus?.amountCents ?? reward?.amountCents;

    _amountController = TextEditingController(
      text: existingAmount == null
          ? ''
          : (existingAmount / 100).toStringAsFixed(2).replaceAll('.', ','),
    );

    _categoryController = TextEditingController(
      text: bonus?.category ?? 'Geral',
    );

    _notesController = TextEditingController(
      text: bonus?.notes ?? reward?.notes ?? '',
    );

    _date = bonus?.createdAt ?? reward?.createdAt ?? DateTime.now();
    final existingOrderId = bonus?.orderId;

    _selectedOrderId = widget.orders.any((order) => order.id == existingOrderId)
        ? existingOrderId
        : null;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    _categoryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected != null && mounted) {
      setState(() {
        _date = DateTime(
          selected.year,
          selected.month,
          selected.day,
          _date.hour,
          _date.minute,
        );
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final cents = _parseCents(_amountController.text);

    if (cents == null) return;

    Navigator.of(context).pop(
      _GainFormResult(
        description: _descriptionController.text.trim(),
        amountCents: cents,
        createdAt: _date,
        orderId: widget.isBonus ? _selectedOrderId : null,
        category: _categoryController.text.trim().isEmpty
            ? 'Geral'
            : _categoryController.text.trim(),
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.bonus != null || widget.reward != null;

    return AlertDialog(
      title: Text(
        editing
            ? (widget.isBonus ? 'Editar bônus' : 'Editar recompensa')
            : (widget.isBonus ? 'Novo bônus' : 'Nova recompensa'),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Descrição',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: _descriptionController,
                maxLength: 70,
                decoration: const InputDecoration(
                  hintText: 'Ex.: Bônus por meta',
                  prefixIcon: Icon(Icons.edit_note),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Informe a descrição.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              if (widget.isBonus) ...[
                const Text(
                  'Categoria',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 7),
                TextFormField(
                  controller: _categoryController,
                  decoration: const InputDecoration(
                    hintText: 'Ex.: Meta, campanha, extra',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Informe a categoria.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
              ],
              if (widget.isBonus) ...[
                const Text(
                  'Vincular a um pedido (opcional)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 7),
                DropdownButtonFormField<int?>(
                  initialValue: _selectedOrderId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.link),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Sem vínculo'),
                    ),
                    ...widget.orders
                        .where((order) => order.id != null)
                        .map(
                          (order) => DropdownMenuItem<int?>(
                            value: order.id,
                            child: Text('Pedido #${order.code}'),
                          ),
                        ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedOrderId = value;
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
              const Text(
                'Valor',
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
              const SizedBox(height: 15),
              const Text(
                'Data do registro',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _chooseDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(_formatDate(_date)),
                ),
              ),
              const SizedBox(height: 12),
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

String _formatDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}
