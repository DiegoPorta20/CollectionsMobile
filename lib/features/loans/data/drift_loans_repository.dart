import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/row_mappers.dart';
import '../../../core/sync/local_changes.dart';
import '../domain/loan.dart';
import '../domain/loans_repository.dart';
import '../domain/portfolio.dart';

class DriftLoansRepository implements LoansRepository {
  DriftLoansRepository(this._db, this._changes);

  final AppDatabase _db;
  final LocalChanges _changes;

  @override
  Future<Loan?> findById(String id) async {
    final row = await (_db.select(_db.loans)..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : loanFromRow(row);
  }

  @override
  Future<void> save(Loan loan) async {
    await _db.into(_db.loans).insertOnConflictUpdate(loanToCompanion(loan, dirty: true));
    _changes.notify();
  }
}

class DriftPortfolioRepository implements PortfolioRepository {
  DriftPortfolioRepository(this._db);

  final AppDatabase _db;

  @override
  Future<PortfolioData> load() async {
    return _db.transaction(() async {
      final clients = await _db.select(_db.clients).get();
      final loans = await (_db.select(_db.loans)..where((t) => t.deletedAt.isNull())).get();
      final payments = await (_db.select(_db.payments)..where((t) => t.deletedAt.isNull())).get();
      final movements = await (_db.select(_db.movements)..where((t) => t.deletedAt.isNull())).get();
      final active = clients.where((c) => c.deletedAt == null).map(clientFromRow).toList();
      final deleted = {for (final c in clients.where((c) => c.deletedAt != null)) c.id: c.fullName};
      return PortfolioData(
        clients: active,
        loans: loans.map(loanFromRow).toList(),
        payments: payments.map(paymentFromRow).toList(),
        movements: movements.map(movementFromRow).toList(),
        deletedClients: deleted,
      );
    });
  }

  @override
  Stream<PortfolioData> watch() {
    final updates = _db.tableUpdates(TableUpdateQuery.onAllTables([_db.clients, _db.loans, _db.payments, _db.movements]));
    late final StreamController<PortfolioData> controller;
    StreamSubscription<void>? subscription;
    var loading = false;
    var again = false;

    Future<void> reload() async {
      if (loading) {
        again = true;
        return;
      }
      loading = true;
      try {
        do {
          again = false;
          final data = await load();
          if (!controller.isClosed) controller.add(data);
        } while (again);
      } catch (error, stack) {
        if (!controller.isClosed) controller.addError(error, stack);
      } finally {
        loading = false;
      }
    }

    controller = StreamController<PortfolioData>(
      onListen: () {
        reload();
        subscription = updates.listen((_) => reload());
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }
}
