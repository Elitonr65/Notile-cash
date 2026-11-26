import 'package:flutter_test/flutter_test.dart';
import 'package:notile_cash/app.dart';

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

  testWidgets('Navegação abre a seção de pedidos', (WidgetTester tester) async {
    await tester.pumpWidget(
      const NotileCashApp(showSplash: false, enableGoalAlerts: false),
    );

    await tester.tap(find.text('Pedidos').last);
    await tester.pumpAndSettle();

    expect(find.text('Pedidos registrados'), findsOneWidget);
  });
}
