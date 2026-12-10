import 'package:collections/core/utils/date_only.dart';
import 'package:collections/core/utils/formatters.dart';
import 'package:collections/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  group('money', () {
    test('round half up without float drift', () {
      expect(divideRoundHalfUp(BigInt.from(5), BigInt.from(2)), BigInt.from(3));
      expect(divideRoundHalfUp(BigInt.from(4), BigInt.from(3)), BigInt.one);
      expect(proportion(30000, 10000, 110000), 2727);
      expect(proportion(1, 1, 0), 0);
    });

    test('API conversion', () {
      expect(toCents(275.5), 27550);
      expect(toCents(0.29), 29);
      expect(toCents(1100), 110000);
      expect(fromCents(27550), 275.5);
      expect(fromCents(110000), 1100);
    });

    test('parses user input', () {
      expect(parseMoneyInput('275'), 27500);
      expect(parseMoneyInput('1,100.50'), 110050);
      expect(parseMoneyInput('1100,5'), 110050);
      expect(parseMoneyInput('1,100'), 110000);
      expect(parseMoneyInput('12.345'), isNull);
      expect(parseMoneyInput('abc'), isNull);
      expect(parseMoneyInput(''), isNull);
    });

    test('formats like S/ 1,100.00', () {
      expect(formatMoney(110000), 'S/ 1,100.00');
      expect(formatMoney(5), 'S/ 0.05');
      expect(formatMoney(123456789), 'S/ 1,234,567.89');
      expect(formatMoney(-2500), '-S/ 25.00');
    });
  });

  group('date only', () {
    test('adds months clamping the day', () {
      expect(addMonths('2025-01-31', 1), '2025-02-28');
      expect(addMonths('2024-01-31', 1), '2024-02-29');
      expect(addMonths('2025-03-15', -3), '2024-12-15');
      expect(addMonths('2025-01-01', -11), '2024-02-01');
    });

    test('days, months and weeks', () {
      expect(addDays('2025-12-31', 1), '2026-01-01');
      expect(daysBetween('2025-03-01', '2025-04-01'), 31);
      expect(daysBetween('2025-01-15', '2025-01-20'), 5);
      expect(endOfMonth('2024-02-10'), '2024-02-29');
      expect(endOfWeek('2025-01-22'), '2025-01-26'); // Wednesday -> Sunday
      expect(endOfWeek('2025-01-26'), '2025-01-26');
      expect(isValidDateOnly('2025-02-30'), isFalse);
      expect(isValidDateOnly('2025-02-28'), isTrue);
    });

    test('Spanish display formats', () {
      expect(formatDateShort('2025-01-20'), 'lun 20 ene');
      expect(formatDate('2025-01-20'), '20/01/2025');
    expect(formatDateWithWeekday('2025-01-20'), 'lun 20/01/2025');
      expect(formatRelativeDays('2025-01-15', '2025-01-20'), 'hace 5 días');
      expect(formatPercent(10), '10 %');
      expect(formatPercent(7.5), '7.5 %');
    });
  });
}
