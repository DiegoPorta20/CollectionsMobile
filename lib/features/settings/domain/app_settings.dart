/// "Tema" in Ajustes. [system] follows the phone's light / dark setting.
enum AppThemeMode {
  system('Sistema'),
  light('Claro'),
  dark('Oscuro');

  const AppThemeMode(this.label);
  final String label;

  /// Stored value; unknown or missing values fall back to [system].
  static AppThemeMode fromStorage(String? value) =>
      AppThemeMode.values.firstWhere((m) => m.name == value, orElse: () => AppThemeMode.system);
}

class AppSettings {
  const AppSettings({required this.serverUrl, required this.appLockEnabled, this.themeMode = AppThemeMode.system});

  final String serverUrl;
  final bool appLockEnabled;
  final AppThemeMode themeMode;

  AppSettings copyWith({String? serverUrl, bool? appLockEnabled, AppThemeMode? themeMode}) => AppSettings(
        serverUrl: serverUrl ?? this.serverUrl,
        appLockEnabled: appLockEnabled ?? this.appLockEnabled,
        themeMode: themeMode ?? this.themeMode,
      );
}

abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// Returns an error message if [url] is not a usable API base URL, otherwise null.
String? validateServerUrl(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
    return 'Escribe una dirección como http://192.168.1.50:3000/api';
  }
  return null;
}

String normalizeServerUrl(String url) {
  var clean = url.trim();
  while (clean.endsWith('/')) {
    clean = clean.substring(0, clean.length - 1);
  }
  return clean;
}
