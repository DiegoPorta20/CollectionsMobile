import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/date_range.dart';
import '../../loans/domain/loan_ledger.dart';
import '../../loans/domain/portfolio.dart';
import '../domain/finances.dart';
import '../domain/movement.dart';

List<PaymentBreakdown> _payments(Portfolio p) => [for (final v in p.views) ...v.ledger.payments];

/// "Cuentas" of a year, computed locally from the device database.
final yearFinancesProvider = Provider.family<AsyncValue<YearFinances>, int>((ref, year) {
  return ref.watch(portfolioProvider).whenData((p) => buildYearFinances(year, _payments(p), p.data.movements));
});

class MonthAccount {
  const MonthAccount({required this.month, required this.summary, required this.movements});

  /// YYYY-MM
  final String month;
  final FinanceSummary summary;

  /// Not deleted, most recent first. Includes the ones rejected by the server (shown with a warning).
  final List<Movement> movements;
}

/// One month (YYYY-MM) of "Cuentas": the account summary and its movements.
final monthAccountProvider = Provider.family<AsyncValue<MonthAccount>, String>((ref, month) {
  final first = '$month-01';
  return ref.watch(portfolioProvider).whenData((p) => MonthAccount(
        month: month,
        summary: summarizeFinances(_payments(p), p.data.movements, DateRange(first, endOfMonth(first))),
        movements: movementsOfMonth(p.data.movements, month),
      ));
});

/// Valid `YYYY-MM` from the route.
bool isValidMonth(String value) => RegExp(r'^\d{4}-\d{2}$').hasMatch(value) && isValidDateOnly('$value-01');
