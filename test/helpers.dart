import 'package:collections/features/finances/domain/movement.dart';
import 'package:collections/features/loans/domain/loan.dart';
import 'package:collections/features/loans/domain/loan_calculator.dart';
import 'package:collections/features/loans/domain/loan_ledger.dart';
import 'package:collections/features/loans/domain/portfolio.dart';
import 'package:collections/features/payments/domain/payment.dart';

/// Same fixtures as backend/src/modules/reports/domain/portfolio-report.spec.ts.
Loan makeLoan(String id, int principal, String startDate, {int installmentsCount = 4, double rate = 10, String? clientId}) {
  final calc = calculateLoan(LoanTerms(
    principal: principal,
    interestRate: rate,
    frequency: Frequency.weekly,
    installmentsCount: installmentsCount,
    startDate: startDate,
  ));
  final at = DateTime.parse('${startDate}T10:00:00Z');
  return Loan(
    id: id,
    clientId: clientId ?? 'client-$id',
    principal: principal,
    interestRate: rate,
    frequency: Frequency.weekly,
    installmentsCount: installmentsCount,
    startDate: startDate,
    firstDueDate: calc.firstDueDate,
    interestAmount: calc.interestAmount,
    totalAmount: calc.totalAmount,
    createdAt: at,
    updatedAt: at,
  );
}

Payment pay(String loanId, int amount, String paidAt, {int lateFee = 0, String? syncError, String? id}) {
  final at = DateTime.parse('${paidAt}T12:00:00Z');
  return Payment(
    id: id ?? '$loanId-$paidAt',
    loanId: loanId,
    amount: amount,
    lateFee: lateFee,
    paidAt: paidAt,
    createdAt: at,
    updatedAt: at,
    syncError: syncError,
  );
}

LoanView report(Loan loan, List<Payment> payments, String today) => LoanView(
      loan: loan,
      client: ClientRef(id: loan.clientId, fullName: 'Cliente ${loan.id}'),
      ledger: buildLedger(loan, payments, today),
    );

Movement income(int amount, String date, {String? id, String description = 'Ingreso', bool deleted = false, String? syncError}) =>
    _movement(MovementType.income, amount, date, id: id, description: description, deleted: deleted, syncError: syncError);

Movement expense(int amount, String date, {String? id, String description = 'Gasto', bool deleted = false, String? syncError}) =>
    _movement(MovementType.expense, amount, date, id: id, description: description, deleted: deleted, syncError: syncError);

Movement _movement(MovementType type, int amount, String date,
    {String? id, required String description, required bool deleted, String? syncError}) {
  final at = DateTime.parse('${date}T12:00:00Z');
  return Movement(
    id: id ?? '${type.apiValue}-$date-$amount',
    type: type,
    amount: amount,
    date: date,
    description: description,
    createdAt: at,
    updatedAt: at,
    deletedAt: deleted ? at : null,
    syncError: syncError,
  );
}