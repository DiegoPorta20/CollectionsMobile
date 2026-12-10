import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/di/providers.dart';
import 'core/sync/sync_engine.dart';
import 'features/auth/data/secure_token_store.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/settings/data/kv_settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'es';
  await initializeDateFormatting('es');

  final database = AppDatabase();
  final settings = await KvSettingsRepository(database).load();
  final clockOffset = await loadClockOffset(database);
  final tokenStore = SecureTokenStore();
  // A stored session opens the app with local data, even without internet.
  final hasSession = await tokenStore.read().then((t) => t != null).catchError((_) => false);

  runApp(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      initialSettingsProvider.overrideWithValue(settings),
      clockOffsetProvider.overrideWithValue(clockOffset),
      tokenStoreProvider.overrideWithValue(tokenStore),
      initialSessionProvider.overrideWithValue(hasSession),
    ],
    child: const CobranzaApp(),
  ));
}
