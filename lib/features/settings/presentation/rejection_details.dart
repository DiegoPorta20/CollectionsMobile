import '../../../core/sync/sync_merge.dart';
import '../../../core/utils/formatters.dart';
import '../../loans/domain/portfolio.dart';

/// What the user needs to recognize a change the server rejected, and fix it.
class RejectionDetails {
  const RejectionDetails({required this.title, required this.reason, this.detail, this.loanId, this.hint});

  /// E.g. "Pago de S/ 275.00 · Rosa Pérez".
  final String title;

  /// The server's reason.
  final String reason;

  /// E.g. the payment date.
  final String? detail;

  /// Loan to open for review (payments and loans).
  final String? loanId;

  /// Plain advice on how to fix it, when we can tell.
  final String? hint;
}

bool isDuplicatePaymentReason(String reason) => reason.toLowerCase().contains('duplicado');

/// Resolves a rejection against the local data. Falls back to a generic title when the record is gone.
RejectionDetails describeRejection(SyncRejection r, PortfolioData? data) {
  String clientName(String clientId) {
    for (final c in data?.clients ?? const []) {
      if (c.id == clientId) return c.fullName;
    }
    return data?.deletedClients[clientId] ?? '(cliente eliminado)';
  }

  switch (r.entity) {
    case SyncEntity.payment:
      final payment = data?.payments.where((p) => p.id == r.id).firstOrNull;
      if (payment == null) return RejectionDetails(title: 'Pago', reason: r.reason);
      final loan = data?.loans.where((l) => l.id == payment.loanId).firstOrNull;
      return RejectionDetails(
        title: 'Pago de ${formatMoney(payment.amount)}${loan == null ? '' : ' · ${clientName(loan.clientId)}'}',
        reason: r.reason,
        detail: 'Cobrado el ${formatDate(payment.paidAt)}',
        loanId: payment.loanId,
        hint: isDuplicatePaymentReason(r.reason)
            ? 'Parece que este cobro ya estaba registrado (por ejemplo, en la web). Revisa el préstamo y, '
                'si está repetido, descártalo.'
            : null,
      );
    case SyncEntity.loan:
      final loan = data?.loans.where((l) => l.id == r.id).firstOrNull;
      if (loan == null) return RejectionDetails(title: 'Préstamo', reason: r.reason);
      return RejectionDetails(
        title: 'Préstamo de ${formatMoney(loan.principal)} · ${clientName(loan.clientId)}',
        reason: r.reason,
        detail: 'Del ${formatDate(loan.startDate)}',
        loanId: loan.id,
      );
    case SyncEntity.movement:
      final movement = data?.movements.where((m) => m.id == r.id).firstOrNull;
      if (movement == null) return RejectionDetails(title: 'Movimiento de cuentas', reason: r.reason);
      return RejectionDetails(
        title: '${movement.isIncome ? 'Ingreso' : 'Gasto'} de ${formatMoney(movement.amount)} · ${movement.description}',
        reason: r.reason,
        detail: 'Del ${formatDate(movement.date)}',
        hint: 'Puedes corregirlo en Cuentas o descartarlo.',
      );
    case SyncEntity.client:
      final client = data?.clients.where((c) => c.id == r.id).firstOrNull;
      return RejectionDetails(title: client == null ? 'Cliente' : 'Cliente · ${client.fullName}', reason: r.reason);
  }
}
