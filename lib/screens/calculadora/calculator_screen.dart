import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _formKey = GlobalKey<FormState>();

  final _averageController = TextEditingController();
  final _ordersController = TextEditingController();

  int _days = 30;

  BigInt? _projectedRevenueCents;
  BigInt? _projectedOrders;
  BigInt? _dailyRevenueCents;

  @override
  void dispose() {
    _averageController.dispose();
    _ordersController.dispose();
    super.dispose();
  }

  int? _parseCurrencyCents(String value) {
    var normalized = value.trim().replaceAll(RegExp(r'[^0-9,.]'), '');

    if (normalized.isEmpty) return null;

    if (normalized.contains(',')) {
      normalized = normalized.replaceAll('.', '').replaceFirst(',', '.');
    }

    final amount = double.tryParse(normalized);

    if (amount == null || !amount.isFinite || amount <= 0) {
      return null;
    }

    return (amount * 100).round();
  }

  String _formatCents(BigInt cents) {
    final digits = cents.abs().toString().padLeft(3, '0');

    final whole = digits.substring(0, digits.length - 2);
    final decimal = digits.substring(digits.length - 2);

    final grouped = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    return 'R\$ $grouped,$decimal';
  }

  String? _validateAverage(String? value) {
    final cents = _parseCurrencyCents(value ?? '');

    if (cents == null || cents <= 0) {
      return 'Informe um valor médio válido.';
    }

    return null;
  }

  String? _validateOrders(String? value) {
    final orders = int.tryParse((value ?? '').trim());

    if (orders == null || orders <= 0) {
      return 'Informe uma quantidade maior que zero.';
    }

    return null;
  }

  void _calculate() {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    final averageCents = _parseCurrencyCents(_averageController.text)!;

    final ordersPerDay = int.parse(_ordersController.text.trim());

    final projectedOrders = BigInt.from(ordersPerDay) * BigInt.from(_days);

    final dailyRevenue = BigInt.from(averageCents) * BigInt.from(ordersPerDay);

    final projectedRevenue = BigInt.from(averageCents) * projectedOrders;

    setState(() {
      _projectedOrders = projectedOrders;
      _dailyRevenueCents = dailyRevenue;
      _projectedRevenueCents = projectedRevenue;
    });
  }

  void _clearResult() {
    if (_projectedRevenueCents == null) return;

    setState(() {
      _projectedRevenueCents = null;
      _projectedOrders = null;
      _dailyRevenueCents = null;
    });
  }

  Widget _buildInput({
    required String label,
    required String hint,
    required TextEditingController controller,
    required String? Function(String?) validator,
    required TextInputType keyboardType,
    String? prefix,
    String? helper,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: (_) => _clearResult(),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: prefix,
        helperText: helper,
      ),
    );
  }

  Widget _buildResultCard() {
    final revenue = _projectedRevenueCents!;
    final orders = _projectedOrders!;
    final dailyRevenue = _dailyRevenueCents!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.trending_up_rounded, color: Colors.white, size: 21),
              SizedBox(width: 8),
              Text(
                'RECEITA PROJETADA',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatCents(revenue),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Divider(color: Colors.white30),
          const SizedBox(height: 12),
          _resultLine('Receita estimada por dia', _formatCents(dailyRevenue)),
          const SizedBox(height: 12),
          _resultLine('Pedidos no período', orders.toString()),
          const SizedBox(height: 12),
          _resultLine('Período selecionado', '$_days dias'),
        ],
      ),
    );
  }

  Widget _resultLine(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Calculadora financeira',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.calculate_rounded,
                          color: AppColors.primary,
                          size: 23,
                        ),
                        SizedBox(width: 9),
                        Text(
                          'Planeje seus ganhos',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 9),
                    Text(
                      'Informe o valor médio recebido por pedido '
                      'e quantos pedidos pretende realizar por dia.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'DADOS DA SIMULAÇÃO',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),

              const SizedBox(height: 12),

              _buildInput(
                label: 'Valor médio por pedido',
                hint: 'Ex.: 150,00',
                prefix: 'R\$ ',
                controller: _averageController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: _validateAverage,
              ),

              const SizedBox(height: 16),

              _buildInput(
                label: 'Pedidos por dia',
                hint: 'Ex.: 4',
                helper: 'Quantidade média de pedidos por dia.',
                controller: _ordersController,
                keyboardType: TextInputType.number,
                validator: _validateOrders,
              ),

              const SizedBox(height: 23),

              const Text(
                'PERÍODO DA PROJEÇÃO',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),

              const SizedBox(height: 12),

              SegmentedButton<int>(
                segments: const [
                  ButtonSegment<int>(value: 7, label: Text('7 dias')),
                  ButtonSegment<int>(value: 30, label: Text('30 dias')),
                  ButtonSegment<int>(value: 90, label: Text('90 dias')),
                ],
                selected: {_days},
                showSelectedIcon: false,
                onSelectionChanged: (selection) {
                  setState(() {
                    _days = selection.first;
                    _projectedRevenueCents = null;
                    _projectedOrders = null;
                    _dailyRevenueCents = null;
                  });
                },
              ),

              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _calculate,
                  icon: const Icon(Icons.calculate_rounded),
                  label: const Text(
                    'Calcular projeção',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),

              if (_projectedRevenueCents != null) ...[
                const SizedBox(height: 22),
                _buildResultCard(),
              ],

              const SizedBox(height: 22),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Esta simulação considera somente o valor médio '
                        'por pedido e a quantidade diária. Não inclui '
                        'bônus, recompensas ou saques e não altera seus '
                        'lançamentos reais.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              const Center(
                child: Text(
                  'POWERED BY NOTILE\nSustain Solution Technology',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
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
