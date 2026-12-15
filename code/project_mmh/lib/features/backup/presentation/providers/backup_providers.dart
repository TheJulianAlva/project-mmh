import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:project_mmh/features/backup/data/backup_file_picker.dart';
import 'package:project_mmh/features/backup/data/backup_prefs.dart';
import 'package:project_mmh/features/backup/data/backup_service.dart';
import 'package:project_mmh/features/backup/data/restore_service.dart';
import 'package:project_mmh/features/core/presentation/providers/package_info_provider.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';

/// Estado visible del respaldo (fechas y si hay clave de recuperación).
class BackupState {
  const BackupState({
    this.lastBackupAt,
    this.recoveryConfiguredAt,
    this.reminderDismissedAt,
    this.hasRecoveryKey = false,
  });

  final DateTime? lastBackupAt;
  final DateTime? recoveryConfiguredAt;
  final DateTime? reminderDismissedAt;
  final bool hasRecoveryKey;
}

class BackupStateNotifier extends StateNotifier<BackupState> {
  BackupStateNotifier(this._store) : super(_read(_store));

  final BackupPrefs _store;

  static BackupState _read(BackupPrefs s) => BackupState(
    lastBackupAt: s.lastBackupAt,
    recoveryConfiguredAt: s.recoveryConfiguredAt,
    reminderDismissedAt: s.reminderDismissedAt,
    hasRecoveryKey: s.hasRecoveryKey,
  );

  /// Relee las preferencias (tras crear un respaldo o cambiar la clave).
  void refresh() => state = _read(_store);

  Future<void> dismissReminder([DateTime? now]) async {
    await _store.dismissReminder(now ?? DateTime.now());
    refresh();
  }
}

final backupStateProvider =
    StateNotifierProvider<BackupStateNotifier, BackupState>((ref) {
      return BackupStateNotifier(
        BackupPrefs(ref.watch(sharedPreferencesProvider)),
      );
    });

final backupEnvironmentProvider = FutureProvider<BackupEnvironment>((
  ref,
) async {
  final info = await ref.watch(packageInfoProvider.future);
  return BackupEnvironment(
    dbHelper: DatabaseHelper(),
    prefs: ref.watch(sharedPreferencesProvider),
    documentsDir: await getApplicationDocumentsDirectory(),
    tempDir: await getTemporaryDirectory(),
    appVersion: info.version,
  );
});

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  return BackupService(await ref.watch(backupEnvironmentProvider.future));
});

final restoreServiceProvider = FutureProvider<RestoreService>((ref) async {
  return RestoreService(await ref.watch(backupEnvironmentProvider.future));
});

final backupFilePickerProvider = Provider<BackupFilePicker>(
  (ref) => const BackupFilePicker(),
);
