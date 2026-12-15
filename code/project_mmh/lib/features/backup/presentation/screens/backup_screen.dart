import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_list_tile.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';
import 'package:project_mmh/core/presentation/widgets/restartable_provider_scope.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/data/restore_service.dart';
import 'package:project_mmh/features/backup/domain/backup_reminder.dart';
import 'package:project_mmh/features/backup/presentation/providers/backup_providers.dart';
import 'package:project_mmh/features/backup/presentation/widgets/create_backup_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/recovery_key_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/restore_credentials_sheet.dart';
import 'package:share_plus/share_plus.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  /// Ejecuta un flujo mostrando los errores de respaldo como mensajes.
  Future<void> _run(Future<void> Function() flow) async {
    try {
      await flow();
    } catch (e, st) {
      // Las BackupException ya traen un mensaje para el usuario; el resto se
      // registra y se muestra con el texto genérico.
      if (mounted) {
        showAppError(context, e, accion: 'completar la operación');
      } else {
        debugPrintStack(stackTrace: st, label: '$e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createBackup() => _run(() async {
    final request = await showCreateBackupSheet(context);
    if (request == null || !mounted) return;
    final service = await ref.read(backupServiceProvider.future);
    if (!mounted) return;
    if (!service.hasRecoveryKey) {
      final key = RecoveryKey.generate();
      final confirmed = await showRecoveryKeySheet(context, key);
      if (!confirmed || !mounted) return;
      await service.saveRecoveryKey(key);
      ref.read(backupStateProvider.notifier).refresh();
    }
    setState(() => _busy = true);
    final file = await service.createBackup(
      password: request.password,
      includeImages: request.includeImages,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    final share = await showAppConfirm(
      context,
      title: 'Respaldo creado',
      message:
          'Este respaldo solo te sirve si lo guardas fuera del teléfono. '
          'Envíalo a Drive, a tu correo o a un chat contigo mismo. '
          'Si cancelas, no se guarda ningún archivo.',
      confirmLabel: 'Compartir',
    );
    if (!share || !mounted) {
      // Nadie lo va a leer: no se deja ocupando espacio en el teléfono.
      if (file.existsSync()) await file.delete();
      return;
    }
    // Si se comparte, no se borra aquí: la app destino puede seguir leyéndolo
    // al cerrarse la hoja. Se limpia al arrancar o al crear otro respaldo.
    final result = await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: 'Respaldo de Klinik'),
    );
    await service.recordShare(result.status);
    ref.read(backupStateProvider.notifier).refresh();
  });

  Future<void> _regenerateKey() => _run(() async {
    final ok = await showAppConfirm(
      context,
      title: 'Generar una clave nueva',
      message:
          'Los respaldos que ya hiciste seguirán necesitando la clave '
          'anterior. La nueva solo aplica a los respaldos futuros.',
      confirmLabel: 'Generar',
    );
    if (!ok || !mounted) return;
    final key = RecoveryKey.generate();
    final confirmed = await showRecoveryKeySheet(context, key);
    if (!confirmed || !mounted) return;
    final service = await ref.read(backupServiceProvider.future);
    await service.saveRecoveryKey(key);
    ref.read(backupStateProvider.notifier).refresh();
    if (mounted) showAppSuccess(context, 'Clave de recuperación actualizada');
  });

  Future<void> _restore() => _run(() async {
    final path = await ref.read(backupFilePickerProvider).pickBackupFile();
    if (path == null || !mounted) return;
    final credentials = await showRestoreCredentialsSheet(context);
    if (credentials == null || !mounted) return;
    final service = await ref.read(restoreServiceProvider.future);

    setState(() => _busy = true);
    final PreparedRestore prepared = await service.prepareRestore(
      backupFile: File(path),
      password: credentials.password,
      recoveryKey: credentials.recoveryKey,
    );
    if (!mounted) {
      await service.discardRestore(prepared);
      return;
    }
    setState(() => _busy = false);

    final confirmed = await showAppConfirm(
      context,
      title: 'Restaurar respaldo',
      message: _confirmMessage(prepared),
      confirmLabel: 'Restaurar',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      await service.discardRestore(prepared);
      return;
    }

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    await service.commitRestore(prepared);
    if (!mounted) return;
    RestartableProviderScope.restart(context);
    router.go('/dashboard');
    showAppSuccessOn(messenger, 'Respaldo restaurado');
  });

  String _confirmMessage(PreparedRestore prepared) {
    final manifest = prepared.manifest;
    final date = DateFormat('d MMM y', 'es_ES').format(manifest.createdAt);
    final pacientes = manifest.counts['pacientes'] ?? 0;
    final buffer =
        StringBuffer()
          ..write('Esto reemplaza todos los datos de este teléfono por los ')
          ..write('del respaldo del $date ($pacientes pacientes). ')
          ..write('Se guardará una copia de lo actual por si algo sale mal.');
    if (!manifest.includesImages) {
      buffer.write(
        ' Este respaldo no incluye imágenes: las fotos que ya están en este '
        'teléfono se conservan.',
      );
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(backupStateProvider);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final configured = state.recoveryConfiguredAt;

    return AppScaffold(
      title: 'Datos y respaldo',
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  tint: scheme.primary,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Último respaldo', style: textTheme.bodySmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        lastBackupLabel(state.lastBackupAt, DateTime.now()),
                        style: textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton.primary(
                  label: 'Crear respaldo',
                  icon: Icons.backup_outlined,
                  loading: _busy,
                  onPressed: _busy ? null : _createBackup,
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton.secondary(
                  label: 'Restaurar desde archivo',
                  icon: Icons.restore,
                  onPressed: _busy ? null : _restore,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Reemplaza todo lo que hay en este teléfono.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xl),
                AppSettingsGroup(
                  header: 'Clave de recuperación',
                  children: [
                    AppListTile(
                      icon: Icons.key,
                      title:
                          configured == null
                              ? 'Sin configurar'
                              : 'Configurada el '
                                  '${DateFormat('d MMM y', 'es_ES').format(configured)}',
                      subtitle: 'Abre tus respaldos si olvidas la contraseña',
                    ),
                  ],
                ),
                if (state.hasRecoveryKey) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppButton.text(
                    label: 'Generar una nueva',
                    onPressed: _busy ? null : _regenerateKey,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
