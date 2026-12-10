// Visual check of the main screens with the real fonts, at 390×844 logical px (DPR 3), light and dark.
// Writes PNGs to ../docs/screenshots/mobile/. Not part of the normal run:
//
//   flutter test test/screenshots --dart-define=SCREENSHOTS=true
@Tags(['screenshots'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:collections/core/database/app_database.dart';
import 'package:collections/core/database/row_mappers.dart';
import 'package:collections/core/di/providers.dart';
import 'package:collections/core/network/connectivity_service.dart';
import 'package:collections/core/router/app_router.dart';
import 'package:collections/core/sync/sync_controller.dart';
import 'package:collections/core/theme/app_theme.dart';
import 'package:collections/core/utils/clock.dart';
import 'package:collections/features/auth/data/secure_token_store.dart';
import 'package:collections/features/auth/presentation/auth_controller.dart';
import 'package:collections/features/clients/domain/client.dart';
import 'package:collections/features/loans/domain/loan.dart';
import 'package:collections/features/loans/domain/loan_calculator.dart';
import 'package:collections/features/settings/domain/app_settings.dart';
import 'package:collections/features/settings/domain/device_auth.dart';
import 'package:collections/features/settings/presentation/lock_screen.dart';
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
final _outDir = Directory('${Directory.current.parent.path}/docs/screenshots/mobile');
final _shotKey = GlobalKey();

/// Wednesday 22 Jan 2025, 10:00 in Lima.
class _ShotClock extends Clock {
  const _ShotClock();
  @override
  DateTime now() => DateTime.utc(2025, 1, 22, 15);
  @override
  String today() => '2025-01-22';
}

class _Online implements ConnectivityService {
  @override
  Future<bool> isOnline() async => true;
  @override
  Stream<bool> get onlineChanges => const Stream.empty();
}

/// Synced, online, no pending changes (no timers, no network).
class _SyncedController extends SyncController {
  @override
  SyncState build() => SyncState(online: true, lastSyncedAt: DateTime(2025, 1, 22, 9, 41));
}

class _WaitingDeviceAuth implements DeviceAuth {
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<bool> authenticate(String reason) => Completer<bool>().future;
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      loader.addFont(File(path).readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
  }

  await load('Inter', ['assets/fonts/Inter-Regular.ttf', 'assets/fonts/Inter-Medium.ttf', 'assets/fonts/Inter-SemiBold.ttf']);
  await load('PlusJakartaSans', [
    'assets/fonts/PlusJakartaSans-SemiBold.ttf',
    'assets/fonts/PlusJakartaSans-Bold.ttf',
    'assets/fonts/PlusJakartaSans-ExtraBold.ttf',
  ]);
  await load('MaterialIcons', [_materialIconsPath()]);
}

/// MaterialIcons-Regular.otf in the Flutter SDK (found from FLUTTER_ROOT or the flutter_tester binary).
String _materialIconsPath() {
  const rel = 'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && File('$root/$rel').existsSync()) return '$root/$rel';
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    if (File('${dir.path}/$rel').existsSync()) return '${dir.path}/$rel';
    dir = dir.parent;
  }
  throw StateError('MaterialIcons-Regular.otf not found');
}

// ---------------------------------------------------------------------------------------------------
// Realistic data: a lender with 15 clients, a year of paid loans, overdue and current ones.

const _names = [
  'Rosa Pérez', 'Juan Quispe', 'María Huamán', 'Carlos Rojas', 'Lucía Flores', 'Pedro Castillo',
  'Ana Torres', 'Jorge Díaz', 'Elena Vargas', 'Luis Mendoza', 'Sofía Ramos', 'Miguel Chávez',
  'Carmen Ruiz', 'José Salazar', 'Patricia Gómez',
];

Future<void> _seed(AppDatabase db) async {
  final created = DateTime.utc(2024, 1, 10);
  for (final (i, name) in _names.indexed) {
    await db.into(db.clients).insert(clientToCompanion(
          Client(
            id: 'c$i',
            fullName: name,
            phone: i % 4 == 3 ? null : '9${(87654321 + i * 1111111) % 100000000}'.padRight(9, '0'),
            documentId: i.isEven ? '4${(1234567 + i * 98765) % 10000000}'.padLeft(8, '0') : null,
            address: i == 0 ? 'Jr. Las Begonias 245, Surquillo' : null,
            notes: i == 0 ? 'Cobrar en la tienda, por la tarde.' : null,
            createdAt: created,
            updatedAt: created,
          ),
          dirty: false,
        ));
  }

  var paymentSeq = 0;
  Future<void> loan(
    String id,
    int client,
    int principal,
    String start,
    Frequency frequency,
    int count, {
    String? paidUntil,
    int partialNext = 0,
    int lateFeeOnLast = 0,
  }) async {
    final calc = calculateLoan(LoanTerms(
      principal: principal,
      interestRate: 10,
      frequency: frequency,
      installmentsCount: count,
      startDate: start,
    ));
    final at = DateTime.parse('${start}T14:00:00Z');
    await db.into(db.loans).insert(loanToCompanion(
          Loan(
            id: id,
            clientId: 'c$client',
            principal: principal,
            interestRate: 10,
            frequency: frequency,
            installmentsCount: count,
            startDate: start,
            firstDueDate: calc.firstDueDate,
            interestAmount: calc.interestAmount,
            totalAmount: calc.totalAmount,
            createdAt: at,
            updatedAt: at,
          ),
          dirty: false,
        ));
    final paidInstallments = paidUntil == null ? const [] : calc.installments.where((i) => i.dueDate.compareTo(paidUntil) <= 0).toList();
    for (final (k, i) in paidInstallments.indexed) {
      final last = k == paidInstallments.length - 1;
      await db.into(db.payments).insert(paymentToCompanion(
            pay(id, i.amount, i.dueDate, id: 'p${paymentSeq++}', lateFee: last ? lateFeeOnLast : 0),
            dirty: false,
          ));
    }
    if (partialNext > 0 && paidInstallments.length < calc.installments.length) {
      final next = calc.installments[paidInstallments.length];
      await db.into(db.payments).insert(paymentToCompanion(pay(id, partialNext, next.dueDate, id: 'p${paymentSeq++}'), dirty: false));
    }
  }

  // A year of paid loans (chart history).
  const months = ['02', '03', '04', '05', '06', '07', '08', '09', '10', '11', '12'];
  for (final (m, month) in months.indexed) {
    final client = (m * 5 + 2) % _names.length;
    await loan('h$m', client, 50000 + (m % 4) * 25000 + m * 8000, '2024-$month-03', Frequency.weekly, 4, paidUntil: '2025-01-21');
    if (m.isEven) {
      await loan('g$m', (client + 3) % _names.length, 80000 + m * 6000, '2024-$month-12', Frequency.biweekly, 2,
          paidUntil: '2025-01-21', lateFeeOnLast: m == 8 ? 1500 : 0);
    }
  }

  // Current portfolio.
  await loan('l0', 0, 100000, '2025-01-01', Frequency.weekly, 4, paidUntil: '2025-01-08', partialNext: 2500); // overdue + today
  await loan('l1', 1, 150000, '2024-12-25', Frequency.weekly, 4, paidUntil: '2025-01-01'); // 2 overdue + today
  await loan('l2', 2, 200000, '2025-01-08', Frequency.biweekly, 4); // first due today
  await loan('l3', 3, 60000, '2025-01-15', Frequency.weekly, 4); // first due today
  await loan('l4', 4, 300000, '2024-12-22', Frequency.monthly, 3); // due today
  await loan('l5', 5, 80000, '2025-01-02', Frequency.weekly, 6, paidUntil: '2025-01-16'); // next this week
  await loan('l6', 6, 120000, '2025-01-04', Frequency.weekly, 4, paidUntil: '2025-01-18'); // next this week
  await loan('l7', 7, 250000, '2024-11-10', Frequency.monthly, 4, paidUntil: '2024-12-10'); // overdue 12 days
  await loan('l8', 8, 50000, '2024-12-20', Frequency.weekly, 4, paidUntil: '2025-01-17'); // paid
  await loan('l10', 10, 90000, '2025-01-08', Frequency.weekly, 4, paidUntil: '2025-01-15'); // due today
  await loan('l11', 11, 180000, '2024-12-11', Frequency.biweekly, 4, paidUntil: '2024-12-25', partialNext: 20000); // overdue partial
  await loan('l12', 12, 70000, '2025-01-14', Frequency.biweekly, 2); // later
  await loan('l13', 13, 110000, '2025-01-10', Frequency.monthly, 2); // later
  await loan('l14', 14, 40000, '2025-01-05', Frequency.weekly, 4, paidUntil: '2025-01-19'); // next this week
  await loan('l0b', 0, 60000, '2024-09-02', Frequency.weekly, 4, paidUntil: '2025-01-21'); // Rosa's old paid loan
}

// ---------------------------------------------------------------------------------------------------

List<Override> _overrides(AppDatabase db, {required bool session}) => [
      databaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(const AppSettings(serverUrl: 'http://localhost:1/api', appLockEnabled: false)),
      initialSessionProvider.overrideWithValue(session),
      tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
      clockProvider.overrideWithValue(const _ShotClock()),
      connectivityProvider.overrideWithValue(_Online()),
      syncControllerProvider.overrideWith(_SyncedController.new),
      deviceAuthProvider.overrideWithValue(_WaitingDeviceAuth()),
    ];

Widget _themed(ThemeMode mode, {Widget? home, RouterConfig<Object>? router}) {
  final app = router != null
      ? MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildDarkAppTheme(),
          themeMode: mode,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
        )
      : MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildDarkAppTheme(),
          themeMode: mode,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        );
  return RepaintBoundary(key: _shotKey, child: app);
}

class _RouterApp extends ConsumerWidget {
  const _RouterApp(this.mode);
  final ThemeMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _themed(mode, router: ref.watch(routerProvider));
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  await _settle(tester);
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('${_outDir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  expect(tester.takeException(), isNull, reason: name);
}

GoRouter _router(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(_RouterApp))).read(routerProvider);

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('es');
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    if (_enabled) {
      await _loadFonts();
      _outDir.createSync(recursive: true);
    }
  });

  setUp(() async {
    db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    await _seed(db);
  });

  tearDown(() => db.close());

  void prepareView(WidgetTester tester) {
    debugDisableShadows = false;
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 44 * 3, bottom: 20 * 3);
    tester.view.viewPadding = const FakeViewPadding(top: 44 * 3, bottom: 20 * 3);
    addTearDown(tester.view.reset);
  }

  for (final (mode, suffix) in [(ThemeMode.light, 'light'), (ThemeMode.dark, 'dark')]) {
    testWidgets('screens ($suffix)', (tester) async {
      prepareView(tester);

      // Login (no session).
      await tester.pumpWidget(ProviderScope(overrides: _overrides(db, session: false), child: _RouterApp(mode)));
      await _shot(tester, 'login_$suffix');
      await tester.pumpWidget(const SizedBox());

      // Lock screen.
      await tester.pumpWidget(ProviderScope(overrides: _overrides(db, session: true), child: _themed(mode, home: const LockScreen())));
      await _shot(tester, 'bloqueo_$suffix');
      await tester.pumpWidget(const SizedBox());

      // Signed in, through the real router and shell.
      await tester.pumpWidget(ProviderScope(overrides: _overrides(db, session: true), child: _RouterApp(mode)));
      await _settle(tester);
      final router = _router(tester);

      await _shot(tester, 'inicio_$suffix');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await _shot(tester, 'inicio_cartera_$suffix');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await _shot(tester, 'inicio_grafico_$suffix');

      router.go('/cobrar');
      await _shot(tester, 'cobrar_$suffix');

      await tester.tap(find.byTooltip('Crear'));
      await _shot(tester, 'crear_$suffix');
      await tester.tapAt(const Offset(195, 100));
      await _settle(tester);

      router.go('/clientes');
      await _shot(tester, 'clientes_$suffix');

      router.go('/clientes/c0');
      await _shot(tester, 'cliente_$suffix');

      router.go('/prestamos/l0');
      await _shot(tester, 'prestamo_$suffix');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await _shot(tester, 'prestamo_cronograma_$suffix');

      await tester.tap(find.text('Registrar pago').last);
      await _shot(tester, 'registrar_pago_$suffix');
      Navigator.of(tester.element(find.text('Cobrar mora'))).pop();
      await _settle(tester);

      router.go('/prestamos/nuevo?cliente=c2');
      await _settle(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Capital'), '1500');
      FocusManager.instance.primaryFocus?.unfocus();
      await _shot(tester, 'nuevo_prestamo_$suffix');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -520));
      await _shot(tester, 'nuevo_prestamo_vista_previa_$suffix');

      router.go('/mas');
      await _shot(tester, 'mas_$suffix');

      router.go('/mas/sincronizacion');
      await _shot(tester, 'sincronizacion_$suffix');

      router.go('/mas/ajustes');
      await _shot(tester, 'ajustes_$suffix');

      await tester.pumpWidget(const SizedBox());
      debugDisableShadows = true; // checked by the binding before tear-down
    }, skip: !_enabled);
  }
}
