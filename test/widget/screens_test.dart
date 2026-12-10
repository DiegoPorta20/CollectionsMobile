import 'package:collections/core/database/app_database.dart';
import 'package:collections/core/database/row_mappers.dart';
import 'package:collections/core/di/providers.dart';
import 'package:collections/core/network/connectivity_service.dart';
import 'package:collections/core/router/app_router.dart';
import 'package:collections/core/theme/app_theme.dart';
import 'package:collections/core/utils/clock.dart';
import 'package:collections/features/agenda/presentation/agenda_screen.dart';
import 'package:collections/features/auth/data/secure_token_store.dart';
import 'package:collections/features/auth/presentation/auth_controller.dart';
import 'package:collections/features/auth/presentation/login_screen.dart';
import 'package:collections/features/clients/domain/client.dart';
import 'package:collections/features/dashboard/presentation/dashboard_screen.dart';
import 'package:collections/features/finances/presentation/finances_screen.dart';
import 'package:collections/features/finances/presentation/month_account_screen.dart';
import 'package:collections/features/loans/presentation/loan_detail_screen.dart';
import 'package:collections/features/loans/presentation/new_loan_screen.dart';
import 'package:collections/features/settings/domain/app_settings.dart';
import 'package:collections/features/settings/presentation/sync_status_screen.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers.dart';

class FixedClock extends Clock {
  const FixedClock();
  @override
  DateTime now() => DateTime.utc(2025, 1, 22, 15);
  @override
  String today() => '2025-01-22';
}

class OfflineConnectivity implements ConnectivityService {
  @override
  Future<bool> isOnline() async => false;
  @override
  Stream<bool> get onlineChanges => const Stream.empty();
}

Widget harness(AppDatabase db, Widget child, {ThemeMode themeMode = ThemeMode.light}) => ProviderScope(
      overrides: _overrides(db),
      child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkAppTheme(),
        themeMode: themeMode,
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: child,
      ),
    );

/// The real router and shell, signed in.
class RouterHarness extends ConsumerWidget {
  const RouterHarness({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        theme: buildAppTheme(),
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: ref.watch(routerProvider),
      );
}

Widget routerHarness(AppDatabase db) =>
    ProviderScope(overrides: [..._overrides(db), initialSessionProvider.overrideWithValue(true)], child: const RouterHarness());

List<Override> _overrides(AppDatabase db) => [
        databaseProvider.overrideWithValue(db),
        initialSettingsProvider.overrideWithValue(const AppSettings(serverUrl: 'http://localhost:1/api', appLockEnabled: false)),
        tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
        clockProvider.overrideWithValue(const FixedClock()),
        connectivityProvider.overrideWithValue(OfflineConnectivity()),
      ];

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('es');
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() => db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true)));

  Future<void> tearDownTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }

  testWidgets('Cobrar: overdue first, "Cobrar" opens the sheet prefilled and saves offline', (tester) async {
    await db.into(db.clients).insert(clientToCompanion(
          Client(id: 'c1', fullName: 'Rosa Pérez', phone: '987654321', createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025)),
          dirty: false,
        ));
    await db.into(db.loans).insert(loanToCompanion(makeLoan('l1', 100000, '2025-01-01', clientId: 'c1'), dirty: false));
    await db.into(db.payments).insert(paymentToCompanion(pay('l1', 30000, '2025-01-08'), dirty: false));

    await tester.pumpWidget(harness(db, const AgendaScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Vencidas'), findsOneWidget);
    expect(find.text('Rosa Pérez'), findsNWidgets(2));
    expect(find.text('Cuota 2 de 4'), findsOneWidget);
    expect(find.text('hace 7 días'), findsOneWidget);
    expect(find.text('S/ 525.00'), findsOneWidget); // total: 250 overdue + 275 due today

    await tester.tap(find.widgetWithText(FilledButton, 'Cobrar').first);
    await tester.pumpAndSettle();

    expect(find.text('Registrar pago'), findsNWidgets(2)); // title + button
    final amountField = tester.widget<TextField>(find.widgetWithText(TextField, 'Monto'));
    expect(amountField.controller!.text, '250.00');
    expect(find.text('Cobrar mora'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Registrar pago')); // the sheet scrolls on short screens
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar pago'));
    await tester.pumpAndSettle();

    expect(find.text('Pago registrado'), findsOneWidget);
    expect(await db.pendingCount(), 1);
    final saved = await (db.select(db.payments)..where((t) => t.dirty.equals(true))).getSingle();
    expect(saved.amount, 25000);
    expect(saved.paidAt, '2025-01-22');
    expect(find.text('Cuota 2 de 4'), findsNothing);

    await tearDownTree(tester);
  });

  testWidgets('Cobrar: empty state explains what to do', (tester) async {
    await tester.pumpWidget(harness(db, const AgendaScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('No hay cuotas por cobrar hoy'), findsOneWidget);
    await tearDownTree(tester);
  });

  testWidgets('Nuevo préstamo shows a live preview', (tester) async {
    await db.into(db.clients).insert(clientToCompanion(
          Client(id: 'c1', fullName: 'Rosa Pérez', createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025)),
          dirty: false,
        ));
    await tester.pumpWidget(harness(db, const NewLoanScreen(clientId: 'c1')));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Capital'), '1000');
    await tester.pumpAndSettle();

    // Frequencies (Diario first) and the late fee per installment, 1.00 by default.
    expect(find.text('Diario'), findsOneWidget);
    expect(find.text('No se cobra los domingos'), findsNothing);
    expect(find.widgetWithText(TextFormField, 'Mora por cuota'), findsOneWidget);
    expect(find.text('1.00'), findsOneWidget);
    await tester.tap(find.text('Diario'));
    await tester.pumpAndSettle();
    expect(find.text('No se cobra los domingos'), findsOneWidget);
    await tester.tap(find.text('Semanal'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Vista previa'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('Vista previa'), findsOneWidget);
    expect(find.text('S/ 100.00'), findsOneWidget); // interest
    expect(find.text('S/ 1,100.00'), findsOneWidget); // total
    expect(find.text('S/ 275.00'), findsNWidgets(5)); // installment + 4 dates
    expect(find.text('mié 29 ene'), findsOneWidget);

    await tearDownTree(tester);
  });

  testWidgets('Detalle del préstamo shows and edits the late fee per installment', (tester) async {
    await db.into(db.clients).insert(clientToCompanion(
          Client(id: 'c1', fullName: 'Rosa Pérez', createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025)),
          dirty: false,
        ));
    await db.into(db.loans).insert(loanToCompanion(makeLoan('l1', 100000, '2025-01-01', clientId: 'c1'), dirty: false));
    await tester.pumpWidget(harness(db, const LoanDetailScreen(loanId: 'l1')));
    await tester.pumpAndSettle();

    final edit = find.byKey(const Key('editLateFee'));
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    expect(find.text('Mora por cuota'), findsOneWidget);
    expect(find.descendant(of: edit, matching: find.text('S/ 0.00')), findsOneWidget);

    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), '1.50');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.descendant(of: edit, matching: find.text('S/ 1.50')), findsOneWidget);
    final row = await db.select(db.loans).getSingle();
    expect(row.lateFeePerInstallment, 150);
    expect(row.dirty, isTrue);

    await tearDownTree(tester);
  });
  testWidgets('Ingreso validates the form before calling the server', (tester) async {
    await tester.pumpWidget(harness(db, const LoginScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ingresar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un correo válido'), findsOneWidget);
    expect(find.text('Escribe tu contraseña'), findsOneWidget);
    await tearDownTree(tester);
  });

  group('dark theme and rejected payments', () {
    const reason = 'Pago duplicado: lo pagado superaría el total del préstamo';

    Future<void> seed() async {
      await db.into(db.clients).insert(clientToCompanion(
            Client(id: 'c1', fullName: 'Rosa Pérez', phone: '987654321', createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025)),
            dirty: false,
          ));
      await db.into(db.loans).insert(loanToCompanion(makeLoan('l1', 100000, '2025-01-01', clientId: 'c1'), dirty: false));
      await db.into(db.payments).insert(paymentToCompanion(pay('l1', 30000, '2025-01-08', id: 'web'), dirty: false));
      await db.into(db.payments).insert(paymentToCompanion(pay('l1', 30000, '2025-01-08', id: 'phone'), dirty: true)
          .copyWith(syncError: const Value(reason)));
    }

    testWidgets('Detalle del préstamo in dark mode warns on the rejected payment and leaves it out of the balance',
        (tester) async {
      await seed();
      await tester.pumpWidget(harness(db, const LoanDetailScreen(loanId: 'l1'), themeMode: ThemeMode.dark));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(Theme.of(tester.element(find.byType(LoanDetailScreen))).brightness, Brightness.dark);
      expect(find.text('S/ 800.00'), findsOneWidget); // balance: 1,100 − 300 (the rejected 300 is not counted)
      await tester.scrollUntilVisible(find.textContaining('rechazado por el servidor'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Este pago fue rechazado por el servidor: $reason'), findsOneWidget);
      expect(find.text('Rechazado'), findsOneWidget);
      expect(find.text('Pagos (1)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tearDownTree(tester);
    });

    testWidgets('Inicio renders in dark mode without exceptions', (tester) async {
      await seed();
      await tester.pumpWidget(harness(db, const DashboardScreen(), themeMode: ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Ganancia'), findsWidgets);
      await tearDownTree(tester);
    });

    testWidgets('Sincronización lists the rejected payment with client, amount, date and actions', (tester) async {
      await seed();
      await tester.pumpWidget(harness(db, const SyncStatusScreen(), themeMode: ThemeMode.dark));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('1 cambio rechazado por el servidor'), findsOneWidget);
      expect(find.text('1 pago rechazado'), findsOneWidget); // indicator
      expect(find.text('Pago de S/ 300.00 · Rosa Pérez'), findsOneWidget);
      expect(find.text('Cobrado el 08/01/2025'), findsOneWidget);
      expect(find.text('Motivo: $reason'), findsOneWidget);
      expect(find.text('Abrir préstamo'), findsOneWidget);
      expect(find.text('Descartar'), findsOneWidget);

      await tearDownTree(tester);
    });
  });

  group('Cuentas and the simplified Inicio', () {
    // Today 2025-01-22. Loan 1000 (weekly x4) with 300 paid on 01-08: interest 27.27, overdue 250, balance 800.
    Future<void> seed() async {
      await db.into(db.clients).insert(clientToCompanion(
            Client(id: 'c1', fullName: 'Rosa Pérez', createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025)),
            dirty: false,
          ));
      await db.into(db.loans).insert(loanToCompanion(makeLoan('l1', 100000, '2025-01-01', clientId: 'c1'), dirty: false));
      await db.into(db.payments).insert(paymentToCompanion(pay('l1', 30000, '2025-01-08'), dirty: false));
      await db.into(db.movements).insert(movementToCompanion(income(55000, '2025-01-10', id: 'm1', description: 'Yape Percy'), dirty: false));
      await db.into(db.movements).insert(movementToCompanion(expense(232800, '2025-01-20', id: 'm2', description: 'Alquiler'), dirty: false));
      await db.into(db.movements).insert(movementToCompanion(expense(5000, '2024-12-31', id: 'm3', description: 'Luz'), dirty: false));
    }

    testWidgets('Inicio shows Ganancia, Inversión, Cobrado, Por cobrar and Queda; no Cartera', (tester) async {
      await seed();
      await tester.pumpWidget(harness(db, const DashboardScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Ganancia'), findsOneWidget);
      expect(find.text('S/ 27.27'), findsOneWidget);
      expect(find.text('Inversión'), findsOneWidget);
      expect(find.text('S/ 1,000.00'), findsOneWidget);
      expect(find.text('1 préstamo'), findsOneWidget);
      expect(find.text('Cobrado'), findsOneWidget);
      expect(find.text('S/ 300.00'), findsOneWidget);
      expect(find.text('Capital devuelto + ganancia'), findsOneWidget);
      expect(find.text('Por cobrar'), findsOneWidget);
      expect(find.text('S/ 800.00'), findsOneWidget);
      expect(find.text('Vencido S/ 250.00'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Queda en el periodo'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('-S/ 1,750.73'), findsOneWidget); // 27.27 + 550 − 2,328
      expect(find.text('Capital en la calle'), findsNothing);
      expect(find.text('Ganancia por cobrar'), findsNothing);
      expect(find.textContaining('Mora cobrada'), findsNothing);
      await tearDownTree(tester);
    });

    testWidgets('"Queda en el periodo" opens Cuentas; back returns to Inicio', (tester) async {
      await seed();
      await tester.pumpWidget(routerHarness(db));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Queda en el periodo'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Queda en el periodo'));
      await tester.pumpAndSettle();

      expect(find.byType(FinancesScreen), findsOneWidget);
      expect(find.text('QUEDA EN EL AÑO'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(FinancesScreen), findsNothing);
      expect(find.byType(DashboardScreen), findsOneWidget);
      await tearDownTree(tester);
    });

    testWidgets('Cuentas: year total and one card per month up to the current one', (tester) async {
      await seed();
      await tester.pumpWidget(harness(db, const FinancesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('2025'), findsOneWidget);
      expect(find.text('Enero'), findsOneWidget);
      expect(find.text('Febrero'), findsNothing);
      expect(find.text('-S/ 1,750.73'), findsNWidgets(2)); // year card + January
      expect(find.textContaining('Gastos S/ 2,328.00', findRichText: true), findsNWidgets(2));

      await tester.tap(find.byTooltip('Año anterior'));
      await tester.pumpAndSettle();
      expect(find.text('2024'), findsOneWidget);
      expect(find.text('Diciembre'), findsOneWidget);
      expect(find.text('-S/ 50.00'), findsNWidgets(2));
      // past years show the 12 months, most recent first
      await tester.scrollUntilVisible(find.text('Enero'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Enero'), findsOneWidget);
      await tearDownTree(tester);
    });

    testWidgets('Cuentas del mes: account summary, movements, add and delete offline', (tester) async {
      await seed();
      await tester.pumpWidget(harness(db, const MonthAccountScreen(month: '2025-01')));
      await tester.pumpAndSettle();

      expect(find.text('Enero 2025'), findsOneWidget);
      expect(find.text('S/ 577.27'), findsOneWidget); // total
      expect(find.text('-S/ 1,750.73'), findsOneWidget);
      expect(find.text('+S/ 550.00'), findsOneWidget);
      expect(find.text('\u2212S/ 2,328.00'), findsOneWidget);
      expect(find.text('Yape Percy'), findsOneWidget);
      expect(find.text('Luz'), findsNothing); // December

      await tester.tap(find.widgetWithText(FilledButton, 'Gasto'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo gasto'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Monto'), '45.5');
      await tester.enterText(find.widgetWithText(TextField, 'Descripción'), ' Agua ');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Gasto guardado'), findsOneWidget);
      final saved = await (db.select(db.movements)..where((t) => t.dirty.equals(true))).getSingle();
      expect([saved.type, saved.amount, saved.date, saved.description], ['EXPENSE', 4550, '2025-01-22', 'Agua']);
      expect(find.text('-S/ 1,796.23'), findsOneWidget);

      await tester.tap(find.text('Agua'));
      await tester.pumpAndSettle();
      expect(find.text('Editar movimiento'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(TextButton, 'Eliminar'));
      await tester.tap(find.widgetWithText(TextButton, 'Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('Eliminar movimiento'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();

      expect(find.text('Movimiento eliminado'), findsOneWidget);
      expect(find.text('Agua'), findsNothing);
      expect(find.text('-S/ 1,750.73'), findsOneWidget);
      expect((await (db.select(db.movements)..where((t) => t.id.equals(saved.id))).getSingle()).deletedAt, isNotNull);
      await tearDownTree(tester);
    });

    testWidgets('Cuentas del mes: empty month explains what to do; new movements default to the 1st', (tester) async {
      await tester.pumpWidget(harness(db, const MonthAccountScreen(month: '2024-05')));
      await tester.pumpAndSettle();
      expect(find.text('Mayo 2024'), findsOneWidget);
      expect(find.text('Sin movimientos en mayo. Agrega un ingreso o un gasto.'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Ingreso'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo ingreso'), findsOneWidget);
      expect(find.text('01/05/2024'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe un monto válido'), findsOneWidget);
      expect(find.text('Escribe una descripción'), findsOneWidget);
      expect(await db.pendingCount(), 0);
      await tearDownTree(tester);
    });
  });
}