import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:share_plus/share_plus.dart';

/// Muestra la clave de recuperación (una sola vez) y pide confirmar que se
/// guardó escribiendo su último grupo. Devuelve `true` solo si se confirmó.
Future<bool> showRecoveryKeySheet(
  BuildContext context,
  RecoveryKey recoveryKey,
) async {
  final result = await showAppSheet<bool>(
    context,
    title: 'Tu clave de recuperación',
    builder: (_) => _RecoveryKeyBody(recoveryKey: recoveryKey),
  );
  return result ?? false;
}

class _RecoveryKeyBody extends StatefulWidget {
  const _RecoveryKeyBody({required this.recoveryKey});

  final RecoveryKey recoveryKey;

  @override
  State<_RecoveryKeyBody> createState() => _RecoveryKeyBodyState();
}

class _RecoveryKeyBodyState extends State<_RecoveryKeyBody> {
  final _controller = TextEditingController();

  bool get _confirmed =>
      _controller.text.trim().toUpperCase() == widget.recoveryKey.lastGroup;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final key = widget.recoveryKey.display;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Con esta clave puedes abrir tus respaldos si olvidas la '
            'contraseña. Se muestra una sola vez: guárdala fuera del teléfono. '
            'Si pierdes la contraseña y esta clave, nadie podrá recuperar el '
            'respaldo.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            tint: Theme.of(context).colorScheme.primary,
            child: Center(
              child: SelectableText(key, style: textTheme.titleMedium),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppButton.secondary(
                  label: 'Copiar',
                  icon: Icons.copy,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: key));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Clave copiada')),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton.secondary(
                  label: 'Compartir',
                  icon: Icons.ios_share,
                  onPressed:
                      () => SharePlus.instance.share(
                        ShareParams(
                          text: 'Clave de recuperación de Klinik: $key',
                        ),
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _controller,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Escribe los últimos 4 caracteres para confirmar',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.primary(
            label: 'Ya la guardé',
            onPressed:
                _confirmed ? () => Navigator.of(context).pop(true) : null,
          ),
        ],
      ),
    );
  }
}
