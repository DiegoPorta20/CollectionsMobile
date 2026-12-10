import 'package:collections/core/database/app_database.dart';
import 'package:collections/core/errors.dart';
import 'package:collections/core/sync/local_changes.dart';
import 'package:collections/core/utils/clock.dart';
import 'package:collections/features/finances/data/drift_movements_repository.dart';
import 'package:collections/features/finances/domain/movement.dart';
import 'package:collections/features/finances/domain/movement_use_cases.dart';
import 'package:collections/features/loans/data/drift_loans_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LocalChanges changes;
  late MovementUseCases useCases;
  var now = DateTime.utc(2025, 1, 10, 12);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    changes = LocalChanges();
    useCases = MovementUseCases(
      movements: DriftMovementsRepository(db, changes),
      clock: Clock(deviceNow: () => now),
    );
  });

  tearDown(() async {
    await db.close();
    await changes.dispose();
  });

  MovementInput input({MovementType type = MovementType.income, int amount = 55000, String date = '2025-01-10', String description = '  Yape Percy '}) =>
      MovementInput(type: type, amount: amount, date: date, description: description);

  test('create stores a trimmed, dirty movement and notifies the sync', () async {
    var notified = 0;
    final sub = changes.stream.listen((_) => notified++);
    final m = await useCases.create(input());
    await Future<void>.delayed(Duration.zero);

    final row = await (db.select(db.movements)..where((t) => t.id.equals(m.id))).getSingle();
    expect(row.description, 'Yape Percy');
    expect(row.type, 'INCOME');
    expect(row.amount, 55000);
    expect(row.dirty, isTrue);
    expect(row.createdAt, now.millisecondsSinceEpoch);
    expect(await db.pendingCount(), 1);
    expect(notified, 1);
    await sub.cancel();
  });

  test('update and soft delete; deleted movements leave the portfolio data', () async {
    final m = await useCases.create(input());
    now = now.add(const Duration(minutes: 1));
    final updated = await useCases.update(m.id, input(type: MovementType.expense, amount: 232800, description: 'Alquiler'));
    expect(updated.type, MovementType.expense);
    expect(updated.updatedAt, now);
    expect((await DriftPortfolioRepository(db).load()).movements.single.description, 'Alquiler');

    await useCases.delete(m.id);
    final row = await (db.select(db.movements)..where((t) => t.id.equals(m.id))).getSingle();
    expect(row.deletedAt, isNotNull);
    expect((await DriftPortfolioRepository(db).load()).movements, isEmpty);
    await expectLater(useCases.delete(m.id), throwsA(isA<DomainException>()));
  });

  test('rejects invalid amounts, dates and descriptions', () async {
    for (final bad in [
      input(amount: 0),
      input(amount: maxMovementAmount + 1),
      input(date: '2025-02-30'),
      input(description: '   '),
      input(description: 'x' * 151),
    ]) {
      await expectLater(useCases.create(bad), throwsA(isA<DomainException>()));
    }
    expect(await db.pendingCount(), 0);
  });
}
