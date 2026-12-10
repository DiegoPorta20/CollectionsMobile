import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/api_auth_repository.dart';
import '../../features/auth/data/secure_token_store.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/clients/data/drift_clients_repository.dart';
import '../../features/clients/domain/client_use_cases.dart';
import '../../features/clients/domain/clients_repository.dart';
import '../../features/finances/data/drift_movements_repository.dart';
import '../../features/finances/domain/movement_use_cases.dart';
import '../../features/finances/domain/movements_repository.dart';
import '../../features/loans/data/drift_loans_repository.dart';
import '../../features/loans/domain/loan_use_cases.dart';
import '../../features/loans/domain/loans_repository.dart';
import '../../features/loans/domain/portfolio.dart';
import '../../features/payments/data/drift_payments_repository.dart';
import '../../features/payments/domain/payment_use_cases.dart';
import '../../features/payments/domain/payments_repository.dart';
import '../../features/settings/data/kv_settings_repository.dart';
import '../../features/settings/data/local_device_auth.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../features/settings/domain/device_auth.dart';
import '../database/app_database.dart';
import '../network/auth_interceptor.dart';
import '../network/connectivity_service.dart';
import '../network/dio_sync_api.dart';
import '../sync/local_changes.dart';
import '../sync/sync_engine.dart';
import '../utils/clock.dart';
import '../utils/date_only.dart';

/// Composition root: wires data sources, repositories and use cases. Overridden in main() and tests.

final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError('databaseProvider must be overridden'));

/// Settings read before runApp (server URL and app lock) so the first frame already uses them.
final initialSettingsProvider = Provider<AppSettings>((ref) => throw UnimplementedError('initialSettingsProvider must be overridden'));

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final clockProvider = Provider<Clock>((ref) => Clock(offset: ref.watch(clockOffsetProvider)));

/// Server − device clock difference, loaded at startup (main) and updated by every sync.
final clockOffsetProvider = Provider<ClockOffset>((ref) => ClockOffset());
final idGeneratorProvider = Provider<IdGenerator>((ref) => const IdGenerator());

final localChangesProvider = Provider<LocalChanges>((ref) {
  final changes = LocalChanges();
  ref.onDispose(changes.dispose);
  return changes;
});

final connectivityProvider = Provider<ConnectivityService>((ref) => PlusConnectivityService());
final deviceAuthProvider = Provider<DeviceAuth>((ref) => LocalDeviceAuth());

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) => KvSettingsRepository(ref.watch(databaseProvider)));

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  Future<void> update(AppSettings settings) async {
    await ref.read(settingsRepositoryProvider).save(settings);
    state = settings;
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final serverUrlProvider = Provider<String>((ref) => ref.watch(settingsProvider.select((s) => s.serverUrl)));

/// Dio without auth, for login / refresh / logout.
final plainDioProvider = Provider<Dio>((ref) => createDio(ref.watch(serverUrlProvider)));

final Provider<ApiAuthRepository> authRepositoryProvider = Provider<ApiAuthRepository>((ref) {
  final repo = ApiAuthRepository(
    ref.watch(plainDioProvider),
    ref.watch(tokenStoreProvider),
    authorizedDio: () => ref.read(apiDioProvider),
  );
  ref.onDispose(repo.dispose);
  return repo;
});

final Provider<SessionTokens> sessionTokensProvider = Provider<SessionTokens>((ref) => ref.watch(authRepositoryProvider));

/// Dio with bearer token and automatic refresh on 401.
final Provider<Dio> apiDioProvider = Provider<Dio>((ref) {
  final dio = createDio(ref.watch(serverUrlProvider));
  dio.interceptors.add(AuthInterceptor(ref.watch(sessionTokensProvider), dio));
  return dio;
});

final syncApiProvider = Provider<SyncApi>((ref) => DioSyncApi(ref.watch(apiDioProvider)));

final syncEngineProvider = Provider<SyncEngine>(
    (ref) => SyncEngine(ref.watch(databaseProvider), ref.watch(syncApiProvider), clock: ref.watch(clockProvider)));

final clientsRepositoryProvider = Provider<ClientsRepository>(
    (ref) => DriftClientsRepository(ref.watch(databaseProvider), ref.watch(localChangesProvider)));
final loansRepositoryProvider =
    Provider<LoansRepository>((ref) => DriftLoansRepository(ref.watch(databaseProvider), ref.watch(localChangesProvider)));
final paymentsRepositoryProvider = Provider<PaymentsRepository>(
    (ref) => DriftPaymentsRepository(ref.watch(databaseProvider), ref.watch(localChangesProvider)));
final movementsRepositoryProvider = Provider<MovementsRepository>(
    (ref) => DriftMovementsRepository(ref.watch(databaseProvider), ref.watch(localChangesProvider)));
final portfolioRepositoryProvider = Provider<PortfolioRepository>((ref) => DriftPortfolioRepository(ref.watch(databaseProvider)));

final clientUseCasesProvider = Provider<ClientUseCases>((ref) => ClientUseCases(
      clients: ref.watch(clientsRepositoryProvider),
      portfolio: ref.watch(portfolioRepositoryProvider),
      clock: ref.watch(clockProvider),
      ids: ref.watch(idGeneratorProvider),
    ));

final loanUseCasesProvider = Provider<LoanUseCases>((ref) => LoanUseCases(
      loans: ref.watch(loansRepositoryProvider),
      clients: ref.watch(clientsRepositoryProvider),
      portfolio: ref.watch(portfolioRepositoryProvider),
      clock: ref.watch(clockProvider),
      ids: ref.watch(idGeneratorProvider),
    ));

final paymentUseCasesProvider = Provider<PaymentUseCases>((ref) => PaymentUseCases(
      payments: ref.watch(paymentsRepositoryProvider),
      portfolio: ref.watch(portfolioRepositoryProvider),
      clock: ref.watch(clockProvider),
      ids: ref.watch(idGeneratorProvider),
    ));

final movementUseCasesProvider = Provider<MovementUseCases>((ref) => MovementUseCases(
      movements: ref.watch(movementsRepositoryProvider),
      clock: ref.watch(clockProvider),
      ids: ref.watch(idGeneratorProvider),
    ));

/// The device's local date; re-evaluated every minute so screens roll over at midnight.
class TodayController extends Notifier<DateOnly> {
  Timer? _timer;

  @override
  DateOnly build() {
    final clock = ref.watch(clockProvider);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = clock.today();
      if (now != state) state = now;
    });
    ref.onDispose(() => _timer?.cancel());
    return clock.today();
  }
}

final todayProvider = NotifierProvider<TodayController, DateOnly>(TodayController.new);

final portfolioDataProvider = StreamProvider<PortfolioData>((ref) => ref.watch(portfolioRepositoryProvider).watch());

/// Ledgers of all loans computed locally (works offline).
final portfolioProvider = Provider<AsyncValue<Portfolio>>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(portfolioDataProvider).whenData((data) => Portfolio.build(data, today));
});

final pendingChangesProvider = StreamProvider<int>((ref) => ref.watch(databaseProvider).watchPendingCount());
