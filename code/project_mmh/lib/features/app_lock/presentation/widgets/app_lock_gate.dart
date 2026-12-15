import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/screens/lock_screen.dart';

/// Muestra [LockScreen] en lugar de [child] mientras la app esté bloqueada.
/// Mientras tanto el contenido no se construye, así que no consulta datos.
/// Uso: `MaterialApp.router(builder: (_, child) => AppLockGate(child: child!))`.
class AppLockGate extends ConsumerWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(appLockedProvider) ? const LockScreen() : child;
  }
}
