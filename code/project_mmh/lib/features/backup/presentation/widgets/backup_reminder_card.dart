import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/domain/backup_reminder.dart';
import 'package:project_mmh/features/backup/presentation/providers/backup_providers.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

/// Aviso descartable en Inicio: "hace tiempo que no respaldas".
class BackupReminderCard extends ConsumerWidget {
  const BackupReminderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(backupStateProvider);
    final hasData =
        ref.watch(patientsProvider).valueOrNull?.isNotEmpty ?? false;
    final remind = shouldRemindBackup(
      now: DateTime.now(),
      lastBackupAt: state.lastBackupAt,
      dismissedAt: state.reminderDismissedAt,
      hasData: hasData,
    );
    if (!remind) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final last = lastBackupLabel(state.lastBackupAt, DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        tint: Theme.of(context).colorScheme.primary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Respalda tu información', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(
              state.lastBackupAt == null
                  ? 'Aún no has hecho un respaldo. Si pierdes el teléfono, '
                      'perderías tus expedientes.'
                  : 'Último respaldo: ${last.toLowerCase()}. Te recomendamos '
                      'respaldar de nuevo.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton.text(
                  label: 'Descartar',
                  onPressed:
                      () =>
                          ref
                              .read(backupStateProvider.notifier)
                              .dismissReminder(),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton.primary(
                  label: 'Respaldar',
                  onPressed: () => context.go('/settings/respaldo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
