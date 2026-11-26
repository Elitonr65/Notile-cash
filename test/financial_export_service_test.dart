import 'dart:convert';

import 'package:excel_community/excel_community.dart' as xlsx;
import 'package:flutter_test/flutter_test.dart';
import 'package:notile_cash/models/order_model.dart';
import 'package:notile_cash/models/bonus_model.dart';
import 'package:notile_cash/models/withdrawal_model.dart';
import 'package:notile_cash/services/financial_export_service.dart';

void main() {
  final date = DateTime(2026, 11, 26);

  final orders = [
    OrderModel(
      id: 1,
      orderNumber: 'ABC-1234',
      amountCents: 150050,
      createdAt: date,
      status: 'LANCADO',
      launchedAt: date,
      notes: '=2+2',
    ),
  ];

  final bonuses = [
    BonusModel(
      id: 2,
      description: 'Bônus de produtividade',
      amountCents: 2500,
      category: 'Produtividade',
      createdAt: date,
      notes: 'Registro de teste',
      orderId: 1,
    ),
  ];

  final rewards = [
    RewardModel(
      id: 3,
      description: 'Recompensa mensal',
      amountCents: 10000,
      createdAt: date,
      notes: 'Teste',
    ),
  ];

  final withdrawals = [
    WithdrawalModel(
      id: 4,
      amountCents: 5000,
      createdAt: date,
      notes: 'Teste de saque',
    ),
  ];

  group('FinancialExportService', () {
    test('gera CSV UTF-8 com BOM, separador correto e dados', () {
      final bytes = FinancialExportService.generateCsv(
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
        withdrawals: withdrawals,
        periodDescription: 'Este mês',
      );

      // O BOM UTF-8 deve existir nos bytes do arquivo.
      // utf8.decode() remove automaticamente o BOM inicial.
      expect(bytes.length >= 3, isTrue);
      expect(bytes[0], 0xEF);
      expect(bytes[1], 0xBB);
      expect(bytes[2], 0xBF);

      final text = utf8.decode(bytes);
      expect(text, contains(';Pedido;'));
      expect(text, contains('ABC-1234'));
      expect(text, contains('Bônus'));
      expect(text, contains('Recompensa'));
      expect(text, contains('Saque'));

      // A anotação iniciada por "=" deve ser neutralizada.
      expect(text, contains("'=2+2"));
    });

    test('gera Excel com as quatro abas e valores numéricos', () {
      final bytes = FinancialExportService.generateExcel(
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
        withdrawals: withdrawals,
      );

      final workbook = xlsx.Excel.decodeBytes(bytes);

      expect(
        workbook.tables.keys,
        containsAll(['Pedidos', 'Bônus', 'Recompensas', 'Saques']),
      );

      final orderSheet = workbook.tables['Pedidos']!;

      expect(orderSheet.rows[1][3]?.value, isA<xlsx.DoubleCellValue>());
    });

    test('arquivos exportados preservam os campos de bônus e recompensas', () {
      final bytes = FinancialExportService.generateExcel(
        orders: orders,
        bonuses: bonuses,
        rewards: rewards,
        withdrawals: withdrawals,
      );

      final workbook = xlsx.Excel.decodeBytes(bytes);

      expect(
        workbook.tables['Bônus']!.rows[1][1]?.value,
        isA<xlsx.TextCellValue>(),
      );

      expect(
        workbook.tables['Recompensas']!.rows[1][1]?.value,
        isA<xlsx.TextCellValue>(),
      );
    });
  });
}
