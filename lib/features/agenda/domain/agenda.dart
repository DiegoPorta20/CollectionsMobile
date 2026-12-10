import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';
import '../../loans/domain/loan.dart';
import '../../loans/domain/portfolio.dart';

/// Port of buildAgenda in backend/src/modules/reports/domain/portfolio-report.ts.

class AgendaItem {
  const AgendaItem({
    required this.loanId,
    required this.clientId,
    required this.clientName,
    required this.phone,
    required this.installmentNumber,
    required this.installmentsCount,
    required this.dueDate,
    required this.amountDue,
    required this.isOverdue,
    required this.daysOverdue,
  });

  final String loanId;
  final String clientId;
  final String clientName;
  final String? phone;
  final int installmentNumber;
  final int installmentsCount;
  final DateOnly dueDate;
  final Cents amountDue;
  final bool isOverdue;
  final int daysOverdue;
}

/// Unpaid installments due on or before [until], oldest first.
List<AgendaItem> buildAgenda(List<LoanView> loans, DateOnly today, DateOnly until) {
  final items = <AgendaItem>[
    for (final view in loans)
      for (final i in view.ledger.installments)
        if (i.status != InstallmentStatus.paid && i.dueDate.compareTo(until) <= 0)
          AgendaItem(
            loanId: view.loan.id,
            clientId: view.client.id,
            clientName: view.client.fullName,
            phone: view.client.phone,
            installmentNumber: i.number,
            installmentsCount: view.loan.installmentsCount,
            dueDate: i.dueDate,
            amountDue: i.amount - i.paidAmount,
            isOverdue: i.dueDate.compareTo(today) < 0,
            daysOverdue: i.dueDate.compareTo(today) < 0 ? daysBetween(i.dueDate, today) : 0,
          ),
  ];
  items.sort((a, b) {
    final byDate = a.dueDate.compareTo(b.dueDate);
    return byDate != 0 ? byDate : a.clientName.toLowerCase().compareTo(b.clientName.toLowerCase());
  });
  return items;
}
