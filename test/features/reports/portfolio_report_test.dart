import 'package:collections/features/agenda/domain/agenda.dart';
import 'package:collections/features/dashboard/domain/dashboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Port of backend/src/modules/reports/domain/portfolio-report.spec.ts.
void main() {
  group('buildDashboard', () {
    const today = '2025-02-10';
    final loanA = makeLoan('A', 100000, '2025-01-01'); // total 1100, fully paid in January
    final loanB = makeLoan('B', 200000, '2025-02-01'); // total 2200, first payment in February
    final loans = [
      report(loanA, [pay('A', 55000, '2025-01-15'), pay('A', 55000, '2025-01-29', lateFee: 1000)], today),
      report(loanB, [pay('B', 55000, '2025-02-08')], today),
    ];

    test('computes the period, the open portfolio and totals; late fees stay outside accounting', () {
      final d = buildDashboard(loans, const DateRange('2025-02-01', '2025-02-28'), 2);
      expect(d.period.lent, 200000);
      expect(d.period.collected, 55000);
      expect(d.period.interestEarned, 5000);
      expect(d.period.principalRecovered, 50000);
      expect(d.period.newLoans, 1);
      expect(d.period.lateFeesCollected, 0);

      expect(d.portfolio.principalOutstanding, 150000);
      expect(d.portfolio.receivable, 165000);
      expect(d.portfolio.interestPending, 15000);
      expect(d.portfolio.activeLoans, 1);
      expect(d.portfolio.clients, 2);

      expect(d.totals.lent, 300000);
      expect(d.totals.collected, 165000);
      expect(d.totals.interestEarned, 15000);
      expect(d.totals.lateFeesCollected, 1000);
    });

    test('groups the last 12 months', () {
      final d = buildDashboard(loans, const DateRange('2025-02-01', '2025-02-28'), 2);
      expect(d.monthly, hasLength(12));
      expect(d.monthly.first.month, '2024-03');
      final jan = d.monthly[10];
      expect([jan.month, jan.lent, jan.collected, jan.interestEarned], ['2025-01', 100000, 110000, 10000]);
      final feb = d.monthly[11];
      expect([feb.month, feb.lent, feb.collected, feb.interestEarned], ['2025-02', 200000, 55000, 5000]);
    });

    test('overdue portfolio counts uncovered overdue installments', () {
      final d = buildDashboard(loans, const DateRange('2025-02-01', '2025-02-28'), 2);
      // Loan B: first installment (550, due 02-08) fully paid; nothing else due by 02-10.
      expect(d.portfolio.overdue, 0);
      expect(d.portfolio.overdueLoans, 0);
    });

    test('a payment rejected by the server does not change any number', () {
      final withRejected = [
        loans[0],
        report(loanB, [pay('B', 55000, '2025-02-08'), pay('B', 55000, '2025-02-08', id: 'dup', syncError: 'Pago duplicado')], today),
      ];
      const range = DateRange('2025-02-01', '2025-02-28');
      final a = buildDashboard(loans, range, 2);
      final b = buildDashboard(withRejected, range, 2);
      expect(b.period.collected, a.period.collected);
      expect(b.period.interestEarned, a.period.interestEarned);
      expect(b.portfolio.receivable, a.portfolio.receivable);
      expect(b.portfolio.principalOutstanding, a.portfolio.principalOutstanding);
      expect(b.totals.collected, a.totals.collected);
      expect(b.monthly[11].collected, a.monthly[11].collected);
    });
  });

  group('buildAgenda', () {
    test('lists unpaid installments up to the date, overdue first', () {
      final loan = makeLoan('C', 100000, '2025-01-01'); // due 01-08, 01-15, 01-22, 01-29
      final items = buildAgenda([report(loan, [pay('C', 30000, '2025-01-08')], '2025-01-22')], '2025-01-22', '2025-01-22');
      expect(items.map((i) => [i.installmentNumber, i.amountDue, i.isOverdue, i.daysOverdue]).toList(), [
        [2, 25000, true, 7],
        [3, 27500, false, 0],
      ]);
    });

    test('a later "until" includes upcoming installments', () {
      final loan = makeLoan('D', 100000, '2025-01-01');
      final items = buildAgenda([report(loan, const [], '2025-01-08')], '2025-01-08', '2025-01-15');
      expect(items.map((i) => i.installmentNumber), [1, 2]);
      expect(items.first.isOverdue, isFalse);
    });
  });

  test('period presets', () {
    expect(rangeFor(PeriodPreset.thisMonth, '2025-02-10').to, '2025-02-28');
    expect(rangeFor(PeriodPreset.lastMonth, '2025-01-10').from, '2024-12-01');
    expect(rangeFor(PeriodPreset.lastMonth, '2025-01-10').to, '2024-12-31');
    expect(rangeFor(PeriodPreset.thisYear, '2025-06-01').from, '2025-01-01');
  });
}
