import 'package:collections/features/loans/domain/loan.dart';
import 'package:collections/features/loans/domain/loan_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared test vectors from docs/CALCULOS.md ("Casos de prueba compartidos").
void main() {
  LoanCalculation calc(int principal, double rate, Frequency f, int n, String start) =>
      calculateLoan(LoanTerms(principal: principal, interestRate: rate, frequency: f, installmentsCount: n, startDate: start));

  List<int> amounts(LoanCalculation c) => c.installments.map((i) => i.amount).toList();
  List<String> dates(LoanCalculation c) => c.installments.map((i) => i.dueDate).toList();

  test('case 1: 1000 at 10 % weekly in 4 = 1 month', () {
    final c = calc(100000, 10, Frequency.weekly, 4, '2025-01-01');
    expect(c.interestAmount, 10000);
    expect(c.totalAmount, 110000);
    expect(amounts(c), [27500, 27500, 27500, 27500]);
    expect(dates(c), ['2025-01-08', '2025-01-15', '2025-01-22', '2025-01-29']);
  });

  test('case 2: monthly, clamps to the end of February; 433.33 rounds up to 433.50', () {
    final c = calc(100000, 10, Frequency.monthly, 3, '2025-01-31');
    expect(c.interestAmount, 30050);
    expect(c.totalAmount, 130050);
    expect(amounts(c), [43350, 43350, 43350]);
    expect(dates(c), ['2025-02-28', '2025-03-28', '2025-04-28']);
    expect(c.installments.map((i) => i.interest), [10017, 10016, 10017]);
  });

  test('case 3: 95.83 rounds up to 96.00 and the rounding counts as interest', () {
    final c = calc(50000, 10, Frequency.weekly, 6, '2025-03-01');
    expect(c.interestAmount, 7600);
    expect(c.totalAmount, 57600);
    expect(amounts(c), [9600, 9600, 9600, 9600, 9600, 9600]);
    expect(c.firstDueDate, '2025-03-08');
    expect(c.installments.map((i) => i.interest), [1267, 1266, 1267, 1267, 1266, 1267]);
  });

  test('case 4: biweekly', () {
    final c = calc(100000, 10, Frequency.biweekly, 2, '2025-01-01');
    expect(c.interestAmount, 10000);
    expect(c.totalAmount, 110000);
    expect(amounts(c), [55000, 55000]);
    expect(dates(c), ['2025-01-15', '2025-01-29']);
  });

  test('case 5: decimal principal and rate round half up', () {
    final c = calc(33333, 7.5, Frequency.weekly, 3, '2025-01-01');
    expect(c.interestAmount, 1917);
    expect(c.totalAmount, 35250);
    expect(amounts(c), [11750, 11750, 11750]);
  });

  test('case 6: biweekly with a chosen first due date, 216.67 rounds up to 217 (real loan)', () {
    final c = calculateLoan(const LoanTerms(
      principal: 100000,
      interestRate: 10,
      frequency: Frequency.biweekly,
      installmentsCount: 6,
      startDate: '2026-10-24',
      firstDueDate: '2026-12-05',
    ));
    expect(c.totalAmount, 130200);
    expect(c.interestAmount, 30200);
    expect(amounts(c), List.filled(6, 21700));
    expect(dates(c), ['2026-12-05', '2026-12-19', '2027-01-02', '2027-01-16', '2027-01-30', '2027-02-13']);
  });

  test('case 7: daily, 30 installments = 1 month, no collection on Sundays', () {
    // Starts on a Saturday: the first collection day is Monday.
    final c = calc(60000, 10, Frequency.daily, 30, '2026-11-07');
    expect(c.interestAmount, 6000);
    expect(c.totalAmount, 66000);
    expect(c.installments.every((i) => i.amount == 2200), isTrue);
    final d = dates(c);
    expect(d.sublist(0, 7), ['2026-11-09', '2026-11-10', '2026-11-11', '2026-11-12', '2026-11-13', '2026-11-14', '2026-11-16']);
    expect(d[29], '2026-12-12');
    expect(d.any((x) => DateTime.parse(x).weekday == DateTime.sunday), isFalse);
  });

  test('daily: an explicit first due date on a Sunday moves to Monday', () {
    final c = calculateLoan(const LoanTerms(
      principal: 10000,
      interestRate: 10,
      frequency: Frequency.daily,
      installmentsCount: 3,
      startDate: '2026-11-07',
      firstDueDate: '2026-11-08',
    ));
    expect(dates(c), ['2026-11-09', '2026-11-10', '2026-11-11']);
  });

  test('case 8: exact installments do not change (1500 in 12 = 162.50; 1200 in 10 = 150)', () {
    expect(calc(150000, 10, Frequency.weekly, 12, '2026-11-06').installments.first.amount, 16250);
    expect(calc(120000, 10, Frequency.weekly, 10, '2026-10-21').totalAmount, 150000);
  });

  test('installment parts always add up and are never negative', () {
    final c = calc(200, 0.5, Frequency.weekly, 3, '2025-01-01');
    expect(c.installments.fold<int>(0, (s, i) => s + i.amount), c.totalAmount);
    expect(c.installments.every((i) => i.interest >= 0 && i.principal >= 0), isTrue);
  });

  test('old stored loans keep the remainder in the last installment', () {
    final s = buildSchedule(
      frequency: Frequency.monthly,
      installmentsCount: 3,
      firstDueDate: '2025-02-28',
      interestAmount: 30000,
      totalAmount: 130000,
    );
    expect(s.map((i) => i.amount), [43333, 43333, 43334]);
    expect(s.map((i) => i.interest), [10000, 10000, 10000]);
  });
  test('principal + interest of each installment add up to its amount and totals', () {
    final c = calc(123457, 9.99, Frequency.monthly, 7, '2024-12-31');
    for (final i in c.installments) {
      expect(i.principal + i.interest, i.amount);
    }
    expect(c.installments.fold<int>(0, (s, i) => s + i.amount), c.totalAmount);
    expect(c.installments.fold<int>(0, (s, i) => s + i.interest), c.interestAmount);
  });

  test('explicit first due date is kept', () {
    final c = calculateLoan(const LoanTerms(
      principal: 100000,
      interestRate: 10,
      frequency: Frequency.weekly,
      installmentsCount: 2,
      startDate: '2025-01-01',
      firstDueDate: '2025-01-03',
    ));
    expect(dates(c), ['2025-01-03', '2025-01-10']);
  });
}
