class WorkScheduleCalculator {
  const WorkScheduleCalculator._();

  /// Compatibilidade com a rotina atual: segunda a sabado.
  static const List<int> defaultWorkingWeekdays = [1, 2, 3, 4, 5, 6];

  static String dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Feriados nacionais recorrentes, incluindo Paixão de Cristo.
  /// Pontos facultativos (Carnaval/Corpus Christi) não sao excluidos
  /// automáticamente; podem ser configurados individualmente no calendario.
  static String? holidayName(DateTime date) {
    const fixed = <String, String>{
      '01-01': 'Confraternização Universal',
      '04-21': 'Tiradentes',
      '05-01': 'Dia Mundial do Trabalho',
      '09-07': 'Independência do Brasil',
      '10-12': 'Nossa Senhora Aparecida',
      '11-02': 'Finados',
      '11-15': 'Proclamação da República',
      '11-20': 'Dia Nacional de Zumbi e da Consciência Negra',
      '12-25': 'Natal',
    };

    final monthDay =
        '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final fixedName = fixed[monthDay];
    if (fixedName != null) return fixedName;

    final easter = _easterSunday(date.year);
    final goodFriday = easter.subtract(const Duration(days: 2));
    if (date.year == goodFriday.year &&
        date.month == goodFriday.month &&
        date.day == goodFriday.day) {
      return 'Paixão de Cristo';
    }

    return null;
  }

  /// Algoritmo gregoriano de Meeus/Jones/Butcher para o Domingo de Pascoa.
  static DateTime _easterSunday(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(year, month, day);
  }

  /// Uma excecao individual sempre prevalece sobre o dia habitual e o feriado.
  static bool isWorkingDay({
    required DateTime date,
    required List<int> workingWeekdays,
    required Map<String, Map<String, Object?>> overrides,
  }) {
    final override = overrides[dateKey(date)];
    if (override != null) {
      final value = override['is_working_day'];
      return value is num ? value.toInt() == 1 : value == true;
    }

    // Feriado nacional sem decisao explicita fica fora da agenda ate o usuario confirmar.
    if (holidayName(date) != null) return false;
    return workingWeekdays.contains(date.weekday);
  }

  /// Conta dias no intervalo [start, endExclusive).
  static int countWorkingDays({
    required DateTime start,
    required DateTime endExclusive,
    required List<int> workingWeekdays,
    required Map<String, Map<String, Object?>> overrides,
  }) {
    var count = 0;
    var date = DateTime(start.year, start.month, start.day);
    final end = DateTime(
      endExclusive.year,
      endExclusive.month,
      endExclusive.day,
    );

    while (date.isBefore(end)) {
      if (isWorkingDay(
        date: date,
        workingWeekdays: workingWeekdays,
        overrides: overrides,
      )) {
        count++;
      }
      date = date.add(const Duration(days: 1));
    }

    return count;
  }
}
