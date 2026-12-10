// Round-trip check against a running backend. Not part of `flutter test` (lives outside test/).
//
//   $env:API_URL='http://localhost:3000/api'; $env:API_EMAIL='...'; $env:API_PASSWORD='...'
//   flutter test test_live/live_sync_test.dart
//
// Creates a client, a loan and a payment locally (offline math), syncs them, compares with the server's
// own calculation, pulls them into a second empty database, registers the same collection on both devices
// (the second one must come back in `rejected` as a duplicate), then soft-deletes everything and syncs again.
import 'dart:io';

import 'package:collections/core/database/app_database.dart';
import 'package:collections/core/network/auth_interceptor.dart';
import 'package:collections/core/network/dio_sync_api.dart';
import 'package:collections/core/sync/local_changes.dart';
import 'package:collections/core/sync/sync_engine.dart';
import 'package:collections/core/sync/sync_merge.dart';
import 'package:collections/core/utils/clock.dart';
import 'package:collections/core/utils/money.dart';
import 'package:collections/features/auth/data/api_auth_repository.dart';
import 'package:collections/features/auth/data/secure_token_store.dart';
import 'package:collections/features/auth/domain/auth_repository.dart';
import 'package:collections/features/clients/data/drift_clients_repository.dart';
import 'package:collections/features/clients/domain/client.dart';
import 'package:collections/features/clients/domain/client_use_cases.dart';
import 'package:collections/features/loans/data/drift_loans_repository.dart';
import 'package:collections/features/loans/domain/loan.dart';
import 'package:collections/features/loans/domain/loan_calculator.dart';
import 'package:collections/features/loans/domain/loan_use_cases.dart';
import 'package:collections/features/loans/domain/portfolio.dart';
import 'package:collections/features/payments/data/drift_payments_repository.dart';
import 'package:collections/features/payments/domain/payment_use_cases.dart';
import 'package:dio/dio.dart' show Options;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final url = Platform.environment['API_URL'] ?? 'http://localhost:3000/api';
  final email = Platform.environment['API_EMAIL'];
  final password = Platform.environment['API_PASSWORD'];

  test('login + /sync round trip against $url', () async {
    if (email == null || password == null) {
      markTestSkipped('API_EMAIL / API_PASSWORD not set');
      return;
    }
    final store = MemoryTokenStore();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final plain = createDio(url);
    final api = createDio(url);
    final auth = ApiAuthRepository(plain, store, authorizedDio: () => api);
    api.interceptors.add(AuthInterceptor(auth, api));
    await auth.login(email: email, password: password);

    final clockOffset = ClockOffset();
    final db = AppDatabase(NativeDatabase.memory());
    final changes = LocalChanges();
    final portfolio = DriftPortfolioRepository(db);
    final clientsRepo = DriftClientsRepository(db, changes);
    final clients = ClientUseCases(clients: clientsRepo, portfolio: portfolio);
    final loans = LoanUseCases(loans: DriftLoansRepository(db, changes), clients: clientsRepo, portfolio: portfolio);
    final payments = PaymentUseCases(payments: DriftPaymentsRepository(db, changes), portfolio: portfolio);
    final engine = SyncEngine(db, DioSyncApi(api), clock: Clock(offset: clockOffset));

    // First sync downloads whatever exists (since = null) and measures the clock offset.
    final initial = await engine.run();
    expect(initial.rejected, isEmpty);
    expect(clockOffset.ms.abs(), lessThan(5000), reason: 'backend runs on this machine: offset ${clockOffset.ms} ms');
    expect(await db.readValue(clockOffsetKey), '${clockOffset.ms}');

    final today = const Clock().today();
    final client = await clients.create(ClientInput(fullName: 'PRUEBA SYNC MÓVIL (borrar)', phone: '999000111'));
    final loan = await loans.create(NewLoanInput(
      clientId: client.id,
      terms: LoanTerms(principal: 33333, interestRate: 7.5, frequency: Frequency.weekly, installmentsCount: 3, startDate: today),
      notes: 'Creado por test_live',
    ));
    await payments.register(NewPaymentInput(loanId: loan.id, amount: 11736, lateFee: 150, paidAt: today, note: 'pago test'));
    expect(await db.pendingCount(), 3);

    final pushed = await engine.run();
    expect(pushed.rejected, isEmpty, reason: '${pushed.rejected.map((r) => '${r.entity} ${r.reason}')}');
    expect(await db.pendingCount(), 0);

    // The server's own ledger matches the local one.
    final local = Portfolio.build(await portfolio.load(), today).loan(loan.id)!;
    final remote = (await api.get<Map<String, dynamic>>('/loans/${loan.id}', queryParameters: {'today': today})).data!;
    expect(toCents(remote['interestAmount'] as num), local.loan.interestAmount);
    expect(toCents(remote['totalAmount'] as num), local.loan.totalAmount);
    expect(toCents(remote['balance'] as num), local.ledger.balance);
    expect(toCents(remote['interestPaid'] as num), local.ledger.interestPaid);
    expect(toCents(remote['lateFeesCollected'] as num), 150);
    expect(remote['firstDueDate'], local.loan.firstDueDate);

    // Expired access token: the interceptor refreshes once and retries.
    final tokens = await store.read();
    await store.save(TokenPair(accessToken: 'invalid', refreshToken: tokens!.refreshToken, expiresIn: 900));
    expect((await engine.run()).rejected, isEmpty);
    expect((await store.read())!.accessToken, isNot('invalid'));

    // A second device pulls the records.
    final db2 = AppDatabase(NativeDatabase.memory());
    final engine2 = SyncEngine(db2, DioSyncApi(api));
    await engine2.run();
    final pulled = await DriftPortfolioRepository(db2).load();
    expect(pulled.loans.where((l) => l.id == loan.id).single.totalAmount, local.loan.totalAmount);
    expect(pulled.payments.where((p) => p.loanId == loan.id).single.lateFee, 150);

    // The same collection registered on two devices (e.g. web and phone offline): the second one is rejected.
    final balance = local.ledger.balance;
    final payments2 = PaymentUseCases(payments: DriftPaymentsRepository(db2, LocalChanges()), portfolio: DriftPortfolioRepository(db2));
    await payments2.register(NewPaymentInput(loanId: loan.id, amount: balance, paidAt: today, note: 'pago test otro equipo'));
    expect((await engine2.run()).rejected, isEmpty);
    final duplicate = await payments.register(NewPaymentInput(loanId: loan.id, amount: balance, paidAt: today, note: 'pago test duplicado'));
    final rejectedRun = await engine.run();
    expect(rejectedRun.rejected.map((r) => (r.entity, r.id)), [(SyncEntity.payment, duplicate.id)]);
    expect(rejectedRun.rejected.single.reason, contains('duplicado'));
    // Kept locally, flagged, and not counted: local numbers match the server's.
    final afterReject = Portfolio.build(await portfolio.load(), today).loan(loan.id)!;
    expect(afterReject.ledger.rejectedPayments.single.id, duplicate.id);
    expect(afterReject.ledger.balance, 0);
    final serverLoan = (await api.get<Map<String, dynamic>>('/loans/${loan.id}', queryParameters: {'today': today})).data!;
    expect(toCents(serverLoan['balance'] as num), afterReject.ledger.balance);
    await engine.discardRejected(SyncEntity.payment, duplicate.id);
    expect((await engine.run()).rejected, isEmpty);
    expect(await db.pendingCount(), 0);

    // Clean up (soft deletes propagate through /sync).
    for (final p in (await portfolio.load()).payments.where((p) => p.loanId == loan.id)) {
      await payments.delete(p.id);
    }
    await loans.delete(loan.id);
    await clients.delete(client.id);
    final cleaned = await engine.run();
    expect(cleaned.rejected, isEmpty);
    final deleted = await api.get<dynamic>('/loans/${loan.id}', options: Options(validateStatus: (_) => true));
    expect(deleted.statusCode, 404);

    await auth.logout();
    await db.close();
    await db2.close();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
