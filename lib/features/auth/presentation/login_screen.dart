import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_email.text, _password.text);
    } on ApiException catch (e) {
      setState(() => _error = e.isOffline ? 'No hay conexión con el servidor. Revisa tu internet o la dirección del servidor.' : e.message);
    } catch (e) {
      setState(() => _error = 'No se pudo ingresar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expired = ref.watch(authControllerProvider).sessionExpired;
    final pending = ref.watch(pendingChangesProvider).value ?? 0;
    final theme = Theme.of(context);
    final p = context.palette;
    return Scaffold(
      body: Stack(
        children: [
          // Soft brand glow at the top; decorative only.
          Positioned(
            top: -160,
            left: -80,
            right: -80,
            child: IgnorePointer(
              child: Container(
                height: 420,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [p.primary.withValues(alpha: theme.brightness == Brightness.dark ? 0.22 : 0.14), p.background.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _form,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: BrandMark(size: 68)),
                          const SizedBox(height: 24),
                          Text('Cobranza', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
                          const SizedBox(height: 6),
                          Text(
                            'Tus préstamos y cobros, también sin internet.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textSecondary, fontSize: 15),
                          ),
                          const SizedBox(height: 32),
                          if (expired) ...[
                            const Callout(text: 'Tu sesión terminó. Ingresa de nuevo.', tone: ChipTone.warning),
                            const SizedBox(height: 16),
                          ],
                          if (pending > 0) ...[
                            Callout(
                              tone: ChipTone.primary,
                              icon: Icons.cloud_upload_rounded,
                              text: 'Tienes $pending ${pending == 1 ? 'cambio guardado' : 'cambios guardados'} en este teléfono. '
                                  'Se enviarán al ingresar.',
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(labelText: 'Correo', prefixIcon: Icon(Icons.mail_outline_rounded)),
                            validator: (v) => (v ?? '').trim().contains('@') ? null : 'Escribe un correo válido',
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Contraseña',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                                icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                            validator: (v) => (v ?? '').isEmpty ? 'Escribe tu contraseña' : null,
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Callout(text: _error!, tone: ChipTone.danger),
                          ],
                          const SizedBox(height: 24),
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: p.onPrimary))
                                : const Text('Ingresar'),
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(foregroundColor: p.textSecondary),
                              onPressed: () => context.push('/servidor'),
                              icon: const Icon(Icons.dns_rounded, size: 18),
                              label: const Text('Configurar servidor'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
