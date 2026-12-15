import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_list_tile.dart';
import 'package:project_mmh/core/presentation/widgets/app_switch.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';

/// Fila de Ajustes para activar o desactivar el bloqueo al abrir la app.
class AppLockTile extends ConsumerWidget {
  const AppLockTile({super.key});

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await ref
        .read(appLockControllerProvider)
        .setEnabled(enabled);
    if (!outcome.passes) {
      messenger.showSnackBar(SnackBar(content: Text(outcome.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(appLockEnabledProvider);
    return AppListTile(
      icon: Icons.lock_outline,
      title: 'Bloquear al abrir',
      subtitle:
          'Pide tu huella, rostro o el código del teléfono al abrir la app. '
          'Si tu teléfono no tiene bloqueo de pantalla, no protege nada.',
      trailing: AppSwitch(
        value: enabled,
        onChanged: (value) => _toggle(context, ref, value),
      ),
    );
  }
}
