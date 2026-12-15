import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';

/// Pantalla de bloqueo. Pide la autenticación al aparecer y, si no se logra,
/// deja un botón para reintentar. No ofrece otra salida.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  Future<void> _authenticate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final outcome = await ref
        .read(appAuthenticatorProvider)
        .authenticate('Desbloquea Klinik para ver tus datos');
    if (!mounted) return;
    if (outcome.passes) {
      // El gate retira esta pantalla; no se llama a setState después.
      ref.read(appLockedProvider.notifier).unlock();
      return;
    }
    setState(() {
      _busy = false;
      _message = outcome.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: AppOpacity.subtle),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline,
                    size: 40,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Klinik está bloqueada',
                  style: textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                if (_message != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _message!,
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                AppButton.primary(
                  label: 'Desbloquear',
                  icon: Icons.lock_open,
                  loading: _busy,
                  onPressed: _busy ? null : _authenticate,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
