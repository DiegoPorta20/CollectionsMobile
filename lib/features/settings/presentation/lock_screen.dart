import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_mark.dart';
import 'app_lock_controller.dart';

/// Covers the app until the user unlocks with biometrics / device PIN.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    final ok = await ref.read(appLockProvider.notifier).unlock();
    if (mounted && !ok) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.background,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            children: [
              const Spacer(flex: 2),
              const BrandMark(size: 72, icon: Icons.lock_rounded),
              const SizedBox(height: 24),
              Text('Cobranza bloqueada', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: context.reduceMotion ? Duration.zero : AppMotion.normal,
                child: Text(
                  _failed ? 'No se pudo verificar. Inténtalo de nuevo.' : 'Usa tu huella o el PIN del teléfono.',
                  key: ValueKey(_failed),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _failed ? p.danger : p.textSecondary, fontSize: 15),
                ),
              ),
              const Spacer(flex: 3),
              Semantics(
                button: true,
                label: 'Desbloquear con huella o PIN',
                excludeSemantics: true,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _unlock,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(color: p.primaryContainer, shape: BoxShape.circle),
                    child: Icon(Icons.fingerprint_rounded, size: 44, color: p.primary),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _unlock,
                child: const Text('Desbloquear'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
