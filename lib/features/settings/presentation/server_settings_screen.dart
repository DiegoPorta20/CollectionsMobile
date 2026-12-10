import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/providers.dart';
import '../../../core/network/dio_sync_api.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/app_settings.dart';

/// Advanced: API base URL (default per platform, see AppConfig.defaultServerUrl).
class ServerSettingsScreen extends ConsumerStatefulWidget {
  const ServerSettingsScreen({super.key});

  @override
  ConsumerState<ServerSettingsScreen> createState() => _ServerSettingsScreenState();
}

class _ServerSettingsScreenState extends ConsumerState<ServerSettingsScreen> {
  late final TextEditingController _url;
  final _form = GlobalKey<FormState>();
  String? _testResult;
  bool _testOk = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: ref.read(settingsProvider).serverUrl);
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _testResult = null;
    });
    try {
      // Any HTTP answer (even 401) proves the API is reachable.
      final dio = createDio(normalizeServerUrl(_url.text));
      final response = await dio.get<dynamic>('/auth/me', options: Options(validateStatus: (_) => true));
      _testOk = response.statusCode != null && response.statusCode! < 500;
      _testResult = _testOk ? 'Conexión correcta con el servidor.' : 'El servidor respondió con error ${response.statusCode}.';
    } on DioException {
      _testOk = false;
      _testResult = 'No se pudo conectar. Revisa la dirección y que el teléfono esté en la misma red.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final settings = ref.read(settingsProvider);
    await ref.read(settingsProvider.notifier).update(settings.copyWith(serverUrl: normalizeServerUrl(_url.text)));
    if (!mounted) return;
    showMessage(context, 'Dirección guardada');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Servidor')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Solo cámbiala si te lo indicaron. Emulador Android: http://10.0.2.2:3000/api. '
              'Teléfono en tu red: http://IP-de-tu-PC:3000/api.',
              style: TextStyle(color: context.palette.textSecondary),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Dirección del servidor', prefixIcon: Icon(Icons.dns_rounded)),
              validator: (v) => validateServerUrl(v ?? ''),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => setState(() => _url.text = AppConfig.defaultServerUrl()),
              child: const Text('Usar dirección por defecto'),
            ),
            if (_testResult != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_testResult!, style: TextStyle(color: _testOk ? context.palette.success : context.palette.danger)),
              ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _busy ? null : _test, child: const Text('Probar conexión')),
            const SizedBox(height: 12),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: _busy ? null : _save, child: const Text('Guardar')),
          ],
        ),
      ),
    );
  }
}
