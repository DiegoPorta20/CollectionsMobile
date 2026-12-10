import '../../../core/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../domain/app_settings.dart';

/// Settings stored in the local key-value table.
class KvSettingsRepository implements SettingsRepository {
  KvSettingsRepository(this._db);
  final AppDatabase _db;

  static const _serverUrl = 'settings.serverUrl';
  static const _appLock = 'settings.appLock';
  static const _themeMode = 'settings.themeMode';

  @override
  Future<AppSettings> load() async {
    final url = await _db.readValue(_serverUrl);
    final lock = await _db.readValue(_appLock);
    return AppSettings(
      serverUrl: url == null || url.isEmpty ? AppConfig.defaultServerUrl() : url,
      appLockEnabled: lock == 'true',
      themeMode: AppThemeMode.fromStorage(await _db.readValue(_themeMode)),
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _db.writeValue(_serverUrl, settings.serverUrl);
    await _db.writeValue(_appLock, '${settings.appLockEnabled}');
    await _db.writeValue(_themeMode, settings.themeMode.name);
  }
}
