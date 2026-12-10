import '../../../core/database/app_database.dart';
import '../../../core/database/row_mappers.dart';
import '../../../core/sync/local_changes.dart';
import '../domain/movement.dart';
import '../domain/movements_repository.dart';

class DriftMovementsRepository implements MovementsRepository {
  DriftMovementsRepository(this._db, this._changes);

  final AppDatabase _db;
  final LocalChanges _changes;

  @override
  Future<Movement?> findById(String id) async {
    final row = await (_db.select(_db.movements)..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : movementFromRow(row);
  }

  @override
  Future<void> save(Movement movement) async {
    await _db.into(_db.movements).insertOnConflictUpdate(movementToCompanion(movement, dirty: true));
    _changes.notify();
  }
}
