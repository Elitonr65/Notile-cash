import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel_community/excel_community.dart' as xlsx;

import '../models/order_model.dart';
import '../models/bonus_model.dart';
import '../models/withdrawal_model.dart';

class FinancialExportService {
  static Uint8List generateCsv({
    required List<OrderModel> orders,
    required List<BonusModel> bonuses,
    required List<RewardModel> rewards,
    required List<WithdrawalModel> withdrawals,
    required String periodDescription,
  }) {
    final entries = <_CsvEntry>[];

    for (final order in orders) {
      entries.add(
        _CsvEntry(order.createdAt, [
          _safeText(periodDescription),
          'Pedido',
          order.id ?? '',
          _formatDate(order.createdAt),
          _safeText(order.orderNumber),
          _safeText(order.code),
          '',
          _formatAmount(order.amountCents),
          _safeText(order.status),
          order.launchedAt == null ? '' : _formatDate(order.launchedAt!),
          '',
          _safeText(order.notes ?? ''),
        ]),
      );
    }

    for (final bonus in bonuses) {
      entries.add(
        _CsvEntry(bonus.createdAt, [
          _safeText(periodDescription),
          'Bônus',
          bonus.id ?? '',
          _formatDate(bonus.createdAt),
          _safeText(bonus.description),
          '',
          _safeText(bonus.category),
          _formatAmount(bonus.amountCents),
          '',
          '',
          bonus.orderId ?? '',
          _safeText(bonus.notes ?? ''),
        ]),
      );
    }

    for (final reward in rewards) {
      entries.add(
        _CsvEntry(reward.createdAt, [
          _safeText(periodDescription),
          'Recompensa',
          reward.id ?? '',
          _formatDate(reward.createdAt),
          _safeText(reward.description),
          '',
          '',
          _formatAmount(reward.amountCents),
          '',
          '',
          '',
          _safeText(reward.notes ?? ''),
        ]),
      );
    }

    for (final withdrawal in withdrawals) {
      entries.add(
        _CsvEntry(withdrawal.createdAt, [
          _safeText(periodDescription),
          'Saque',
          withdrawal.id ?? '',
          _formatDate(withdrawal.createdAt),
          'Saque',
          '',
          '',
          _formatAmount(withdrawal.amountCents),
          '',
          '',
          '',
          _safeText(withdrawal.notes ?? ''),
        ]),
      );
    }

    entries.sort((a, b) => a.date.compareTo(b.date));

    final rows = <List<dynamic>>[
      [
        'Período',
        'Tipo',
        'ID',
        'Data',
        'Identificação',
        'Código',
        'Categoria',
        'Valor (R\$)',
        'Status',
        'Data de lançamento',
        'ID do pedido vinculado',
        'Observações',
      ],
      ...entries.map((entry) => entry.values),
    ];

    final csvText = Csv(
      fieldDelimiter: ';',
      lineDelimiter: '\r\n',
    ).encode(rows);

    // BOM UTF-8 para facilitar a abertura no Excel em português.
    return Uint8List.fromList(utf8.encode('\uFEFF$csvText'));
  }

  static Uint8List generateExcel({
    required List<OrderModel> orders,
    required List<BonusModel> bonuses,
    required List<RewardModel> rewards,
    required List<WithdrawalModel> withdrawals,
  }) {
    final workbook = xlsx.Excel.createExcel();

    workbook.rename('Sheet1', 'Pedidos');
    workbook.setDefaultSheet('Pedidos');

    // --------------------------------------------------------
    // PEDIDOS
    // --------------------------------------------------------

    final ordersSheet = workbook['Pedidos'];

    ordersSheet.appendRow([
      xlsx.TextCellValue('ID'),
      xlsx.TextCellValue('Número do pedido'),
      xlsx.TextCellValue('Código'),
      xlsx.TextCellValue('Valor (R\$)'),
      xlsx.TextCellValue('Data de cadastro'),
      xlsx.TextCellValue('Status'),
      xlsx.TextCellValue('Data de lançamento'),
      xlsx.TextCellValue('Observações'),
    ]);

    for (final order in orders) {
      ordersSheet.appendRow([
        order.id == null
            ? xlsx.TextCellValue('')
            : xlsx.IntCellValue(order.id!),
        xlsx.TextCellValue(_safeText(order.orderNumber)),
        xlsx.TextCellValue(_safeText(order.code)),
        xlsx.DoubleCellValue(order.amountCents / 100.0),
        xlsx.TextCellValue(_formatDate(order.createdAt)),
        xlsx.TextCellValue(_safeText(order.status)),
        xlsx.TextCellValue(
          order.launchedAt == null ? '' : _formatDate(order.launchedAt!),
        ),
        xlsx.TextCellValue(_safeText(order.notes ?? '')),
      ]);
    }

    // --------------------------------------------------------
    // BONUS
    // --------------------------------------------------------

    final bonusesSheet = workbook['Bônus'];

    bonusesSheet.appendRow([
      xlsx.TextCellValue('ID'),
      xlsx.TextCellValue('Descrição'),
      xlsx.TextCellValue('Categoria'),
      xlsx.TextCellValue('Valor (R\$)'),
      xlsx.TextCellValue('Data'),
      xlsx.TextCellValue('ID do pedido vinculado'),
      xlsx.TextCellValue('Observações'),
    ]);

    for (final bonus in bonuses) {
      bonusesSheet.appendRow([
        bonus.id == null
            ? xlsx.TextCellValue('')
            : xlsx.IntCellValue(bonus.id!),
        xlsx.TextCellValue(_safeText(bonus.description)),
        xlsx.TextCellValue(_safeText(bonus.category)),
        xlsx.DoubleCellValue(bonus.amountCents / 100.0),
        xlsx.TextCellValue(_formatDate(bonus.createdAt)),
        bonus.orderId == null
            ? xlsx.TextCellValue('')
            : xlsx.IntCellValue(bonus.orderId!),
        xlsx.TextCellValue(_safeText(bonus.notes ?? '')),
      ]);
    }

    // --------------------------------------------------------
    // RECOMPENSAS
    // --------------------------------------------------------

    final rewardsSheet = workbook['Recompensas'];

    rewardsSheet.appendRow([
      xlsx.TextCellValue('ID'),
      xlsx.TextCellValue('Descrição'),
      xlsx.TextCellValue('Valor (R\$)'),
      xlsx.TextCellValue('Data'),
      xlsx.TextCellValue('Observações'),
    ]);

    for (final reward in rewards) {
      rewardsSheet.appendRow([
        reward.id == null
            ? xlsx.TextCellValue('')
            : xlsx.IntCellValue(reward.id!),
        xlsx.TextCellValue(_safeText(reward.description)),
        xlsx.DoubleCellValue(reward.amountCents / 100.0),
        xlsx.TextCellValue(_formatDate(reward.createdAt)),
        xlsx.TextCellValue(_safeText(reward.notes ?? '')),
      ]);
    }

    // --------------------------------------------------------
    // SAQUES
    // --------------------------------------------------------

    final withdrawalsSheet = workbook['Saques'];

    withdrawalsSheet.appendRow([
      xlsx.TextCellValue('ID'),
      xlsx.TextCellValue('Valor (R\$)'),
      xlsx.TextCellValue('Data'),
      xlsx.TextCellValue('Observações'),
    ]);

    for (final withdrawal in withdrawals) {
      withdrawalsSheet.appendRow([
        withdrawal.id == null
            ? xlsx.TextCellValue('')
            : xlsx.IntCellValue(withdrawal.id!),
        xlsx.DoubleCellValue(withdrawal.amountCents / 100.0),
        xlsx.TextCellValue(_formatDate(withdrawal.createdAt)),
        xlsx.TextCellValue(_safeText(withdrawal.notes ?? '')),
      ]);
    }

    final encoded = workbook.encode();

    if (encoded == null || encoded.isEmpty) {
      throw StateError('Não foi possível gerar o arquivo Excel.');
    }

    return Uint8List.fromList(encoded);
  }

  static String _safeText(String value) {
    final sanitized = value.replaceAll(
      RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'),
      ' ',
    );

    final firstNonWhitespace = sanitized.trimLeft();

    // Evita que conteúdo textual seja interpretado como fórmula
    // por programas de planilha ao abrir o CSV.
    if (firstNonWhitespace.isNotEmpty &&
        RegExp(r'^[=+\-@]').hasMatch(firstNonWhitespace)) {
      return "'$sanitized";
    }

    return sanitized;
  }

  static String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  static String _formatAmount(int cents) {
    final absolute = cents.abs();
    final whole = (absolute ~/ 100).toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    final decimal = (absolute % 100).toString().padLeft(2, '0');
    final sign = cents < 0 ? '-' : '';

    return '$sign$whole,$decimal';
  }
}

class _CsvEntry {
  final DateTime date;
  final List<dynamic> values;

  const _CsvEntry(this.date, this.values);
}
