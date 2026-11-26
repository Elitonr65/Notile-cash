import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import '../../models/withdrawal_model.dart';
import '../../theme/app_colors.dart';

class WithdrawalsScreen extends StatefulWidget {
  const WithdrawalsScreen({super.key});

  @override
  State<WithdrawalsScreen> createState() => _WithdrawalsScreenState();
}

class _WithdrawalsScreenState extends State<WithdrawalsScreen> {
  List<WithdrawalModel> _withdrawals = [];

  bool _loading = true;
  String? _error;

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
      final withdrawals = await AppDatabase.instance.getWithdrawals();

      if (!mounted) return;

      setState(() {
        _withdrawals = withdrawals;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Nao foi possivel carregar os saques.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  int get _totalWithdrawn =>
      _withdrawals.fold(0, (sum, item) => sum + item.amountCents);

  Future<void> _openForm({WithdrawalModel? withdrawal}) async {
    final result = await showDialog<_WithdrawalFormResult>(
      context: context,
      builder: (_) => _WithdrawalFormDialog(withdrawal: withdrawal),
    );

    if (result == null || !mounted) return;

    try {
      final model = WithdrawalModel(
        id: withdrawal?.id,
        amountCents: result.amountCents,
        createdAt: result.createdAt,
        notes: result.notes,
      );

      final editing = withdrawal != null;

      if (editing) {
        await AppDatabase.instance.updateWithdrawal(model);
      } else {
        await AppDatabase.instance.insertWithdrawal(model);
      }

      await _loadData();

      if (!mounted) return;

      _showMessage(
        editing
            ? 'Saque atualizado com sucesso.'
            : 'Saque registrado com sucesso.',
      );
    } catch (_) {
      if (!mounted) return;

      _showMessage('Nao foi possivel salvar o saque.', isError: true);
    }
  }

  Future<bool> _confirmDelete(WithdrawalModel withdrawal) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir saque?'),
        content: Text(
          'Deseja excluir o saque de '
          '${_formatCents(withdrawal.amountCents)}? '
          'Esta operacao nao podera ser desfeita.',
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

  Future<void> _deleteWithdrawal(WithdrawalModel withdrawal) async {
    final id = withdrawal.id;

    if (id == null) return;

    if (!await _confirmDelete(withdrawal)) return;
    if (!mounted) return;

    try {
      final deleted = await AppDatabase.instance.deleteWithdrawal(id);

      await _loadData();

      if (!mounted) return;

      _showMessage(
        deleted > 0 ? 'Saque excluido.' : 'Registro nao encontrado.',
        isError: deleted == 0,
      );
    } catch (_) {
      if (!mounted) return;

      _showMessage('Falha ao excluir saque.', isError: true);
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saques',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Controle suas retiradas financeiras.',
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
                  title: 'Total sacado',
                  value: _formatCents(_totalWithdrawn),
                  color: AppColors.error,
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _SummaryCard(
                  title: 'Registros',
                  value: _withdrawals.length.toString(),
                  color: AppColors.primary,
                  icon: Icons.receipt_long_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Historico de saques',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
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

    if (_withdrawals.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 65),
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 50,
              color: AppColors.textSecondary,
            ),
            SizedBox(height: 14),
            Center(
              child: Text(
                'Nenhum saque registrado.',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(height: 8),
            Center(
              child: Text(
                'Toque em Novo para registrar um saque.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: _withdrawals.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final withdrawal = _withdrawals[index];

          return Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.border),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 3,
              ),
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFFEEEE),
                child: Icon(Icons.south_west_rounded, color: AppColors.error),
              ),
              title: Text(
                _formatCents(withdrawal.amountCents),
                style: const TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                '${_formatDate(withdrawal.createdAt)}'
                ' • ${withdrawal.notes?.isNotEmpty == true ? withdrawal.notes! : 'Sem observacoes'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _openForm(withdrawal: withdrawal);
                  } else if (value == 'delete') {
                    _deleteWithdrawal(withdrawal);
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
                        Icon(
                          Icons.delete_outline,
                          color: AppColors.error,
                          size: 19,
                        ),
                        SizedBox(width: 9),
                        Text(
                          'Excluir',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.value,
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
              value,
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

class _WithdrawalFormResult {
  final int amountCents;
  final DateTime createdAt;
  final String? notes;

  const _WithdrawalFormResult({
    required this.amountCents,
    required this.createdAt,
    this.notes,
  });
}

class _WithdrawalFormDialog extends StatefulWidget {
  final WithdrawalModel? withdrawal;

  const _WithdrawalFormDialog({this.withdrawal});

  @override
  State<_WithdrawalFormDialog> createState() => _WithdrawalFormDialogState();
}

class _WithdrawalFormDialogState extends State<_WithdrawalFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  late DateTime _date;

  @override
  void initState() {
    super.initState();

    final withdrawal = widget.withdrawal;

    _amountController = TextEditingController(
      text: withdrawal == null
          ? ''
          : (withdrawal.amountCents / 100)
                .toStringAsFixed(2)
                .replaceAll('.', ','),
    );

    _notesController = TextEditingController(text: withdrawal?.notes ?? '');

    _date = withdrawal?.createdAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _amountController.dispose();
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
      _WithdrawalFormResult(
        amountCents: cents,
        createdAt: _date,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.withdrawal != null;

    return AlertDialog(
      title: Text(editing ? 'Editar saque' : 'Novo saque'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Valor do saque',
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
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: (value) {
                  final cents = _parseCents(value ?? '');

                  if (cents == null || cents <= 0) {
                    return 'Informe um valor valido.';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 15),
              const Text(
                'Data do saque',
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
                'Observacoes (opcional)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: _notesController,
                maxLength: 150,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Ex.: Retirada pessoal',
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
