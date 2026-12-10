# Cobranza · app móvil (Flutter)

App offline-first del sistema de cobranza. La base SQLite local (drift) es la fuente de verdad; `/sync`
envía y recibe cambios cuando hay internet. Reglas: `../docs/API.md`, `../docs/CALCULOS.md`, `../docs/DISENO.md`.

## Ejecutar

```powershell
flutter pub get
dart run build_runner build      # regenera lib/core/database/app_database.g.dart si cambian las tablas
flutter run                      # emulador Android: usa http://10.0.2.2:3000/api
```

Teléfono físico en la misma red:

1. El backend escucha en `0.0.0.0:3000`. Averigua la IP de la PC (`ipconfig`), p. ej. `192.168.1.50`.
2. Agrega esa IP en `android/app/src/main/res/xml/network_security_config.xml` (HTTP en claro solo se
   permite para los hosts listados) y abre el puerto 3000 en el firewall de Windows.
3. `flutter run --dart-define=API_URL=http://192.168.1.50:3000/api`, o cambia la dirección en
   Ingreso → "Configurar servidor" (también en Más → Ajustes → Avanzado).

## Pruebas

```powershell
flutter analyze
flutter test                                   # cálculos, panel/agenda, sync, widgets
# Ida y vuelta contra un backend real (crea y luego elimina datos de prueba):
$env:API_URL='http://localhost:3000/api'; $env:API_EMAIL='...'; $env:API_PASSWORD='...'
flutter test test_live/live_sync_test.dart
```

El símbolo de moneda está en `lib/core/config/app_config.dart`.
