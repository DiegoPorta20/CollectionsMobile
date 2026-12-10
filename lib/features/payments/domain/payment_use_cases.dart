import '../../../core/errors.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';
import '../../loans/domain/loans_repository.dart';
import '../../loans/domain/portfolio.dart';
import 'payment.dart';
import 'payments_repository.dart';

class NewPaymentInput {
  const NewPaymentInput({required this.loanId, required this.amount, this.lateFee = 0, required this.paidAt, this.note});
  final String loanId;
  final Cents amount;
  final Cents lateFee;
  final DateOnly paidAt;
  final String? note;
}

/// Returns a user-facing message if the payment breaks a rule, otherwise null.
String? validatePayment({required Cents amount, required Cents lateFee, required DateOnly paidAt, required LoanView loan}) {
  if (amount <= 0) return 'El monto debe ser mayor a 0.';
  if (amount > loan.ledger.balance) return 'El monto no puede superar el saldo pendiente.';
  if (lateFee < 0 || lateFee > 1000000000) return 'La mora no es válida.';
  if (!isValidDateOnly(paidAt)) return 'La fecha no es válida.';
  if (paidAt.compareTo(loan.loan.startDate) < 0) return 'La fecha es anterior al inicio del préstamo.';
  return null;
}

/// Payment commands, applied locally first (same rules as backend LoansService).
class PaymentUseCases {
  PaymentUseCases({required this.payments, required this.portfolio, this.clock = const Clock(), this.ids = const IdGenerator()});

  final PaymentsRepository payments;
  final PortfolioRepository portfolio;
  final Clock clock;
  final IdGenerator ids;

  Future<Payment> register(NewPaymentInput input) async {
    final view = Portfolio.build(await portfolio.load(), clock.today()).loan(input.loanId);
    if (view == null) throw const DomainException('El préstamo no existe.');
    final error = validatePayment(amount: input.amount, lateFee: input.lateFee, paidAt: input.paidAt, loan: view);
    if (error != null) throw DomainException(error);
    final note = input.note?.trim();
    if ((note?.length ?? 0) > 500) throw const DomainException('La nota es muy larga (máx. 500).');
    final now = clock.now();
    final payment = Payment(
      id: ids.next(),
      loanId: input.loanId,
      amount: input.amount,
      lateFee: input.lateFee,
      paidAt: input.paidAt,
      note: note == null || note.isEmpty ? null : note,
      createdAt: now,
      updatedAt: now,
    );
    await payments.save(payment);
    return payment;
  }

  Future<void> delete(String id) async {
    final payment = await payments.findById(id);
    if (payment == null || payment.isDeleted) throw const DomainException('El pago no existe.');
    final now = clock.now();
    await payments.save(payment.copyWith(updatedAt: now, deletedAt: () => now));
  }
}
