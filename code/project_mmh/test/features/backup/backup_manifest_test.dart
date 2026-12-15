import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';

void main() {
  final manifest = BackupManifest(
    formatVersion: 1,
    appVersion: '1.2.1',
    dbVersion: 4,
    createdAt: DateTime(2026, 12, 14, 10, 30),
    includesImages: true,
    counts: const {'pacientes': 3, 'tratamientos': 5},
  );

  test('toJson y fromJson hacen ida y vuelta', () {
    final back = BackupManifest.fromJson(manifest.toJson());
    expect(back.formatVersion, 1);
    expect(back.appVersion, '1.2.1');
    expect(back.dbVersion, 4);
    expect(back.createdAt, DateTime(2026, 12, 14, 10, 30));
    expect(back.includesImages, isTrue);
    expect(back.counts, {'pacientes': 3, 'tratamientos': 5});
  });

  test('fromJson con campos faltantes lanza CorruptBackupException', () {
    expect(
      () => BackupManifest.fromJson({'formatVersion': 1}),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('isPortablePref solo acepta tema, periodo y recordatorios', () {
    expect(BackupLayout.isPortablePref('theme_mode'), isTrue);
    expect(BackupLayout.isPortablePref('last_viewed_period_id'), isTrue);
    expect(BackupLayout.isPortablePref('reminder_hour'), isTrue);
    expect(BackupLayout.isPortablePref('backup_recovery_pub'), isFalse);
    expect(BackupLayout.isPortablePref('cualquier_otra'), isFalse);
  });
}
