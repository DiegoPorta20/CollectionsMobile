import 'package:collections/features/loans/domain/loan.dart';
import 'package:collections/features/loans/domain/loan_ledger.dart';
import 'package:collections/features/payments/domain/payment.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// "Pagos del caso 1" in docs/CALCULOS.md.
void main() {
  final loan = makeLoan('L1', 100000, '2025-01-01'); // interest 100, total 1100

  test('case 1 payments: FIFO allocation, proportional interest, overdue', () {
    final ledger = buildLedger(loan, [pay('L1', 30000, '2025-01-08'), pay('L1', 20000, '2025-01-16')], '2025-01-20');

    expect(ledger.paidAmount, 50000);
    expect(ledger.balance, 60000);
    expect(ledger.payments.map((p) => p.interestPart), [2727, 1818]);
    expect(ledger.interestPaid, 4545);
    expect(ledger.principalPaid, 45455);

    expect(ledger.installments.map((i) => i.paidAmount), [27500, 22500, 0, 0]);
    expect(ledger.installments.map((i) => i.status), [
      InstallmentStatus.paid,
      InstallmentStatus.overdue,
      InstallmentStatus.pending,
      InstallmentStatus.pending,
    ]);
    expect(ledger.status, LoanStatus.overdue);
    expect(ledger.overdueAmount, 5000);
    expect(ledger.overdueInstallments, 1);
    expect(ledger.daysOverdue, 5);
    expect(ledger.nextDue?.number, 2);
  });

  test('payments are split in paidAt, createdAt, id order regardless of input order', () {
    final ledger = buildLedger(loan, [pay('L1', 20000, '2025-01-16'), pay('L1', 30000, '2025-01-08')], '2025-01-20');
    expect(ledger.payments.map((p) => p.payment.paidAt), ['2025-01-08', '2025-01-16']);
    expect(ledger.payments.map((p) => p.interestPart), [2727, 1818]);
  });

  test('partial installment not yet due is PARTIAL; fully paid loan is PAID', () {
    final partial = buildLedger(loan, [pay('L1', 10000, '2025-01-02')], '2025-01-05');
    expect(partial.installments.first.status, InstallmentStatus.partial);
    expect(partial.status, LoanStatus.active);

    final paid = buildLedger(loan, [pay('L1', 110000, '2025-01-02')], '2025-03-01');
    expect(paid.balance, 0);
    expect(paid.status, LoanStatus.paid);
    expect(paid.interestPaid, 10000);
    expect(paid.nextDue, isNull);
  });

  test('deleted payments and late fees do not change the balance', () {
    final deleted = Payment(
      id: 'x',
      loanId: 'L1',
      amount: 50000,
      paidAt: '2025-01-08',
      createdAt: DateTime.utc(2025),
      updatedAt: DateTime.utc(2025),
      deletedAt: DateTime.utc(2025, 1, 9),
    );
    final ledger = buildLedger(loan, [deleted, pay('L1', 27500, '2025-01-08', lateFee: 500)], '2025-01-10');
    expect(ledger.paidAmount, 27500);
    expect(ledger.balance, 82500);
    expect(ledger.lateFeesCollected, 500);
    expect(ledger.interestPaid, 2500);
  });

  test('payments rejected by the server are listed apart and not counted', () {
    final ledger = buildLedger(
      loan,
      [
        pay('L1', 27500, '2025-01-08', lateFee: 500),
        pay('L1', 27500, '2025-01-08', id: 'dup', lateFee: 300, syncError: 'Pago duplicado'),
      ],
      '2025-01-10',
    );
    expect(ledger.paidAmount, 27500);
    expect(ledger.balance, 82500);
    expect(ledger.lateFeesCollected, 500);
    expect(ledger.interestPaid, 2500);
    expect(ledger.payments, hasLength(1));
    expect(ledger.installments.first.status, InstallmentStatus.paid);
    expect(ledger.installments[1].paidAmount, 0);
    expect(ledger.rejectedPayments.map((p) => p.id), ['dup']);
  });
}
