import 'package:collections/core/database/app_database.dart';
import 'package:collections/core/database/row_mappers.dart';
import 'package:collections/core/sync/local_changes.dart';
import 'package:collections/core/sync/sync_dtos.dart';
import 'package:collections/core/sync/sync_engine.dart';
import 'package:collections/core/sync/sync_merge.dart';
import 'package:collections/features/clients/data/drift_clients_repository.dart';
import 'package:collections/features/clients/domain/client.dart';
import 'package:collections/features/finances/data/drift_movements_repository.dart';
import 'package:collections/features/finances/domain/movement.dart';
import 'package:collections/features/loans/data/drift_loans_repository.dart';
import 'package:collections/features/loans/domain/portfolio.dart';
import 'package:collections/features/payments/data/drift_payments_repository.dart';
import 'package:drift/drift.dart' show OrderingTerm, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

class FakeSyncApi implements SyncApi {
  FakeSyncApi(this.respond);

  Map<String, dynamic> Function(Map<String, dynamic> body) respond;
  final requests = <Map<String, dynamic>>[];
  Future<void> Function()? duringRequest;

  @override
  Future<Map<String, dynamic>> sync(Map<String, dynamic> body) async {
    requests.add(body);
    await duringRequest?.call();
    return respond(body);
  }
}

Map<String, dynamic> response({
  List<Map<String, dynamic>> clients = const [],
  List<Map<String, dynamic>> loans = const [],
  List<Map<String, dynamic>> payments = const [],
  List<Map<String, dynamic>> movements = const [],
  List<Map<String, dynamic>> rejected = const [],
  String serverTime = '2025-01-10T12:00:00.000Z',
}) =>
    {
      'serverTime': serverTime,
      'clients': clients,
      'loans': loans,
      'payments': payments,
      'movements': movements,
      'rejected': rejected,
    };

Map<String, dynamic> remoteMovement(String id, String type, num amount, String date, String description, String updatedAt,
        {String? deletedAt}) =>
    {
      'id': id,
      'type': type,
      'amount': amount,
      'date': date,
      'description': description,
      'createdAt': '2025-01-01T00:00:00.000Z',
      'updatedAt': updatedAt,
      'deletedAt': deletedAt,
    };

Movement localMovement(String id, MovementType type, int amount, String date, String description, DateTime updatedAt) =>
    Movement(id: id, type: type, amount: amount, date: date, description: description, createdAt: DateTime.utc(2025), updatedAt: updatedAt);

Map<String, dynamic> remoteClient(String id, String name, String updatedAt, {String? deletedAt}) => {
      'id': id,
      'fullName': name,
      'phone': '999 111 222',
      'documentId': null,
      'address': null,
      'notes': null,
      'createdAt': '2025-01-01T00:00:00.000Z',
      'updatedAt': updatedAt,
      'deletedAt': deletedAt,
    };

Client localClient(String id, String name, DateTime updatedAt) =>
    Client(id: id, fullName: name, createdAt: DateTime.utc(2025), updatedAt: updatedAt);

void main() {
  group('merge rules', () {
    test('remote applies when there is no local copy', () {
      expect(shouldApplyRemote(null, 1), isTrue);
    });

    test('a clean local record always takes the server version, even an older one (clamped clock)', () {
      const local = LocalVersion(updatedAt: 100, dirty: false);
      expect(shouldApplyRemote(local, 101), isTrue);
      expect(shouldApplyRemote(local, 100), isTrue);
      expect(shouldApplyRemote(local, 99), isTrue);
    });

    test('a dirty local record is only replaced by a strictly newer remote one', () {
      const local = LocalVersion(updatedAt: 100, dirty: true);
      expect(shouldApplyRemote(local, 99), isFalse);
      expect(shouldApplyRemote(local, 100), isFalse);
      expect(shouldApplyRemote(local, 101), isTrue);
    });

    test('dirty flag clears only for accepted records that did not change in flight', () {
      const same = LocalVersion(updatedAt: 100, dirty: true);
      const edited = LocalVersion(updatedAt: 150, dirty: true);
      expect(shouldClearDirty(sentUpdatedAt: 100, current: same, rejected: false), isTrue);
      expect(shouldClearDirty(sentUpdatedAt: 100, current: same, rejected: true), isFalse);
      expect(shouldClearDirty(sentUpdatedAt: 100, current: edited, rejected: false), isFalse);
    });
  });

  group('SyncEngine with a local database', () {
    late AppDatabase db;
    late DriftClientsRepository clients;
    late DriftLoansRepository loans;
    late LocalChanges changes;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      changes = LocalChanges();
      clients = DriftClientsRepository(db, changes);
      loans = DriftLoansRepository(db, changes);
    });

    tearDown(() async {
      await db.close();
      await changes.dispose();
    });

    Future<ClientRow> row(String id) => (db.select(db.clients)..where((t) => t.id.equals(id))).getSingle();

    test('pushes dirty records with the /sync JSON shape and clears them when accepted', () async {
      await clients.save(localClient('c1', 'Ana', DateTime.utc(2025, 1, 5, 10)));
      await loans.save(makeLoan('l1', 100000, '2025-01-01', clientId: 'c1'));
      final api = FakeSyncApi((_) => response());

      final outcome = await SyncEngine(db, api).run();

      final body = api.requests.single;
      expect(body['since'], isNull);
      expect(body['clients'], [
        {
          'id': 'c1',
          'createdAt': '2025-01-01T00:00:00.000Z',
          'updatedAt': '2025-01-05T10:00:00.000Z',
          'deletedAt': null,
          'fullName': 'Ana',
          'phone': null,
          'documentId': null,
          'address': null,
          'notes': null,
        }
      ]);
      final sentLoan = (body['loans'] as List).single as Map<String, dynamic>;
      expect(sentLoan['principal'], 1000);
      expect(sentLoan['interestAmount'], 100);
      expect(sentLoan['totalAmount'], 1100);
      expect(sentLoan['frequency'], 'WEEKLY');
      expect(sentLoan['firstDueDate'], '2025-01-08');
      expect(sentLoan['lateFeePerInstallment'], 0);
      expect(body['payments'], isEmpty);
      expect(body['movements'], isEmpty);
      expect(outcome.sent, 2);
      expect(await db.pendingCount(), 0);
      expect(await db.readValue(lastServerTimeKey), '2025-01-10T12:00:00.000Z');
    });

    test('sends since = last serverTime on the next sync', () async {
      final api = FakeSyncApi((_) => response());
      final engine = SyncEngine(db, api);
      await engine.run();
      await engine.run();
      expect(api.requests.last['since'], '2025-01-10T12:00:00.000Z');
    });

    test('rejected records stay dirty with the reason and are re-sent', () async {
      await clients.save(localClient('c1', 'Ana', DateTime.utc(2025, 1, 5)));
      final api = FakeSyncApi((_) => response(rejected: [
            {'entity': 'client', 'id': 'c1', 'reason': 'Datos inválidos'},
          ]));
      final engine = SyncEngine(db, api);

      final outcome = await engine.run();

      expect(outcome.rejected.single.reason, 'Datos inválidos');
      final r = await row('c1');
      expect(r.dirty, isTrue);
      expect(r.syncError, 'Datos inválidos');
      expect((await engine.rejectedRecords()).single.id, 'c1');

      api.respond = (_) => response();
      await engine.run();
      expect((api.requests.last['clients'] as List).single['id'], 'c1');
      final after = await row('c1');
      expect(after.dirty, isFalse);
      expect(after.syncError, isNull);
    });

    test('remote changes apply with last write wins; newer dirty local records are kept', () async {
      // Clean local copy, older than the server's.
      await db.into(db.clients).insert(clientToCompanion(localClient('old', 'Viejo', DateTime.utc(2025, 1, 1)), dirty: false));
      // Local edit newer than the server's version, still unsent.
      await clients.save(localClient('mine', 'Mi versión', DateTime.utc(2025, 1, 9)));
      final api = FakeSyncApi((body) => response(
            clients: [
              remoteClient('old', 'Nuevo', '2025-01-08T00:00:00.000Z'),
              remoteClient('mine', 'Servidor', '2025-01-08T00:00:00.000Z'),
              remoteClient('new', 'Llegó', '2025-01-08T00:00:00.000Z'),
            ],
            rejected: [
              {'entity': 'client', 'id': 'mine', 'reason': 'x'},
            ],
          ));

      await SyncEngine(db, api).run();

      expect((await row('old')).fullName, 'Nuevo');
      expect((await row('new')).fullName, 'Llegó');
      expect((await row('new')).phone, '999 111 222');
      final mine = await row('mine');
      expect(mine.fullName, 'Mi versión');
      expect(mine.dirty, isTrue);
    });

    test('a strictly newer remote version wins over a dirty local one', () async {
      await clients.save(localClient('c1', 'Local', DateTime.utc(2025, 1, 5)));
      final api = FakeSyncApi((_) => response(
            clients: [remoteClient('c1', 'Remoto', '2025-01-06T00:00:00.000Z')],
            rejected: [
              {'entity': 'client', 'id': 'c1', 'reason': 'x'},
            ],
          ));
      await SyncEngine(db, api).run();
      final r = await row('c1');
      expect(r.fullName, 'Remoto');
      expect(r.dirty, isFalse);
    });

    test('an edit made while the request is in flight stays dirty', () async {
      await clients.save(localClient('c1', 'Antes', DateTime.utc(2025, 1, 5)));
      final api = FakeSyncApi((_) => response());
      api.duringRequest = () => clients.save(localClient('c1', 'Durante', DateTime.utc(2025, 1, 5, 0, 0, 1)));

      await SyncEngine(db, api).run();

      final r = await row('c1');
      expect(r.fullName, 'Durante');
      expect(r.dirty, isTrue);
    });

    test('an accepted record takes the server copy whose future timestamp was clamped (older updatedAt)', () async {
      // Phone clock 1 day ahead: the server replaces updatedAt with its own time and returns the record.
      await clients.save(localClient('c1', 'Ana', DateTime.utc(2025, 1, 11, 12)));
      final api = FakeSyncApi((_) => response(clients: [remoteClient('c1', 'Ana', '2025-01-10T12:00:00.000Z')]));

      await SyncEngine(db, api).run();

      final r = await row('c1');
      expect(r.dirty, isFalse);
      expect(r.updatedAt, DateTime.utc(2025, 1, 10, 12).millisecondsSinceEpoch);
    });

    test('a clean local record is overwritten by an older server version; a dirty one is not', () async {
      await db.into(db.clients).insert(clientToCompanion(localClient('clean', 'Local', DateTime.utc(2025, 1, 9)), dirty: false));
      await clients.save(localClient('dirty', 'Local', DateTime.utc(2025, 1, 9)));
      final api = FakeSyncApi((_) => response(
            clients: [
              remoteClient('clean', 'Servidor', '2025-01-08T00:00:00.000Z'),
              remoteClient('dirty', 'Servidor', '2025-01-08T00:00:00.000Z'),
            ],
            rejected: [
              {'entity': 'client', 'id': 'dirty', 'reason': 'x'},
            ],
          ));

      await SyncEngine(db, api).run();

      expect((await row('clean')).fullName, 'Servidor');
      expect((await row('dirty')).fullName, 'Local');
      expect((await row('dirty')).dirty, isTrue);
    });

    test('a payment rejected as duplicate is kept but left out of the local ledger', () async {
      final loan = makeLoan('l1', 100000, '2025-01-01', clientId: 'c1');
      await db.into(db.loans).insert(loanToCompanion(loan, dirty: false));
      await db.into(db.payments).insert(paymentToCompanion(pay('l1', 55000, '2025-01-08', id: 'web'), dirty: false));
      await DriftPaymentsRepository(db, changes).save(pay('l1', 55000, '2025-01-08', id: 'phone'));
      final api = FakeSyncApi((_) => response(rejected: [
            {'entity': 'payment', 'id': 'phone', 'reason': 'Pago duplicado: lo pagado superaría el total del préstamo'},
          ]));

      await SyncEngine(db, api).run();

      final data = await DriftPortfolioRepository(db).load();
      expect(data.payments.map((p) => p.id), containsAll(['web', 'phone'])); // nothing deleted
      final ledger = Portfolio.build(data, '2025-01-10').loan('l1')!.ledger;
      expect(ledger.paidAmount, 55000);
      expect(ledger.balance, 55000);
      expect(ledger.payments.map((p) => p.payment.id), ['web']);
      expect(ledger.rejectedPayments.single.id, 'phone');
      expect(ledger.rejectedPayments.single.syncError, contains('duplicado'));
    });

    test('remote soft deletes are stored and hidden from the portfolio', () async {
      await db.into(db.clients).insert(clientToCompanion(localClient('c1', 'Ana', DateTime.utc(2025, 1, 1)), dirty: false));
      final api = FakeSyncApi((_) => response(clients: [
            remoteClient('c1', 'Ana', '2025-01-08T00:00:00.000Z', deletedAt: '2025-01-08T00:00:00.000Z'),
          ]));
      await SyncEngine(db, api).run();
      expect((await row('c1')).deletedAt, isNotNull);
      final data = await DriftPortfolioRepository(db).load();
      expect(data.clients, isEmpty);
      expect(data.deletedClients['c1'], 'Ana');
    });

    test('network failure keeps every local change', () async {
      await clients.save(localClient('c1', 'Ana', DateTime.utc(2025, 1, 5)));
      final api = FakeSyncApi((_) => throw Exception('offline'));
      await expectLater(SyncEngine(db, api).run(), throwsException);
      expect(await db.pendingCount(), 1);
      expect(await db.readValue(lastServerTimeKey), isNull);
    });

    test('discarding a rejected change deletes it locally and forces a full pull', () async {
      await clients.save(localClient('c1', 'Ana', DateTime.utc(2025, 1, 5)));
      final api = FakeSyncApi((_) => response(rejected: [
            {'entity': 'client', 'id': 'c1', 'reason': 'x'},
          ]));
      final engine = SyncEngine(db, api);
      await engine.run();
      await engine.discardRejected(SyncEntity.client, 'c1');
      expect(await db.pendingCount(), 0);
      expect(await db.readValue(lastServerTimeKey), isNull);
    });
    test('pushes dirty movements with the /sync shape and pulls the server ones', () async {
      final movements = DriftMovementsRepository(db, changes);
      await movements.save(localMovement('m1', MovementType.expense, 232850, '2025-01-31', 'Alquiler', DateTime.utc(2025, 1, 9)));
      final api = FakeSyncApi((_) => response(movements: [
            remoteMovement('web', 'INCOME', 550, '2025-01-10', 'Yape Percy', '2025-01-10T08:00:00.000Z'),
            remoteMovement('gone', 'EXPENSE', 12.5, '2025-01-05', 'Luz', '2025-01-10T08:00:00.000Z',
                deletedAt: '2025-01-10T08:00:00.000Z'),
          ]));

      final outcome = await SyncEngine(db, api).run();

      expect(api.requests.single['movements'], [
        {
          'id': 'm1',
          'createdAt': '2025-01-01T00:00:00.000Z',
          'updatedAt': '2025-01-09T00:00:00.000Z',
          'deletedAt': null,
          'type': 'EXPENSE',
          'amount': 2328.5,
          'date': '2025-01-31',
          'description': 'Alquiler',
        }
      ]);
      expect(outcome.sent, 1);
      expect(outcome.received, 2);
      expect(await db.pendingCount(), 0);

      final web = await movements.findById('web');
      expect([web!.type, web.amount, web.date, web.description, web.isDeleted], [MovementType.income, 55000, '2025-01-10', 'Yape Percy', false]);
      expect((await movements.findById('gone'))!.amount, 1250);
      final data = await DriftPortfolioRepository(db).load();
      expect(data.movements.map((m) => m.id), unorderedEquals(['m1', 'web'])); // deleted one hidden
    });

    test('a rejected movement stays dirty with the reason and can be discarded', () async {
      await DriftMovementsRepository(db, changes)
          .save(localMovement('m1', MovementType.income, 100, '2025-01-10', 'Yape', DateTime.utc(2025, 1, 9)));
      final api = FakeSyncApi((_) => response(rejected: [
            {'entity': 'movement', 'id': 'm1', 'reason': 'Datos inválidos'},
          ]));
      final engine = SyncEngine(db, api);

      await engine.run();

      final rejected = (await engine.rejectedRecords()).single;
      expect([rejected.entity, rejected.id, rejected.reason], [SyncEntity.movement, 'm1', 'Datos inválidos']);
      expect(await db.pendingCount(), 1);
      expect((await DriftPortfolioRepository(db).load()).movements.single.isRejected, isTrue);

      await engine.discardRejected(SyncEntity.movement, 'm1');
      expect(await db.pendingCount(), 0);
      expect(await db.readValue(lastServerTimeKey), isNull);
    });
  });

  test('lateFeePerInstallment travels as a decimal number; missing means 0', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final json = <String, dynamic>{
      'id': 'l1',
      'clientId': 'c1',
      'principal': 1000,
      'interestRate': 10,
      'frequency': 'DAILY',
      'installmentsCount': 30,
      'startDate': '2026-11-07',
      'firstDueDate': '2026-11-09',
      'interestAmount': 100,
      'totalAmount': 1100,
      'lateFeePerInstallment': 1.5,
      'notes': null,
      'createdAt': '2025-01-01T00:00:00.000Z',
      'updatedAt': '2025-01-01T00:00:00.000Z',
      'deletedAt': null,
    };
    await db.into(db.loans).insert(loanFromJson(json));
    await db.into(db.loans).insert(loanFromJson({...json, 'id': 'l2'}..remove('lateFeePerInstallment')));
    final rows = await (db.select(db.loans)..orderBy([(t) => OrderingTerm(expression: t.id)])).get();
    expect(rows.map((r) => r.lateFeePerInstallment), [150, 0]);
    expect(loanFromRow(rows.first).frequency.apiValue, 'DAILY');
    expect(loanRowToJson(rows.first)['lateFeePerInstallment'], 1.5);
  });

  test('upgrading from schema 2 adds lateFeePerInstallment = 0 and keeps the sync cursor', () async {
    final db = AppDatabase(NativeDatabase.memory(setup: (raw) {
      raw.execute('CREATE TABLE loans (id TEXT NOT NULL PRIMARY KEY, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, '
          'deleted_at INTEGER NULL, dirty INTEGER NOT NULL DEFAULT 0, sync_error TEXT NULL, client_id TEXT NOT NULL, '
          'principal INTEGER NOT NULL, interest_rate REAL NOT NULL, frequency TEXT NOT NULL, installments_count INTEGER NOT NULL, '
          'start_date TEXT NOT NULL, first_due_date TEXT NOT NULL, interest_amount INTEGER NOT NULL, total_amount INTEGER NOT NULL, '
          'notes TEXT NULL)');
      raw.execute('CREATE TABLE key_values ("key" TEXT NOT NULL PRIMARY KEY, value TEXT NULL)');
      raw.execute("INSERT INTO key_values (\"key\", value) VALUES ('lastServerTime', '2025-01-10T12:00:00.000Z')");
      raw.execute("INSERT INTO loans (id, created_at, updated_at, client_id, principal, interest_rate, frequency, installments_count, "
          "start_date, first_due_date, interest_amount, total_amount) VALUES ('l1', 1, 1, 'c1', 100000, 10, 'WEEKLY', 4, "
          "'2025-01-01', '2025-01-08', 10000, 110000)");
      raw.execute('PRAGMA user_version = 2');
    }));
    addTearDown(db.close);

    final row = await db.select(db.loans).getSingle();
    expect(row.lateFeePerInstallment, 0);
    expect(await db.readValue(lastServerTimeKey), '2025-01-10T12:00:00.000Z');
  });

  test('upgrading from schema 1 creates movements and forces a full pull', () async {
    final db = AppDatabase(NativeDatabase.memory(setup: (raw) {
      raw.execute('CREATE TABLE clients (id TEXT NOT NULL PRIMARY KEY, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, '
          'deleted_at INTEGER NULL, dirty INTEGER NOT NULL DEFAULT 0, sync_error TEXT NULL, full_name TEXT NOT NULL, '
          'phone TEXT NULL, document_id TEXT NULL, address TEXT NULL, notes TEXT NULL)');
      raw.execute('CREATE TABLE loans (id TEXT NOT NULL PRIMARY KEY, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, '
          'deleted_at INTEGER NULL, dirty INTEGER NOT NULL DEFAULT 0, sync_error TEXT NULL, client_id TEXT NOT NULL, '
          'principal INTEGER NOT NULL, interest_rate REAL NOT NULL, frequency TEXT NOT NULL, installments_count INTEGER NOT NULL, '
          'start_date TEXT NOT NULL, first_due_date TEXT NOT NULL, interest_amount INTEGER NOT NULL, total_amount INTEGER NOT NULL, '
          'notes TEXT NULL)');
      raw.execute('CREATE TABLE payments (id TEXT NOT NULL PRIMARY KEY, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, '
          'deleted_at INTEGER NULL, dirty INTEGER NOT NULL DEFAULT 0, sync_error TEXT NULL, loan_id TEXT NOT NULL, '
          'amount INTEGER NOT NULL, late_fee INTEGER NOT NULL DEFAULT 0, paid_at TEXT NOT NULL, note TEXT NULL)');
      raw.execute('CREATE TABLE key_values ("key" TEXT NOT NULL PRIMARY KEY, value TEXT NULL)');
      raw.execute("INSERT INTO key_values (\"key\", value) VALUES ('lastServerTime', '2025-01-10T12:00:00.000Z')");
      raw.execute("INSERT INTO clients (id, created_at, updated_at, dirty, full_name) VALUES ('c1', 1, 1, 1, 'Ana')");
      raw.execute('PRAGMA user_version = 1');
    }));
    addTearDown(db.close);

    expect(await db.readValue(lastServerTimeKey), isNull);
    expect(await db.pendingCount(), 1); // the unsent client survives
    final index = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index' AND name = ?", variables: [Variable.withString('movements_date_idx')])
        .get();
    expect(index, hasLength(1));

    final api = FakeSyncApi((_) => response(movements: [
          remoteMovement('web', 'INCOME', 550, '2025-01-10', 'Yape Percy', '2025-01-10T08:00:00.000Z'),
        ]));
    await SyncEngine(db, api).run();
    expect(api.requests.single['since'], isNull);
    expect((await DriftPortfolioRepository(db).load()).movements.single.description, 'Yape Percy');
  });
}