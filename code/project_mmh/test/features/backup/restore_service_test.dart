import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_service.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/data/restore_service.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/backup_env.dart';
import '../../helpers/legacy_schemas.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  const password = 'una-contraseña';

  late TestBackupEnv source; // teléfono viejo
  late TestBackupEnv target; // teléfono nuevo
  late RecoveryKey recovery;

  setUp(() async {
    source = await TestBackupEnv.create(
      initialPrefs: {'theme_mode': 'dark', 'reminder_hour': 9},
      clock: () => DateTime(2026, 12, 14, 10, 30),
    );
    target = await TestBackupEnv.create(
      initialPrefs: {'theme_mode': 'light'},
      clock: () => DateTime(2026, 12, 20, 8),
    );
    recovery = RecoveryKey.generate();
    await source.addPatient('EXP-001');
    await source.addPatient('EXP-002', nombre: 'Luis');
    source.addImage('EXP-001', 'a.jpg', [1, 2, 3]);
    source.addNotaImage(7, 'n.jpg', [7, 7]);

    final sourceService = BackupService(source.environment);
    await sourceService.saveRecoveryKey(recovery);

    await target.addPatient('VIEJO-1', nombre: 'Solo en el teléfono nuevo');
    target.addImage('VIEJO-1', 'local.jpg', [9, 9]);
    target.addNotaImage(1, 'vieja.jpg', [8, 8]);
  });

  tearDown(() async {
    await source.dispose();
    await target.dispose();
  });

  Future<File> backup({required bool includeImages}) => BackupService(
    source.environment,
  ).createBackup(password: password, includeImages: includeImages);

  RestoreService restorer({Future<void> Function()? afterSwap}) =>
      RestoreService(target.environment, debugAfterSwap: afterSwap);

  Future<void> restore(
    File file, {
    String? pw = password,
    RecoveryKey? key,
    RestoreService? service,
  }) async {
    final s = service ?? restorer();
    final prepared = await s.prepareRestore(
      backupFile: file,
      password: key == null ? pw : null,
      recoveryKey: key,
    );
    await s.commitRestore(prepared);
  }

  test(
    'restaurar un respaldo completo reemplaza datos, imágenes y preferencias',
    () async {
      final file = await backup(includeImages: true);

      await restore(file);

      expect(await target.patientIds(), ['EXP-001', 'EXP-002']);
      final img = File(
        p.join(target.documentsDir.path, 'patient_images', 'EXP-001', 'a.jpg'),
      );
      expect(img.readAsBytesSync(), [1, 2, 3]);
      expect(
        File(
          p.join(
            target.documentsDir.path,
            'patient_images',
            'VIEJO-1',
            'local.jpg',
          ),
        ).existsSync(),
        isFalse,
      );
      expect(target.prefs.getString('theme_mode'), 'dark');
      expect(target.prefs.getInt('reminder_hour'), 9);
    },
  );

  File notaImg(TestBackupEnv env, int id, String name) =>
      File(p.join(env.documentsDir.path, 'nota_images', '$id', name));

  test('restaurar devuelve las fotos de notas y quita las locales', () async {
    final file = await backup(includeImages: true);

    await restore(file);

    expect(notaImg(target, 7, 'n.jpg').readAsBytesSync(), [7, 7]);
    expect(notaImg(target, 1, 'vieja.jpg').existsSync(), isFalse);
  });

  test('un respaldo con imágenes pero sin nota_images (versión anterior) se '
      'restaura y deja vacía la carpeta de notas', () async {
    final file = await backup(includeImages: true);
    // Simula un respaldo anterior: sin la carpeta de fotos de notas.
    final s = restorer();
    final prepared = await s.prepareRestore(
      backupFile: file,
      password: password,
    );
    final extracted = Directory(
      p.join(prepared.workDir, 'extracted', 'nota_images'),
    );
    if (extracted.existsSync()) extracted.deleteSync(recursive: true);

    await s.commitRestore(prepared);

    expect(await target.patientIds(), ['EXP-001', 'EXP-002']);
    expect(
      Directory(p.join(target.documentsDir.path, 'nota_images')).existsSync(),
      isFalse,
    );
  });

  test('un respaldo ligero no toca las fotos de notas locales', () async {
    final file = await backup(includeImages: false);

    await restore(file);

    expect(notaImg(target, 1, 'vieja.jpg').readAsBytesSync(), [8, 8]);
  });

  test('restaurar con la clave de recuperación funciona', () async {
    final file = await backup(includeImages: false);
    await restore(file, key: recovery);
    expect(await target.patientIds(), ['EXP-001', 'EXP-002']);
  });

  test(
    'el teléfono nuevo adopta la clave pública y puede respaldar de nuevo',
    () async {
      final file = await backup(includeImages: false);
      await restore(file);

      expect(target.environment.backupPrefs.hasRecoveryKey, isTrue);
      final again = await BackupService(
        target.environment,
      ).createBackup(password: 'otra-contraseña', includeImages: false);
      // Se abre con la misma clave de recuperación original.
      final out = p.join(target.tempDir.path, 'dec.bin');
      await BackupCrypto.decryptFile(
        inputPath: again.path,
        outputPath: out,
        recoveryKey: recovery,
      );
      expect(File(out).existsSync(), isTrue);
    },
  );

  test('contraseña incorrecta: error y el teléfono queda intacto', () async {
    final file = await backup(includeImages: true);

    await expectLater(
      restorer().prepareRestore(backupFile: file, password: 'mala'),
      throwsA(isA<WrongCredentialsException>()),
    );

    expect(await target.patientIds(), ['VIEJO-1']);
    expect(target.prefs.getString('theme_mode'), 'light');
  });

  test('un respaldo ligero conserva las imágenes del teléfono', () async {
    final file = await backup(includeImages: false);

    await restore(file);

    expect(await target.patientIds(), ['EXP-001', 'EXP-002']);
    final local = File(
      p.join(
        target.documentsDir.path,
        'patient_images',
        'VIEJO-1',
        'local.jpg',
      ),
    );
    expect(local.readAsBytesSync(), [9, 9]);
  });

  test('un respaldo de una base más nueva se rechaza sin tocar nada', () async {
    // Marca la base de origen con una versión futura antes de respaldar.
    final db = await source.helper.database;
    await db.execute('PRAGMA user_version = 99');
    final file = await backup(includeImages: false);

    await expectLater(
      restorer().prepareRestore(backupFile: file, password: password),
      throwsA(isA<UnsupportedBackupException>()),
    );
    expect(await target.patientIds(), ['VIEJO-1']);
  });

  test(
    'prepareRestore devuelve el manifest para mostrar en la confirmación',
    () async {
      final file = await backup(includeImages: true);

      final prepared = await restorer().prepareRestore(
        backupFile: file,
        password: password,
      );

      expect(prepared.manifest.includesImages, isTrue);
      expect(prepared.manifest.counts['pacientes'], 2);
      expect(prepared.manifest.createdAt, DateTime(2026, 12, 14, 10, 30));
      await restorer().discardRestore(prepared);
      // Descartar no cambia nada.
      expect(await target.patientIds(), ['VIEJO-1']);
    },
  );

  test('discardRestore borra la carpeta de trabajo', () async {
    final file = await backup(includeImages: false);
    final s = restorer();
    final prepared = await s.prepareRestore(
      backupFile: file,
      password: password,
    );
    expect(Directory(prepared.workDir).existsSync(), isTrue);

    await s.discardRestore(prepared);

    expect(Directory(prepared.workDir).existsSync(), isFalse);
  });

  test('si algo falla después del reemplazo, se revierte todo', () async {
    final file = await backup(includeImages: true);
    final s = restorer(
      afterSwap: () async => throw StateError('fallo simulado'),
    );
    final prepared = await s.prepareRestore(
      backupFile: file,
      password: password,
    );

    await expectLater(
      s.commitRestore(prepared),
      throwsA(isA<BackupRestoreFailedException>()),
    );

    expect(await target.patientIds(), ['VIEJO-1']);
    final local = File(
      p.join(
        target.documentsDir.path,
        'patient_images',
        'VIEJO-1',
        'local.jpg',
      ),
    );
    expect(local.readAsBytesSync(), [9, 9]);
    expect(
      Directory(
        p.join(target.documentsDir.path, 'patient_images', 'EXP-001'),
      ).existsSync(),
      isFalse,
    );
    expect(target.prefs.getString('theme_mode'), 'light');
    // Las fotos de notas también vuelven a su estado anterior.
    expect(notaImg(target, 1, 'vieja.jpg').readAsBytesSync(), [8, 8]);
    expect(notaImg(target, 7, 'n.jpg').existsSync(), isFalse);
  });

  test('una restauración correcta deja una copia de lo anterior', () async {
    final file = await backup(includeImages: true);
    await restore(file);

    final safety = Directory(
      p.join(target.documentsDir.path, 'pre_restore_backup'),
    );
    expect(safety.existsSync(), isTrue);
    expect(
      File(
        p.join(safety.path, 'patient_images', 'VIEJO-1', 'local.jpg'),
      ).readAsBytesSync(),
      [9, 9],
    );
    expect(
      File(p.join(safety.path, 'odontologia_student.db')).existsSync(),
      isTrue,
    );
  });

  test(
    'un respaldo de una versión anterior (v1) se migra al restaurar',
    () async {
      // Arma a mano un respaldo cuya base es del esquema v1.
      final work = Directory.systemTemp.createTempSync('klinik_legacy_');
      addTearDown(() => work.deleteSync(recursive: true));
      final legacyDb = p.join(work.path, 'legacy.db');
      await createLegacyDb(legacyDb, 1, schemaV1);
      final manifest = BackupManifest(
        formatVersion: 1,
        appVersion: '1.0.0',
        dbVersion: 1,
        createdAt: DateTime(2026),
        includesImages: false,
        counts: const {'pacientes': 1},
      );
      final container = p.join(work.path, 'c.bin');
      await BackupContainer.pack(container, [
        ContainerEntry.bytes(
          BackupLayout.manifest,
          utf8.encode(jsonEncode(manifest.toJson())),
        ),
        ContainerEntry.bytes(BackupLayout.prefs, utf8.encode('{}')),
        ContainerEntry.file(BackupLayout.database, legacyDb),
      ]);
      final klk = File(p.join(work.path, 'legacy.klk'));
      await BackupCrypto.encryptFile(
        inputPath: container,
        outputPath: klk.path,
        password: password,
        recoveryPublicKey: (await recovery.publicKey()).bytes,
        kdf: KdfParams.fast,
      );

      await restore(klk);

      final db = await target.helper.database;
      expect(await db.getVersion(), 5);
      expect(await target.patientIds(), ['EXP-1']);
      expect(await db.query('notas'), isEmpty); // tabla creada por la migración
    },
  );
}
