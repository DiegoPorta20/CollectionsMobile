import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../utils/clock.dart';
import 'sync_dtos.dart';
import 'sync_merge.dart';

/// Transport for `POST /sync`. Throws ApiException on failure.
abstract interface class SyncApi {
  Future<Map<String, dynamic>> sync(Map<String, dynamic> body);
}

class SyncOutcome {
  const SyncOutcome({required this.sent, required this.received, required this.applied, required this.rejected, required this.serverTime});

  final int sent;
  final int received;
  final int applied;
  final List<SyncRejection> rejected;
  final DateTime serverTime;
}

const lastServerTimeKey = 'lastServerTime';

/// Last measured server − device clock difference in milliseconds (see [Clock]).
const clockOffsetKey = 'clockOffsetMs';

/// Reads the persisted clock offset (0 if never measured); used at startup.
Future<ClockOffset> loadClockOffset(AppDatabase db) async =>
    ClockOffset(int.tryParse(await db.readValue(clockOffsetKey) ?? '') ?? 0);

/// Pushes dirty records and pulls server changes (protocol in docs/API.md).
/// Local unsynced data is never discarded: records stay dirty until the server accepts them.
class SyncEngine {
  SyncEngine(this._db, this._api, {this._clock = const Clock()});

  final AppDatabase _db;
  final SyncApi _api;

  /// Its device time measures the round trip; its offset is updated with the server's clock.
  final Clock _clock;

  late final List<_TableSync<dynamic>> _tables = [
    _TableSync<ClientRow>(
      entity: SyncEntity.client,
      table: _db.clients,
      sqlName: 'clients',
      dirtyRows: () => (_db.select(_db.clients)..where((t) => t.dirty.equals(true))).get(),
      toJson: clientRowToJson,
      idOf: (r) => r.id,
      updatedAtOf: (r) => r.updatedAt,
      upsert: (j) => _db.into(_db.clients).insertOnConflictUpdate(clientFromJson(j)),
    ),
    _TableSync<LoanRow>(
      entity: SyncEntity.loan,
      table: _db.loans,
      sqlName: 'loans',
      dirtyRows: () => (_db.select(_db.loans)..where((t) => t.dirty.equals(true))).get(),
      toJson: loanRowToJson,
      idOf: (r) => r.id,
      updatedAtOf: (r) => r.updatedAt,
      upsert: (j) => _db.into(_db.loans).insertOnConflictUpdate(loanFromJson(j)),
    ),
    _TableSync<PaymentRow>(
      entity: SyncEntity.payment,
      table: _db.payments,
      sqlName: 'payments',
      dirtyRows: () => (_db.select(_db.payments)..where((t) => t.dirty.equals(true))).get(),
      toJson: paymentRowToJson,
      idOf: (r) => r.id,
      updatedAtOf: (r) => r.updatedAt,
      upsert: (j) => _db.into(_db.payments).insertOnConflictUpdate(paymentFromJson(j)),
    ),
    _TableSync<MovementRow>(
      entity: SyncEntity.movement,
      table: _db.movements,
      sqlName: 'movements',
      dirtyRows: () => (_db.select(_db.movements)..where((t) => t.dirty.equals(true))).get(),
      toJson: movementRowToJson,
      idOf: (r) => r.id,
      updatedAtOf: (r) => r.updatedAt,
      upsert: (j) => _db.into(_db.movements).insertOnConflictUpdate(movementFromJson(j)),
    ),
  ];

  Future<SyncOutcome> run() async {
    final since = await _db.readValue(lastServerTimeKey);
    final pending = <SyncEntity, List<({String id, int updatedAt, Map<String, dynamic> json})>>{};
    for (final t in _tables) {
      pending[t.entity] = await t.pending();
    }

    final t0 = _clock.deviceNow();
    final response = await _api.sync({
      'since': since,
      'clients': [for (final r in pending[SyncEntity.client]!) r.json],
      'loans': [for (final r in pending[SyncEntity.loan]!) r.json],
      'payments': [for (final r in pending[SyncEntity.payment]!) r.json],
      'movements': [for (final r in pending[SyncEntity.movement]!) r.json],
    });
    final t1 = _clock.deviceNow();

    final rejected = SyncRejection.listFromJson(response['rejected']);
    final serverTime = response['serverTime'] as String;
    final offset = measureClockOffset(t0: t0, t1: t1, serverTime: parseIsoUtc(serverTime));
    if (offset != null) _clock.offset?.ms = offset;
    final remote = <SyncEntity, List<Map<String, dynamic>>>{
      SyncEntity.client: _records(response['clients']),
      SyncEntity.loan: _records(response['loans']),
      SyncEntity.payment: _records(response['payments']),
      SyncEntity.movement: _records(response['movements']),
    };

    var applied = 0;
    await _db.transaction(() async {
      for (final t in _tables) {
        final reasons = {for (final r in rejected.where((r) => r.entity == t.entity)) r.id: r.reason};
        final versions = await t.versions(_db);
        for (final sent in pending[t.entity]!) {
          final reason = reasons[sent.id];
          if (reason != null) {
            await t.markRejected(_db, sent.id, reason);
          } else if (shouldClearDirty(sentUpdatedAt: sent.updatedAt, current: versions[sent.id], rejected: false)) {
            await t.markClean(_db, sent.id, sent.updatedAt);
            versions[sent.id] = LocalVersion(updatedAt: sent.updatedAt, dirty: false);
          }
        }
        for (final json in remote[t.entity]!) {
          final id = json['id'] as String;
          final remoteUpdatedAt = parseIsoUtc(json['updatedAt'] as String).millisecondsSinceEpoch;
          if (shouldApplyRemote(versions[id], remoteUpdatedAt)) {
            await t.upsert(json);
            versions[id] = LocalVersion(updatedAt: remoteUpdatedAt, dirty: false);
            applied++;
          }
        }
      }
      await _db.writeValue(lastServerTimeKey, serverTime);
      if (offset != null) await _db.writeValue(clockOffsetKey, '$offset');
    });

    return SyncOutcome(
      sent: pending.values.fold(0, (sum, list) => sum + list.length),
      received: remote.values.fold(0, (sum, list) => sum + list.length),
      applied: applied,
      rejected: rejected,
      serverTime: parseIsoUtc(serverTime),
    );
  }

  /// Local records the server rejected (they stay dirty and are re-sent on every sync).
  Future<List<SyncRejection>> rejectedRecords() async {
    final result = <SyncRejection>[];
    for (final t in _tables) {
      final rows = await _db
          .customSelect('SELECT id, sync_error FROM ${t.sqlName} WHERE sync_error IS NOT NULL', readsFrom: {t.table})
          .get();
      result.addAll(rows.map((r) => SyncRejection(entity: t.entity, id: r.read<String>('id'), reason: r.read<String>('sync_error'))));
    }
    return result;
  }

  /// Drops a rejected local change and pulls everything again so the server's version (if any) comes back.
  Future<void> discardRejected(SyncEntity entity, String id) async {
    final t = _tables.firstWhere((t) => t.entity == entity);
    await _db.transaction(() async {
      await _db.customUpdate('DELETE FROM ${t.sqlName} WHERE id = ? AND sync_error IS NOT NULL',
          variables: [Variable.withString(id)], updates: {t.table}, updateKind: UpdateKind.delete);
      await _db.writeValue(lastServerTimeKey, null);
    });
  }

  static List<Map<String, dynamic>> _records(Object? json) =>
      json is List ? [for (final item in json) Map<String, dynamic>.from(item as Map)] : const [];
}

class _TableSync<R> {
  _TableSync({
    required this.entity,
    required this.table,
    required this.sqlName,
    required this.dirtyRows,
    required this.toJson,
    required this.idOf,
    required this.updatedAtOf,
    required this.upsert,
  });

  final SyncEntity entity;
  final TableInfo<Table, dynamic> table;
  final String sqlName;
  final Future<List<R>> Function() dirtyRows;
  final Map<String, dynamic> Function(R row) toJson;
  final String Function(R row) idOf;
  final int Function(R row) updatedAtOf;
  final Future<void> Function(Map<String, dynamic> json) upsert;

  Future<List<({String id, int updatedAt, Map<String, dynamic> json})>> pending() async {
    final rows = await dirtyRows();
    return [for (final r in rows) (id: idOf(r), updatedAt: updatedAtOf(r), json: toJson(r))];
  }

  Future<Map<String, LocalVersion>> versions(AppDatabase db) async {
    final rows = await db.customSelect('SELECT id, updated_at, dirty FROM $sqlName', readsFrom: {table}).get();
    return {
      for (final r in rows)
        r.read<String>('id'): LocalVersion(updatedAt: r.read<int>('updated_at'), dirty: r.read<int>('dirty') == 1),
    };
  }

  Future<void> markClean(AppDatabase db, String id, int updatedAt) => db.customUpdate(
        'UPDATE $sqlName SET dirty = 0, sync_error = NULL WHERE id = ? AND updated_at = ?',
        variables: [Variable.withString(id), Variable.withInt(updatedAt)],
        updates: {table},
      );

  Future<void> markRejected(AppDatabase db, String id, String reason) => db.customUpdate(
        'UPDATE $sqlName SET sync_error = ? WHERE id = ?',
        variables: [Variable.withString(reason), Variable.withString(id)],
        updates: {table},
      );
}
