import 'package:collections/features/dashboard/domain/dashboard.dart';
import 'package:collections/features/finances/domain/finances.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Shared case "Cuentas del mes" in docs/CALCULOS.md (same as backend finances-report.spec.ts).
void main() {
  // Case 1 loan (1000 at 10 %, weekly x4) with payments of 300 (01-08, late fee 20) and 200 (01-16).
  final loan = report(
    makeLoan('L', 100000, '2025-01-01'),
    [pay('L', 30000, '2025-01-08', lateFee: 2000), pay('L', 20000, '2025-01-16')],
    '2025-01-20',
  );
  final payments = loan.ledger.payments;
  final movements = [
    income(55000, '2025-01-10', description: 'Yape Percy'),
    expense(232800, '2025-01-31'),
    expense(10000, '2025-02-03'),
    income(99900, '2025-02-05', deleted: true),
    expense(5000, '2024-12-31'),
  ];

  List<int> values(FinanceSummary s) => [s.interestEarned, s.otherIncome, s.total, s.expenses, s.net];

  test('interest of each payment matches the shared case (late fee excluded)', () {
    expect(payments.map((p) => p.interestPart), [2727, 1818]);
  });

  group('buildYearFinances', () {
    final year = buildYearFinances(2025, payments, movements);

    test('has the 12 months of the year, January first', () {
      expect(year.year, 2025);
      expect(year.months.map((m) => m.month), [for (var i = 1; i <= 12; i++) '2025-${i.toString().padLeft(2, '0')}']);
    });

    test('January: profit 45.45, income 550, total 595.45, expenses 2328, left −1732.55', () {
      expect(values(year.months[0].summary), [4545, 55000, 59545, 232800, -173255]);
    });

    test('February: only the expense of 100 (the deleted income does not count)', () {
      expect(values(year.months[1].summary), [0, 0, 0, 10000, -10000]);
    });

    test('other months are zero; the 2024 expense stays out', () {
      for (final m in year.months.skip(2)) {
        expect(values(m.summary), [0, 0, 0, 0, 0], reason: m.month);
      }
    });

    test('year totals', () {
      expect(values(year.totals), [4545, 55000, 59545, 242800, -183255]);
    });

    test('another year only sees its own movements', () {
      final y2024 = buildYearFinances(2024, payments, movements);
      expect(values(y2024.months[11].summary), [0, 0, 0, 5000, -5000]);
      expect(values(y2024.totals), [0, 0, 0, 5000, -5000]);
    });
  });

  test('summarizeFinances over 2025-01-01..2025-01-15', () {
    final s = summarizeFinances(payments, movements, const DateRange('2025-01-01', '2025-01-15'));
    expect(values(s), [2727, 55000, 57727, 0, 57727]);
  });

  test('a movement rejected by the server does not count', () {
    final withRejected = [...movements, expense(100000, '2025-01-20', id: 'bad', syncError: 'Datos inválidos')];
    final s = summarizeFinances(payments, withRejected, const DateRange('2025-01-01', '2025-01-31'));
    expect(s.expenses, 232800);
  });

  test('movementsOfMonth lists the month without deleted ones, most recent first', () {
    final list = movementsOfMonth([...movements, income(100, '2025-01-20', id: 'later')], '2025-01');
    expect(list.map((m) => m.date), ['2025-01-31', '2025-01-20', '2025-01-10']);
    expect(movementsOfMonth(movements, '2025-02').map((m) => m.amount), [10000]);
  });

  test('the dashboard period gets other income, expenses and what is left', () {
    final d = buildDashboard([loan], const DateRange('2025-01-01', '2025-01-15'), 1, movements);
    expect(d.period.interestEarned, 2727);
    expect(d.period.otherIncome, 55000);
    expect(d.period.expenses, 0);
    expect(d.period.net, 57727);

    final jan = buildDashboard([loan], const DateRange('2025-01-01', '2025-01-31'), 1, movements);
    expect([jan.period.interestEarned, jan.period.otherIncome, jan.period.expenses, jan.period.net], [4545, 55000, 232800, -173255]);
    expect(jan.period.lateFeesCollected, 2000); // shown apart, not in "Queda"

    final noMovements = buildDashboard([loan], const DateRange('2025-01-01', '2025-01-31'), 1);
    expect(noMovements.period.net, 4545);
  });
}
