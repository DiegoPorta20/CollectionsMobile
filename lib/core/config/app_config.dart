/// App-wide constants. Change the currency symbol here only.
abstract final class AppConfig {
  static const currencySymbol = 'S/';

  static const productionServerUrl = 'https://tf-202019287-202017237-202019108-production.up.railway.app/api';

  static const _apiUrlOverride = String.fromEnvironment('API_URL');

  static String defaultServerUrl() => _apiUrlOverride.isNotEmpty ? _apiUrlOverride : productionServerUrl;

  static const syncDebounce = Duration(seconds: 3);
  static const periodicSync = Duration(minutes: 3);

  static const lockAfter = Duration(minutes: 2);
}

abstract final class CartillaConfig {
  static const businessName = 'Inversiones Credi Porta';
  static const analyst = 'MARITZA ÑAÑA ROJAS';
  static const analystPhone = '966047465';

  static const logoAsset = 'assets/images/logo-cartilla.png';
}
