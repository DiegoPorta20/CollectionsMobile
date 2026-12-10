import '../../../core/database/app_database.dart';
import '../../../core/database/row_mappers.dart';
import '../../../core/sync/local_changes.dart';
import '../domain/client.dart';
import '../domain/clients_repository.dart';

class DriftClientsRepository implements ClientsRepository {
  DriftClientsRepository(this._db, this._changes);

  final AppDatabase _db;
  final LocalChanges _changes;

  @override
  Future<Client?> findById(String id) async {
    final row = await (_db.select(_db.clients)..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : clientFromRow(row);
  }

  @override
  Future<void> save(Client client) async {
    await _db.into(_db.clients).insertOnConflictUpdate(clientToCompanion(client, dirty: true));
    _changes.notify();
  }
}
