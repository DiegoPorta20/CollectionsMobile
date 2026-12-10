import '../../../core/utils/date_only.dart';
import '../../../core/utils/date_range.dart';
import '../../../core/utils/money.dart';
import '../../finances/domain/finances.dart';
import '../../finances/domain/movement.dart';
import '../../loans/domain/loan.dart';
import '../../loans/domain/loan_ledger.dart';
import '../../loans/domain/portfolio.dart';

export '../../../core/utils/date_range.dart';

/// Pure reporting over loans and their ledgers. Spec: "Indicadores del panel" in docs/CALCULOS.md.
/// Port of buildDashboard in backend/src/modules/reports/domain/portfolio-report.ts.

class PeriodSummary {
  const PeriodSummary({
    required this.range,
    required this.lent,
    required this.collected,
    required this.interestEarned,
    required this.principalRecovered,
    required this.lateFeesCollected,
    required this.newLoans,
    required this.otherIncome,
    required this.expenses,
    required this.net,
  });

  final DateRange range;
  final Cents lent;
  final Cents collected;
  final Cents interestEarned;
  final Cents principalRecovered;
  final Cents lateFeesCollected;
  final int newLoans;

  /// Movements outside the lending business ("Cuentas").
  final Cents otherIncome;
  final Cents expenses;

  /// interestEarned + otherIncome − expenses ("Queda").
  final Cents net;
}

class PortfolioSummary {
  const PortfolioSummary({
    required this.principalOutstanding,
    required this.receivable,
    required this.overdue,
    required this.interestPending,
    required this.activeLoans,
    required this.overdueLoans,
    required this.clients,
  });

  final Cents principalOutstanding;
  final Cents receivable;
  final Cents overdue;
  final Cents interestPending;
  final int activeLoans;
  final int overdueLoans;
  final int clients;
}

class Totals {
  const Totals({required this.lent, required this.collected, required this.interestEarned, required this.lateFeesCollected});
  final Cents lent;
  final Cents collected;
  final Cents interestEarned;
  final Cents lateFeesCollected;
}

class MonthlyBucket {
  MonthlyBucket(this.month);
  final String month;
  Cents lent = 0;
  Cents collected = 0;
  Cents interestEarned = 0;
}

class Dashboard {
  const Dashboard({required this.period, required this.portfolio, required this.totals, required this.monthly});
  final PeriodSummary period;
  final PortfolioSummary portfolio;
  final Totals totals;
  final List<MonthlyBucket> monthly;
}

int _sum<T>(Iterable<T> items, int Function(T item) value) => items.fold(0, (total, item) => total + value(item));

Dashboard buildDashboard(List<LoanView> loans, DateRange range, int clientsCount, [List<Movement> movements = const []]) {
  final payments = <PaymentBreakdown>[for (final l in loans) ...l.ledger.payments];
  final finances = summarizeFinances(payments, movements, range);
  final open = loans.where((l) => l.ledger.status != LoanStatus.paid).toList();

  final periodLoans = loans.where((l) => range.contains(l.loan.startDate)).toList();
  final periodPayments = payments.where((p) => range.contains(p.payment.paidAt)).toList();
  final collected = _sum(periodPayments, (p) => p.payment.amount);
  final interestEarned = _sum(periodPayments, (p) => p.interestPart);

  final firstMonth = addMonths(startOfMonth(range.to), -11);
  final monthly = List.generate(12, (i) => MonthlyBucket(monthOf(addMonths(firstMonth, i))));
  final byMonth = {for (final m in monthly) m.month: m};
  for (final l in loans) {
    byMonth[monthOf(l.loan.startDate)]?.lent += l.loan.principal;
  }
  for (final p in payments) {
    final bucket = byMonth[monthOf(p.payment.paidAt)];
    if (bucket != null) {
      bucket.collected += p.payment.amount;
      bucket.interestEarned += p.interestPart;
    }
  }

  return Dashboard(
    period: PeriodSummary(
      range: range,
      lent: _sum(periodLoans, (l) => l.loan.principal),
      collected: collected,
      interestEarned: interestEarned,
      principalRecovered: collected - interestEarned,
      lateFeesCollected: _sum(periodPayments, (p) => p.payment.lateFee),
      newLoans: periodLoans.length,
      otherIncome: finances.otherIncome,
      expenses: finances.expenses,
      net: finances.net,
    ),
    portfolio: PortfolioSummary(
      principalOutstanding: _sum(open, (l) => l.loan.principal - l.ledger.principalPaid),
      receivable: _sum(open, (l) => l.ledger.balance),
      overdue: _sum(open, (l) => l.ledger.overdueAmount),
      interestPending: _sum(open, (l) => l.loan.interestAmount - l.ledger.interestPaid),
      activeLoans: open.length,
      overdueLoans: open.where((l) => l.ledger.status == LoanStatus.overdue).length,
      clients: clientsCount,
    ),
    totals: Totals(
      lent: _sum(loans, (l) => l.loan.principal),
      collected: _sum(payments, (p) => p.payment.amount),
      interestEarned: _sum(payments, (p) => p.interestPart),
      lateFeesCollected: _sum(payments, (p) => p.payment.lateFee),
    ),
    monthly: monthly,
  );
}

enum PeriodPreset { thisMonth, lastMonth, thisYear, custom }

DateRange rangeFor(PeriodPreset preset, DateOnly today, {DateRange? custom}) {
  switch (preset) {
    case PeriodPreset.thisMonth:
      return DateRange(startOfMonth(today), endOfMonth(today));
    case PeriodPreset.lastMonth:
      final start = addMonths(startOfMonth(today), -1);
      return DateRange(start, endOfMonth(start));
    case PeriodPreset.thisYear:
      final year = today.substring(0, 4);
      return DateRange('$year-01-01', '$year-12-31');
    case PeriodPreset.custom:
      return custom ?? DateRange(startOfMonth(today), endOfMonth(today));
  }
}
