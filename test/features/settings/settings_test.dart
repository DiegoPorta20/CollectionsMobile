import 'package:collections/core/database/app_database.dart';
import 'package:collections/core/sync/sync_merge.dart';
import 'package:collections/features/clients/domain/client.dart';
import 'package:collections/features/loans/domain/portfolio.dart';
import 'package:collections/features/settings/data/kv_settings_repository.dart';
import 'package:collections/features/settings/domain/app_settings.dart';
import 'package:collections/features/settings/presentation/rejection_details.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../helpers.dart';

void main() {
  group('theme mode setting', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('defaults to Sistema and persists the choice', () async {
      final repo = KvSettingsRepository(db);
      final initial = await repo.load();
      expect(initial.themeMode, AppThemeMode.system);

      await repo.save(initial.copyWith(themeMode: AppThemeMode.dark));
      final reloaded = await KvSettingsRepository(db).load();
      expect(reloaded.themeMode, AppThemeMode.dark);
      expect(reloaded.serverUrl, initial.serverUrl);
      expect(await db.readValue('settings.themeMode'), 'dark');
    });

    test('unknown stored values fall back to Sistema', () {
      expect(AppThemeMode.fromStorage(null), AppThemeMode.system);
      expect(AppThemeMode.fromStorage('purple'), AppThemeMode.system);
      expect(AppThemeMode.fromStorage('light'), AppThemeMode.light);
      expect(AppThemeMode.values.map((m) => m.label), ['Sistema', 'Claro', 'Oscuro']);
    });
  });

  group('describeRejection', () {
    setUpAll(() => initializeDateFormatting('es'));

    final loan = makeLoan('l1', 100000, '2025-01-01', clientId: 'c1');
    final data = PortfolioData(
      clients: [Client(id: 'c1', fullName: 'Rosa Pérez', createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025))],
      loans: [loan],
      payments: [pay('l1', 27500, '2025-01-08', id: 'p1', syncError: 'Pago duplicado')],
      movements: [income(55000, '2025-01-10', id: 'm1', description: 'Yape Percy', syncError: 'x')],
    );

    test('a duplicate payment shows client, amount, date, the loan to open and a hint', () {
      final d = describeRejection(const SyncRejection(entity: SyncEntity.payment, id: 'p1', reason: 'Pago duplicado'), data);
      expect(d.title, 'Pago de S/ 275.00 · Rosa Pérez');
      expect(d.detail, 'Cobrado el 08/01/2025');
      expect(d.reason, 'Pago duplicado');
      expect(d.loanId, 'l1');
      expect(d.hint, isNotNull);
    });

    test('unknown records fall back to the entity name', () {
      final d = describeRejection(const SyncRejection(entity: SyncEntity.payment, id: 'gone', reason: 'x'), data);
      expect(d.title, 'Pago');
      expect(d.loanId, isNull);
      expect(describeRejection(const SyncRejection(entity: SyncEntity.client, id: 'c1', reason: 'x'), data).title,
          'Cliente · Rosa Pérez');
    });

    test('a rejected movement shows its type, amount, description and date', () {
      final d = describeRejection(const SyncRejection(entity: SyncEntity.movement, id: 'm1', reason: 'x'), data);
      expect(d.title, 'Ingreso de S/ 550.00 · Yape Percy');
      expect(d.detail, 'Del 10/01/2025');
      expect(d.loanId, isNull);
      expect(describeRejection(const SyncRejection(entity: SyncEntity.movement, id: 'gone', reason: 'x'), data).title,
          'Movimiento de cuentas');
    });
  });
}