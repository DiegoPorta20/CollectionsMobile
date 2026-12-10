import '../../../core/database/app_database.dart';
import '../../../core/database/row_mappers.dart';
import '../../../core/sync/local_changes.dart';
import '../domain/payment.dart';
import '../domain/payments_repository.dart';

class DriftPaymentsRepository implements PaymentsRepository {
  DriftPaymentsRepository(this._db, this._changes);

  final AppDatabase _db;
  final LocalChanges _changes;

  @override
  Future<Payment?> findById(String id) async {
    final row = await (_db.select(_db.payments)..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : paymentFromRow(row);
  }

  @override
  Future<void> save(Payment payment) async {
    await _db.into(_db.payments).insertOnConflictUpdate(paymentToCompanion(payment, dirty: true));
    _changes.notify();
  }
}
