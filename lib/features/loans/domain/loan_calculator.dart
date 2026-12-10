import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';
import 'loan.dart';

/// Pure loan math. Spec: docs/CALCULOS.md. Port of backend/src/modules/loans/domain/loan-calculator.ts;
/// both must give identical results (the server rejects synced loans whose amounts differ).

class LoanTerms {
  const LoanTerms({
    required this.principal,
    required this.interestRate,
    required this.frequency,
    required this.installmentsCount,
    required this.startDate,
    this.firstDueDate,
  });

  final Cents principal;
  final double interestRate;
  final Frequency frequency;
  final int installmentsCount;
  final DateOnly startDate;
  final DateOnly? firstDueDate;
}

class ScheduledInstallment {
  const ScheduledInstallment({
    required this.number,
    required this.dueDate,
    required this.amount,
    required this.principal,
    required this.interest,
  });

  final int number;
  final DateOnly dueDate;
  final Cents amount;
  final Cents principal;
  final Cents interest;
}

class LoanCalculation {
  const LoanCalculation({
    required this.firstDueDate,
    required this.interestAmount,
    required this.totalAmount,
    required this.installments,
  });

  final DateOnly firstDueDate;
  final Cents interestAmount;
  final Cents totalAmount;
  final List<ScheduledInstallment> installments;
}

Cents calculateInterest({
  required Cents principal,
  required double interestRate,
  required Frequency frequency,
  required int installmentsCount,
}) {
  final rateHundredths = BigInt.from((interestRate * 100).round());
  final numerator = BigInt.from(principal) * rateHundredths * BigInt.from(installmentsCount);
  final denominator = BigInt.from(10000 * frequency.installmentsPerMonth);
  return divideRoundHalfUp(numerator, denominator).toInt();
}

/// Every installment is rounded up to a multiple of this (S/ 0.50), so the client pays round amounts.
const Cents installmentRounding = 50;

/// Equal installment: (principal + interest) / n, rounded up to [installmentRounding].
Cents calculateInstallment(Cents principal, Cents interest, int installmentsCount) {
  final raw = principal + interest;
  final perInstallment = (raw + installmentsCount - 1) ~/ installmentsCount; // ceil for non-negative ints
  return (perInstallment + installmentRounding - 1) ~/ installmentRounding * installmentRounding;
}

DateOnly defaultFirstDueDate(DateOnly startDate, Frequency frequency) => _dueDateAfter(startDate, frequency, 1);

bool _isSunday(DateOnly date) => toUtcDate(date).weekday == DateTime.sunday;

/// Daily loans are not collected on Sundays: the next day that is not a Sunday.
DateOnly _nextCollectionDay(DateOnly date) {
  final next = addDays(date, 1);
  return _isSunday(next) ? addDays(next, 1) : next;
}

DateOnly _dueDateAfter(DateOnly base, Frequency frequency, int periods) {
  switch (frequency) {
    case Frequency.daily:
      var date = base;
      for (var i = 0; i < periods; i++) {
        date = _nextCollectionDay(date);
      }
      return date;
    case Frequency.weekly:
      return addDays(base, 7 * periods);
    case Frequency.biweekly:
      return addDays(base, 14 * periods);
    case Frequency.monthly:
      return addMonths(base, periods);
  }
}

LoanCalculation calculateLoan(LoanTerms terms) {
  final baseInterest = calculateInterest(
    principal: terms.principal,
    interestRate: terms.interestRate,
    frequency: terms.frequency,
    installmentsCount: terms.installmentsCount,
  );
  final installment = calculateInstallment(terms.principal, baseInterest, terms.installmentsCount);
  final totalAmount = installment * terms.installmentsCount;
  final interestAmount = totalAmount - terms.principal;
  final firstDueDate = terms.firstDueDate ?? defaultFirstDueDate(terms.startDate, terms.frequency);
  return LoanCalculation(
    firstDueDate: firstDueDate,
    interestAmount: interestAmount,
    totalAmount: totalAmount,
    installments: buildSchedule(
      frequency: terms.frequency,
      installmentsCount: terms.installmentsCount,
      firstDueDate: firstDueDate,
      interestAmount: interestAmount,
      totalAmount: totalAmount,
    ),
  );
}

/// Installments of a stored loan. Loans created with the current rule have equal installments; older ones
/// (total not divisible by n) keep the remainder in the last installment.
List<ScheduledInstallment> buildSchedule({
  required Frequency frequency,
  required int installmentsCount,
  required DateOnly firstDueDate,
  required Cents interestAmount,
  required Cents totalAmount,
}) {
  final n = installmentsCount;
  final base = totalAmount ~/ n;
  final installments = <ScheduledInstallment>[];
  var cumulativeAmount = 0;
  var cumulativeInterest = 0;
  // A daily first due date on a Sunday moves to Monday, like every other collection day.
  var dueDate = frequency == Frequency.daily && _isSunday(firstDueDate) ? addDays(firstDueDate, 1) : firstDueDate;
  for (var i = 1; i <= n; i++) {
    final amount = i < n ? base : totalAmount - base * (n - 1);
    cumulativeAmount += amount;
    final interestUpToHere = proportion(cumulativeAmount, interestAmount, totalAmount);
    final interest = interestUpToHere - cumulativeInterest;
    cumulativeInterest = interestUpToHere;
    if (i > 1) {
      dueDate = frequency == Frequency.daily ? _nextCollectionDay(dueDate) : _dueDateAfter(firstDueDate, frequency, i - 1);
    }
    installments.add(ScheduledInstallment(
      number: i,
      dueDate: dueDate,
      amount: amount,
      principal: amount - interest,
      interest: interest,
    ));
  }
  return installments;
}

List<ScheduledInstallment> scheduleOf(Loan loan) => buildSchedule(
      frequency: loan.frequency,
      installmentsCount: loan.installmentsCount,
      firstDueDate: loan.firstDueDate,
      interestAmount: loan.interestAmount,
      totalAmount: loan.totalAmount,
    );
