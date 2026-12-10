import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';
import '../../payments/domain/payment.dart';
import 'loan.dart';
import 'loan_calculator.dart';

/// Applies payments to a loan's schedule (FIFO) and derives balances. Spec: docs/CALCULOS.md.
/// Port of backend/src/modules/loans/domain/loan-ledger.ts.

class InstallmentState {
  const InstallmentState({required this.installment, required this.paidAmount, required this.status});

  final ScheduledInstallment installment;
  final Cents paidAmount;
  final InstallmentStatus status;

  int get number => installment.number;
  DateOnly get dueDate => installment.dueDate;
  Cents get amount => installment.amount;
  Cents get pending => installment.amount - paidAmount;
}

class PaymentBreakdown {
  const PaymentBreakdown({required this.payment, required this.interestPart, required this.principalPart});

  final Payment payment;
  final Cents interestPart;
  final Cents principalPart;
}

class LoanLedger {
  const LoanLedger({
    required this.installments,
    required this.payments,
    this.rejectedPayments = const [],
    required this.paidAmount,
    required this.balance,
    required this.interestPaid,
    required this.principalPaid,
    required this.lateFeesCollected,
    required this.overdueAmount,
    required this.overdueInstallments,
    required this.daysOverdue,
    required this.nextDue,
    required this.status,
  });

  final List<InstallmentState> installments;
  final List<PaymentBreakdown> payments;

  /// Local payments the server rejected: shown with a warning, excluded from every amount.
  final List<Payment> rejectedPayments;
  final Cents paidAmount;
  final Cents balance;
  final Cents interestPaid;
  final Cents principalPaid;
  final Cents lateFeesCollected;
  final Cents overdueAmount;
  final int overdueInstallments;
  final int daysOverdue;
  final InstallmentState? nextDue;
  final LoanStatus status;
}

int _compareInstants(DateTime a, DateTime b) => a.millisecondsSinceEpoch.compareTo(b.millisecondsSinceEpoch);

/// Order used for the interest split: paidAt, then createdAt, then id.
List<Payment> sortPayments(Iterable<Payment> payments) {
  final sorted = [...payments];
  sorted.sort((a, b) {
    final byDate = a.paidAt.compareTo(b.paidAt);
    if (byDate != 0) return byDate;
    final byCreated = _compareInstants(a.createdAt, b.createdAt);
    if (byCreated != 0) return byCreated;
    return a.id.compareTo(b.id);
  });
  return sorted;
}

/// Splits each payment into interest and principal, proportionally and without cumulative rounding drift.
List<PaymentBreakdown> breakDownPayments({
  required Cents interestAmount,
  required Cents totalAmount,
  required Iterable<Payment> payments,
}) {
  var cumulativePaid = 0;
  var cumulativeInterest = 0;
  return sortPayments(payments).map((payment) {
    cumulativePaid += payment.amount;
    final capped = cumulativePaid < totalAmount ? cumulativePaid : totalAmount;
    final interestUpToHere = proportion(capped, interestAmount, totalAmount);
    final interestPart = interestUpToHere - cumulativeInterest;
    cumulativeInterest = interestUpToHere;
    return PaymentBreakdown(payment: payment, interestPart: interestPart, principalPart: payment.amount - interestPart);
  }).toList();
}

LoanLedger buildLedger(Loan loan, Iterable<Payment> payments, DateOnly today) {
  final live = payments.where((p) => !p.isDeleted).toList();
  // Payments the server rejected (e.g. duplicates) are kept on the device but not counted, like on the server.
  final active = live.where((p) => !p.isRejected).toList();
  final rejected = sortPayments(live.where((p) => p.isRejected));
  final breakdown = breakDownPayments(
    interestAmount: loan.interestAmount,
    totalAmount: loan.totalAmount,
    payments: active,
  );
  final paidAmount = active.fold<int>(0, (sum, p) => sum + p.amount);
  final interestPaid = breakdown.fold<int>(0, (sum, p) => sum + p.interestPart);

  var remaining = paidAmount;
  final installments = scheduleOf(loan).map((installment) {
    final paid = installment.amount < remaining ? installment.amount : remaining;
    remaining -= paid;
    return InstallmentState(
      installment: installment,
      paidAmount: paid,
      status: _installmentStatus(installment, paid, today),
    );
  }).toList();

  final overdue = installments.where((i) => i.status == InstallmentStatus.overdue).toList();
  final rawBalance = loan.totalAmount - paidAmount;
  final balance = rawBalance > 0 ? rawBalance : 0;
  final status = balance == 0
      ? LoanStatus.paid
      : overdue.isNotEmpty
          ? LoanStatus.overdue
          : LoanStatus.active;

  InstallmentState? nextDue;
  for (final i in installments) {
    if (i.status != InstallmentStatus.paid) {
      nextDue = i;
      break;
    }
  }

  return LoanLedger(
    installments: installments,
    payments: breakdown,
    rejectedPayments: rejected,
    paidAmount: paidAmount,
    balance: balance,
    interestPaid: interestPaid,
    principalPaid: paidAmount - interestPaid,
    lateFeesCollected: active.fold<int>(0, (sum, p) => sum + p.lateFee),
    overdueAmount: overdue.fold<int>(0, (sum, i) => sum + i.amount - i.paidAmount),
    overdueInstallments: overdue.length,
    daysOverdue: overdue.isNotEmpty ? daysBetween(overdue.first.dueDate, today) : 0,
    nextDue: nextDue,
    status: status,
  );
}

InstallmentStatus _installmentStatus(ScheduledInstallment installment, Cents paid, DateOnly today) {
  if (paid >= installment.amount) return InstallmentStatus.paid;
  if (installment.dueDate.compareTo(today) < 0) return InstallmentStatus.overdue;
  return paid > 0 ? InstallmentStatus.partial : InstallmentStatus.pending;
}
