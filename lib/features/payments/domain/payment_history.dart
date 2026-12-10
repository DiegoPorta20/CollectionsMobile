import '../../dashboard/domain/dashboard.dart';
import '../../loans/domain/loan_ledger.dart';
import '../../loans/domain/portfolio.dart';

class PaymentHistoryItem {
  const PaymentHistoryItem({required this.breakdown, required this.clientId, required this.clientName});
  final PaymentBreakdown breakdown;
  final String clientId;
  final String clientName;
}

/// Payments in [range] with their interest split, most recent first (backend: ReportsService.payments).
List<PaymentHistoryItem> buildPaymentHistory(Portfolio portfolio, DateRange range) {
  final items = [
    for (final view in portfolio.views)
      for (final p in view.ledger.payments)
        if (range.contains(p.payment.paidAt))
          PaymentHistoryItem(breakdown: p, clientId: view.client.id, clientName: view.client.fullName),
  ];
  items.sort((a, b) {
    final byDate = b.breakdown.payment.paidAt.compareTo(a.breakdown.payment.paidAt);
    if (byDate != 0) return byDate;
    return b.breakdown.payment.createdAt.compareTo(a.breakdown.payment.createdAt);
  });
  return items;
}
