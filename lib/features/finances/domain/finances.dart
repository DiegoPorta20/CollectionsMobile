import '../../../core/utils/date_only.dart';
import '../../../core/utils/date_range.dart';
import '../../../core/utils/money.dart';
import '../../loans/domain/loan_ledger.dart';
import 'movement.dart';

/// Monthly accounts ("Cuentas"). Spec: "Cuentas del mes" in docs/CALCULOS.md.
/// Port of backend/src/modules/finances/domain/finances-report.ts.

class FinanceSummary {
  const FinanceSummary({required this.interestEarned, required this.otherIncome, required this.expenses})
      : total = interestEarned + otherIncome,
        net = interestEarned + otherIncome - expenses;

  static const zero = FinanceSummary(interestEarned: 0, otherIncome: 0, expenses: 0);

  /// Interest collected from loans (same as the dashboard's "Ganancia"; late fees excluded).
  final Cents interestEarned;
  final Cents otherIncome;

  /// interestEarned + otherIncome
  final Cents total;
  final Cents expenses;

  /// total − expenses; negative when the month spent more than it earned.
  final Cents net;
}

class MonthFinances {
  const MonthFinances(this.month, this.summary);

  /// YYYY-MM
  final String month;
  final FinanceSummary summary;
}

class YearFinances {
  const YearFinances({required this.year, required this.months, required this.totals});
  final int year;

  /// January first, always 12.
  final List<MonthFinances> months;
  final FinanceSummary totals;
}

/// Movements that count: not deleted and not rejected by the server (a rejected one never reached it).
bool countsInFinances(Movement m) => !m.isDeleted && !m.isRejected;

/// Totals of payments and movements dated inside the range. Deleted movements are ignored.
FinanceSummary summarizeFinances(List<PaymentBreakdown> payments, List<Movement> movements, DateRange range) {
  var interest = 0;
  var income = 0;
  var expenses = 0;
  for (final p in payments) {
    if (range.contains(p.payment.paidAt)) interest += p.interestPart;
  }
  for (final m in movements) {
    if (!countsInFinances(m) || !range.contains(m.date)) continue;
    if (m.isIncome) {
      income += m.amount;
    } else {
      expenses += m.amount;
    }
  }
  return FinanceSummary(interestEarned: interest, otherIncome: income, expenses: expenses);
}

/// The 12 months of a year (January first) and the year's totals.
YearFinances buildYearFinances(int year, List<PaymentBreakdown> payments, List<Movement> movements) {
  String key(int i) => '${year.toString().padLeft(4, '0')}-${(i + 1).toString().padLeft(2, '0')}';
  final interest = List.filled(12, 0);
  final income = List.filled(12, 0);
  final expenses = List.filled(12, 0);
  final index = {for (var i = 0; i < 12; i++) key(i): i};
  for (final p in payments) {
    final i = index[monthOf(p.payment.paidAt)];
    if (i != null) interest[i] += p.interestPart;
  }
  for (final m in movements) {
    final i = countsInFinances(m) ? index[monthOf(m.date)] : null;
    if (i == null) continue;
    if (m.isIncome) {
      income[i] += m.amount;
    } else {
      expenses[i] += m.amount;
    }
  }
  final months = [
    for (var i = 0; i < 12; i++)
      MonthFinances(key(i), FinanceSummary(interestEarned: interest[i], otherIncome: income[i], expenses: expenses[i])),
  ];
  int sum(List<int> values) => values.fold(0, (a, b) => a + b);
  return YearFinances(
    year: year,
    months: months,
    totals: FinanceSummary(interestEarned: sum(interest), otherIncome: sum(income), expenses: sum(expenses)),
  );
}

/// The movements of a month (YYYY-MM) that are not deleted, most recent date first (then newest created).
List<Movement> movementsOfMonth(List<Movement> movements, String month) {
  final list = movements.where((m) => !m.isDeleted && monthOf(m.date) == month).toList();
  list.sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
  });
  return list;
}
