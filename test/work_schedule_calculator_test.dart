import 'package:flutter_test/flutter_test.dart';
import 'package:notile_cash/services/work_schedule_calculator.dart';

void main() {
  group('WorkScheduleCalculator', () {
    test('usa segunda a sabado como agenda inicial compativel', () {
      expect(WorkScheduleCalculator.defaultWorkingWeekdays, [1, 2, 3, 4, 5, 6]);
    });

    test('identifica feriados nacionais fixos', () {
      expect(
        WorkScheduleCalculator.holidayName(DateTime(2026, 11, 20)),
        'Dia Nacional de Zumbi e da Consciência Negra',
      );
      expect(
        WorkScheduleCalculator.holidayName(DateTime(2026, 12, 25)),
        'Natal',
      );
    });

    test('calcula Paixão de Cristo para 2026', () {
      expect(
        WorkScheduleCalculator.holidayName(DateTime(2026, 4, 3)),
        'Paixão de Cristo',
      );
    });

    test('feriado fica fora da agenda sem excecao confirmada', () {
      final working = WorkScheduleCalculator.isWorkingDay(
        date: DateTime(2026, 11, 20),
        workingWeekdays: [1, 2, 3, 4, 5, 6],
        overrides: const {},
      );
      expect(working, isFalse);
    });

    test('excecao individual permite trabalhar em feriado', () {
      final overrides = <String, Map<String, Object?>>{
        '2026-11-20': {
          'is_working_day': 1,
          'holiday_name': 'Dia Nacional de Zumbi e da Consciência Negra',
          'holiday_confirmed': 1,
        },
      };
      expect(
        WorkScheduleCalculator.isWorkingDay(
          date: DateTime(2026, 11, 20),
          workingWeekdays: [1, 2, 3, 4, 5, 6],
          overrides: overrides,
        ),
        isTrue,
      );
    });

    test('domingo pode ser marcado individualmente como trabalhado', () {
      final overrides = <String, Map<String, Object?>>{
        '2026-11-22': {'is_working_day': 1},
      };
      expect(
        WorkScheduleCalculator.isWorkingDay(
          date: DateTime(2026, 11, 22),
          workingWeekdays: [1, 2, 3, 4, 5, 6],
          overrides: overrides,
        ),
        isTrue,
      );
    });

    test('conta dias da semana e exclui feriado nacional', () {
      final count = WorkScheduleCalculator.countWorkingDays(
        start: DateTime(2026, 11, 2),
        endExclusive: DateTime(2026, 11, 9),
        workingWeekdays: [1, 2, 3, 4, 5, 6],
        overrides: const {},
      );
      expect(count, 5);
    });

    test('excecoes alteram a quantidade de dias programados', () {
      final overrides = <String, Map<String, Object?>>{
        '2026-11-02': {'is_working_day': 1, 'holiday_confirmed': 1},
        '2026-11-08': {'is_working_day': 1},
      };
      final count = WorkScheduleCalculator.countWorkingDays(
        start: DateTime(2026, 11, 2),
        endExclusive: DateTime(2026, 11, 9),
        workingWeekdays: [1, 2, 3, 4, 5, 6],
        overrides: overrides,
      );
      expect(count, 7);
    });
  });
}
