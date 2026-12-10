import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';

/// Income or expense outside the lending business ("Cuentas"). Spec: docs/CALCULOS.md, "Cuentas del mes".
enum MovementType {
  income('INCOME'),
  expense('EXPENSE');

  const MovementType(this.apiValue);
  final String apiValue;

  static MovementType fromApi(String value) => values.firstWhere((t) => t.apiValue == value, orElse: () => expense);
}

class Movement {
  const Movement({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncError,
  });

  final String id;
  final MovementType type;

  /// Always > 0; [type] gives the sign.
  final Cents amount;
  final DateOnly date;
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Reason the server rejected this local movement. While set, it is kept on the device but left out of
  /// the totals so local numbers match the server's (same as rejected payments).
  final String? syncError;

  bool get isDeleted => deletedAt != null;
  bool get isRejected => syncError != null;
  bool get isIncome => type == MovementType.income;

  /// Saving a change clears the rejection (the edited record is sent again).
  Movement copyWith({
    MovementType? type,
    Cents? amount,
    DateOnly? date,
    String? description,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
  }) {
    return Movement(
      id: id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      description: description ?? this.description,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }
}

/// The editable fields of a movement. The description is trimmed.
class MovementInput {
  MovementInput({required this.type, required this.amount, required this.date, required String description})
      : description = description.trim();

  final MovementType type;
  final Cents amount;
  final DateOnly date;
  final String description;
}

/// Backend limits (docs/API.md, "Cuentas"): amount 0.01 to 10 000 000; description 1 to 150 characters.
const maxMovementAmount = 1000000000;
const maxMovementDescription = 150;

/// Returns a user-facing message if the movement breaks a rule, otherwise null.
String? validateMovementAmount(Cents? amount) {
  if (amount == null) return 'Escribe un monto válido';
  if (amount <= 0) return 'El monto debe ser mayor a 0.';
  if (amount > maxMovementAmount) return 'El monto es muy alto (máx. 10,000,000).';
  return null;
}

String? validateMovementDescription(String description) {
  final text = description.trim();
  if (text.isEmpty) return 'Escribe una descripción';
  if (text.length > maxMovementDescription) return 'La descripción es muy larga (máx. 150).';
  return null;
}

String? validateMovement(MovementInput input) =>
    validateMovementAmount(input.amount) ??
    (isValidDateOnly(input.date) ? null : 'La fecha no es válida.') ??
    validateMovementDescription(input.description);
