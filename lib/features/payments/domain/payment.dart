import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';

class Payment {
  const Payment({
    required this.id,
    required this.loanId,
    required this.amount,
    this.lateFee = 0,
    required this.paidAt,
    this.note,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncError,
  });

  final String id;
  final String loanId;
  final Cents amount;

  /// Optional late fee decided by the lender. Not part of accounting.
  final Cents lateFee;
  final DateOnly paidAt;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Reason the server rejected this local payment (e.g. a duplicate). While set, the payment is kept on
  /// the device but left out of balances so local numbers match the server's.
  final String? syncError;

  bool get isDeleted => deletedAt != null;
  bool get isRejected => syncError != null;

  /// Saving a change clears the rejection (the edited record is sent again).
  Payment copyWith({DateTime? updatedAt, DateTime? Function()? deletedAt}) {
    return Payment(
      id: id,
      loanId: loanId,
      amount: amount,
      lateFee: lateFee,
      paidAt: paidAt,
      note: note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }
}
