import '../../../core/errors.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';
import '../../clients/domain/clients_repository.dart';
import 'loan.dart';
import 'loan_calculator.dart';
import 'loans_repository.dart';

class NewLoanInput {
  const NewLoanInput({required this.clientId, required this.terms, this.lateFeePerInstallment = 0, this.notes});
  final String clientId;
  final LoanTerms terms;
  final Cents lateFeePerInstallment;
  final String? notes;
}

/// Returns a user-facing message if the terms are outside the API limits, otherwise null.
String? validateLoanTerms(LoanTerms terms) {
  if (terms.principal < 1 || terms.principal > 1000000000) return 'El capital debe estar entre 0.01 y 10,000,000.';
  final rateHundredths = terms.interestRate * 100;
  if (terms.interestRate < 0 || terms.interestRate > 100) return 'La tasa debe estar entre 0 y 100 %.';
  if ((rateHundredths - rateHundredths.round()).abs() > 1e-6) return 'La tasa admite como máximo 2 decimales.';
  if (terms.installmentsCount < 1 || terms.installmentsCount > 120) return 'Las cuotas deben estar entre 1 y 120.';
  if (!isValidDateOnly(terms.startDate)) return 'La fecha del préstamo no es válida.';
  final first = terms.firstDueDate;
  if (first != null) {
    if (!isValidDateOnly(first)) return 'La fecha de la primera cuota no es válida.';
    if (first.compareTo(terms.startDate) < 0) return 'La primera cuota no puede ser antes del préstamo.';
  }
  return null;
}

/// Returns a user-facing message if the late fee per installment is outside the API limits, otherwise null.
String? validateLateFeePerInstallment(Cents value) =>
    value < 0 || value > 1000000000 ? 'La mora por cuota debe estar entre 0 y 10,000,000.' : null;

/// Loan commands, applied locally first (same rules as backend LoansService).
class LoanUseCases {
  LoanUseCases({
    required this.loans,
    required this.clients,
    required this.portfolio,
    this.clock = const Clock(),
    this.ids = const IdGenerator(),
  });

  final LoansRepository loans;
  final ClientsRepository clients;
  final PortfolioRepository portfolio;
  final Clock clock;
  final IdGenerator ids;

  Future<Loan> create(NewLoanInput input) async {
    final error = validateLoanTerms(input.terms);
    if (error != null) throw DomainException(error);
    final feeError = validateLateFeePerInstallment(input.lateFeePerInstallment);
    if (feeError != null) throw DomainException(feeError);
    final client = await clients.findById(input.clientId);
    if (client == null || client.isDeleted) throw const DomainException('El cliente no existe.');
    final notes = input.notes?.trim();
    if ((notes?.length ?? 0) > 2000) throw const DomainException('Las notas son muy largas (máx. 2000).');

    final calc = calculateLoan(input.terms);
    final now = clock.now();
    final loan = Loan(
      id: ids.next(),
      clientId: input.clientId,
      principal: input.terms.principal,
      interestRate: input.terms.interestRate,
      frequency: input.terms.frequency,
      installmentsCount: input.terms.installmentsCount,
      startDate: input.terms.startDate,
      firstDueDate: calc.firstDueDate,
      interestAmount: calc.interestAmount,
      totalAmount: calc.totalAmount,
      lateFeePerInstallment: input.lateFeePerInstallment,
      notes: notes == null || notes.isEmpty ? null : notes,
      createdAt: now,
      updatedAt: now,
    );
    await loans.save(loan);
    return loan;
  }

  Future<void> updateNotes(String id, String? notes) async {
    final loan = await _require(id);
    final clean = notes?.trim();
    if ((clean?.length ?? 0) > 2000) throw const DomainException('Las notas son muy largas (máx. 2000).');
    await loans.save(loan.copyWith(notes: () => clean == null || clean.isEmpty ? null : clean, updatedAt: clock.now()));
  }

  Future<void> updateLateFeePerInstallment(String id, Cents value) async {
    final error = validateLateFeePerInstallment(value);
    if (error != null) throw DomainException(error);
    final loan = await _require(id);
    await loans.save(loan.copyWith(lateFeePerInstallment: value, updatedAt: clock.now()));
  }

  Future<void> delete(String id) async {
    final loan = await _require(id);
    final data = await portfolio.load();
    if (data.payments.any((p) => p.loanId == id)) {
      throw const DomainException('El préstamo tiene pagos registrados. Elimina los pagos primero.');
    }
    final now = clock.now();
    await loans.save(loan.copyWith(updatedAt: now, deletedAt: () => now));
  }

  Future<Loan> _require(String id) async {
    final loan = await loans.findById(id);
    if (loan == null || loan.isDeleted) throw const DomainException('El préstamo no existe.');
    return loan;
  }
}

/// Preview shown while creating a loan; null when the terms are not valid yet.
LoanCalculation? previewLoan(LoanTerms? terms) {
  if (terms == null || validateLoanTerms(terms) != null) return null;
  return calculateLoan(terms);
}
