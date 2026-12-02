import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notile_cash/app.dart';
import 'package:notile_cash/screens/home/home_screen.dart';

void main() {
  testWidgets('NOTILE CASH abre diretamente no painel inicial', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const NotileCashApp(showSplash: false, enableGoalAlerts: false),
    );

    expect(find.text('NOTILE CASH'), findsOneWidget);
    expect(find.text('SALDO DISPONÍVEL'), findsOneWidget);
    expect(find.text('Resumo dos ganhos'), findsOneWidget);
    expect(find.text('Acesso rápido'), findsOneWidget);
    expect(find.textContaining('POWERED BY NOTILE'), findsOneWidget);
  });

  testWidgets('Saldo inicia oculto e o olho alterna a visibilidade', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BalanceCard(
            balanceCents: 123456,
            pendingOrders: 2,
            checkedOrders: 1,
            loading: false,
          ),
        ),
      ),
    );

    expect(find.text('R\$ ••••••'), findsOneWidget);
    expect(find.byTooltip('Mostrar saldo'), findsOneWidget);

    await tester.tap(find.byTooltip('Mostrar saldo'));
    await tester.pump();

    expect(find.text('R\$ 1.234,56'), findsOneWidget);
    expect(find.byTooltip('Ocultar saldo'), findsOneWidget);

    await tester.tap(find.byTooltip('Ocultar saldo'));
    await tester.pump();

    expect(find.text('R\$ ••••••'), findsOneWidget);
  });

  testWidgets('Navegação abre a seção de pedidos', (WidgetTester tester) async {
    await tester.pumpWidget(
      const NotileCashApp(showSplash: false, enableGoalAlerts: false),
    );

    await tester.tap(find.text('Pedidos').last);
    await tester.pumpAndSettle();

    expect(find.text('Pedidos registrados'), findsOneWidget);
  });
}
