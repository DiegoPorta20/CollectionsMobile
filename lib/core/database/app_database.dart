import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Local SQLite database: the source of truth for every screen (offline first).
///
/// Tables mirror the `/sync` shapes. Money is stored in integer cents, calendar dates as `YYYY-MM-DD`
/// and timestamps as UTC milliseconds since epoch. `dirty` marks records changed locally and not yet
/// accepted by the server; `syncError` keeps the server's rejection reason.

mixin SyncColumns on Table {
  TextColumn get id => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();
  BoolColumn get dirty => boolean().withDefault(const Constant(false))();
  TextColumn get syncError => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ClientRow')
class Clients extends Table with SyncColumns {
  TextColumn get fullName => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get documentId => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get notes => text().nullable()();
}

@DataClassName('LoanRow')
class Loans extends Table with SyncColumns {
  TextColumn get clientId => text()();
  IntColumn get principal => integer()();
  RealColumn get interestRate => real()();
  TextColumn get frequency => text()();
  IntColumn get installmentsCount => integer()();
  TextColumn get startDate => text()();
  TextColumn get firstDueDate => text()();
  IntColumn get interestAmount => integer()();
  IntColumn get totalAmount => integer()();
  IntColumn get lateFeePerInstallment => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
}

@DataClassName('PaymentRow')
class Payments extends Table with SyncColumns {
  TextColumn get loanId => text()();
  IntColumn get amount => integer()();
  IntColumn get lateFee => integer().withDefault(const Constant(0))();
  TextColumn get paidAt => text()();
  TextColumn get note => text().nullable()();
}

/// Income / expense outside the lending business ("Cuentas"). [type] is 'INCOME' or 'EXPENSE'.
@DataClassName('MovementRow')
class Movements extends Table with SyncColumns {
  TextColumn get type => text()();
  IntColumn get amount => integer()();
  TextColumn get date => text()();
  TextColumn get description => text()();
}

@DataClassName('KeyValueRow')
class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Clients, Loans, Payments, Movements, KeyValues])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'cobranza'));

  /// 1: clients, loans, payments. 2: movements. 3: loans.lateFeePerInstallment.
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement('CREATE INDEX IF NOT EXISTS loans_client_idx ON loans (client_id)');
          await customStatement('CREATE INDEX IF NOT EXISTS payments_loan_idx ON payments (loan_id)');
          await _createMovementsIndex();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(movements);
            await _createMovementsIndex();
            // Pull everything again so movements created on the web before this version arrive.
            await writeValue('lastServerTime', null); // sync_engine.dart lastServerTimeKey
          }
          if (from < 3) await m.addColumn(loans, loans.lateFeePerInstallment);
        },
      );

  Future<void> _createMovementsIndex() =>
      customStatement('CREATE INDEX IF NOT EXISTS movements_date_idx ON movements (date)');

  Future<String?> readValue(String key) async {
    final row = await (select(keyValues)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeValue(String key, String? value) =>
      into(keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: key, value: Value(value)));

  /// Number of local changes not yet accepted by the server.
  Stream<int> watchPendingCount() {
    final query = customSelect(
      'SELECT (SELECT COUNT(*) FROM clients WHERE dirty = 1) + (SELECT COUNT(*) FROM loans WHERE dirty = 1) + '
      '(SELECT COUNT(*) FROM payments WHERE dirty = 1) + (SELECT COUNT(*) FROM movements WHERE dirty = 1) AS c',
      readsFrom: {clients, loans, payments, movements},
    );
    return query.watchSingle().map((row) => row.read<int>('c'));
  }

  Future<int> pendingCount() async {
    final row = await customSelect(
      'SELECT (SELECT COUNT(*) FROM clients WHERE dirty = 1) + (SELECT COUNT(*) FROM loans WHERE dirty = 1) + '
      '(SELECT COUNT(*) FROM payments WHERE dirty = 1) + (SELECT COUNT(*) FROM movements WHERE dirty = 1) AS c',
    ).getSingle();
    return row.read<int>('c');
  }
}
