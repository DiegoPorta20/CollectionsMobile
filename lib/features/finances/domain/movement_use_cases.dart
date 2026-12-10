import '../../../core/errors.dart';
import '../../../core/utils/clock.dart';
import 'movement.dart';
import 'movements_repository.dart';

/// Movement commands, applied locally first (same rules as backend MovementsService).
class MovementUseCases {
  MovementUseCases({required this.movements, this.clock = const Clock(), this.ids = const IdGenerator()});

  final MovementsRepository movements;
  final Clock clock;
  final IdGenerator ids;

  Future<Movement> create(MovementInput input) async {
    _validate(input);
    final now = clock.now();
    final movement = Movement(
      id: ids.next(),
      type: input.type,
      amount: input.amount,
      date: input.date,
      description: input.description,
      createdAt: now,
      updatedAt: now,
    );
    await movements.save(movement);
    return movement;
  }

  Future<Movement> update(String id, MovementInput input) async {
    _validate(input);
    final current = await _require(id);
    final updated = current.copyWith(
      type: input.type,
      amount: input.amount,
      date: input.date,
      description: input.description,
      updatedAt: clock.now(),
    );
    await movements.save(updated);
    return updated;
  }

  /// Soft delete, so it propagates to other devices.
  Future<void> delete(String id) async {
    final movement = await _require(id);
    final now = clock.now();
    await movements.save(movement.copyWith(updatedAt: now, deletedAt: () => now));
  }

  Future<Movement> _require(String id) async {
    final movement = await movements.findById(id);
    if (movement == null || movement.isDeleted) throw const DomainException('El movimiento no existe.');
    return movement;
  }

  static void _validate(MovementInput input) {
    final error = validateMovement(input);
    if (error != null) throw DomainException(error);
  }
}
