import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart' show ShareResultStatus;
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_service.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';

import '../../helpers/backup_env.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestBackupEnv env;
  late BackupService service;
  late RecoveryKey recovery;

  setUp(() async {
    env = await TestBackupEnv.create(
      initialPrefs: {
        'theme_mode': 'dark',
        'reminder_hour': 9,
        'backup_last_at': '2020-01-01T00:00:00.000',
        'otra_pref': 'no-debe-viajar',
      },
      clock: () => DateTime(2026, 12, 14, 10, 30),
    );
    service = BackupService(env.environment);
    recovery = RecoveryKey.generate();
    await env.addPatient('EXP-001', nombre: 'Zacarías');
    env.addImage('EXP-001', 'a.jpg', [1, 2, 3, 4]);
    env.addNotaImage(7, 'n.jpg', [7, 7]);
  });

  tearDown(() => env.dispose());

  /// Descifra y desempaqueta un respaldo para inspeccionar su contenido.
  Future<Directory> open(
    File backup, {
    String password = 'una-contraseña',
  }) async {
    final container = p.join(env.tempDir.path, 'inspect.bin');
    await BackupCrypto.decryptFile(
      inputPath: backup.path,
      outputPath: container,
      password: password,
    );
    final out = Directory(p.join(env.tempDir.path, 'inspect'));
    await BackupContainer.unpack(container, out.path);
    return out;
  }

  test('sin clave de recuperación no se puede crear un respaldo', () async {
    expect(service.hasRecoveryKey, isFalse);
    await expectLater(
      service.createBackup(password: 'una-contraseña', includeImages: false),
      throwsStateError,
    );
  });

  test('saveRecoveryKey guarda la clave pública y la fecha', () async {
    await service.saveRecoveryKey(recovery);
    expect(service.hasRecoveryKey, isTrue);
    expect(env.environment.backupPrefs.recoveryPublicKey, hasLength(32));
    expect(
      env.environment.backupPrefs.recoveryConfiguredAt,
      DateTime(2026, 12, 14, 10, 30),
    );
  });

  group('createBackup', () {
    setUp(() => service.saveRecoveryKey(recovery));

    test('ligero: manifest, base y preferencias, sin imágenes', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      final out = await open(file);

      expect(p.basename(file.path), 'Klinik-respaldo-2026-12-14.klk');
      final manifest = BackupManifest.fromJson(
        _readJson(File(p.join(out.path, BackupLayout.manifest))),
      );
      expect(manifest.includesImages, isFalse);
      expect(manifest.appVersion, '1.2.1');
      expect(manifest.dbVersion, 5);
      expect(manifest.counts['pacientes'], 1);
      expect(
        File(p.join(out.path, BackupLayout.database)).existsSync(),
        isTrue,
      );
      expect(Directory(p.join(out.path, 'images')).existsSync(), isFalse);
    });

    test('completo: incluye las imágenes con su ruta relativa', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: true,
      );
      final out = await open(file);

      final manifest = BackupManifest.fromJson(
        _readJson(File(p.join(out.path, BackupLayout.manifest))),
      );
      expect(manifest.includesImages, isTrue);
      expect(
        File(p.join(out.path, 'images', 'EXP-001', 'a.jpg')).readAsBytesSync(),
        [1, 2, 3, 4],
      );
    });

    test('completo: incluye las fotos de notas en nota_images', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: true,
      );
      final out = await open(file);

      expect(
        File(p.join(out.path, 'nota_images', '7', 'n.jpg')).readAsBytesSync(),
        [7, 7],
      );
    });

    test('ligero: no incluye las fotos de notas', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      final out = await open(file);

      expect(Directory(p.join(out.path, 'nota_images')).existsSync(), isFalse);
    });

    test('las preferencias que viajan son solo las portables', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      final out = await open(file);

      final prefs = _readJson(File(p.join(out.path, BackupLayout.prefs)));
      expect(prefs, {'theme_mode': 'dark', 'reminder_hour': 9});
    });

    test(
      'la base respaldada contiene los datos y se abre con la clave de recuperación',
      () async {
        final file = await service.createBackup(
          password: 'una-contraseña',
          includeImages: false,
        );
        final container = p.join(env.tempDir.path, 'rec.bin');
        await BackupCrypto.decryptFile(
          inputPath: file.path,
          outputPath: container,
          recoveryKey: recovery,
        );
        final out = p.join(env.tempDir.path, 'rec');
        await BackupContainer.unpack(container, out);
        expect(
          File(p.join(out, BackupLayout.database)).lengthSync(),
          greaterThan(0),
        );
      },
    );

    test('el archivo no contiene datos en claro', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: true,
      );
      final text = String.fromCharCodes(file.readAsBytesSync());
      expect(text.contains('Zacar'), isFalse);
      expect(text.contains('EXP-001'), isFalse);
    });

    test(
      'crear el archivo no registra la fecha y no deja basura temporal',
      () async {
        await service.createBackup(
          password: 'una-contraseña',
          includeImages: false,
        );

        // Sigue la fecha sembrada: un archivo sin compartir no es un respaldo.
        expect(env.environment.backupPrefs.lastBackupAt, DateTime(2020));
        final leftovers = env.tempDir.listSync().where(
          (e) => p.basename(e.path).startsWith('klinik_backup_'),
        );
        expect(leftovers, isEmpty);
      },
    );

    test('la base sigue funcionando después de respaldar', () async {
      await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      expect(await env.patientIds(), ['EXP-001']);
    });

    test(
      'tras generar una clave nueva, el respaldo viejo se abre con la anterior',
      () async {
        final file = await service.createBackup(
          password: 'una-contraseña',
          includeImages: false,
        );
        await service.saveRecoveryKey(RecoveryKey.generate());

        final out = p.join(env.tempDir.path, 'old.bin');
        await BackupCrypto.decryptFile(
          inputPath: file.path,
          outputPath: out,
          recoveryKey: recovery,
        );
        expect(File(out).existsSync(), isTrue);
      },
    );

    test('al crear otro respaldo se borran los .klk anteriores', () async {
      final stale = File(
        p.join(env.tempDir.path, 'Klinik-respaldo-2026-01-01.klk'),
      )..writeAsStringSync('viejo');
      await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      expect(stale.existsSync(), isFalse);
    });
  });

  group('recordShare', () {
    for (final status in [
      ShareResultStatus.success,
      ShareResultStatus.unavailable,
    ]) {
      test('con $status registra la fecha del respaldo', () async {
        final recorded = await service.recordShare(status);

        expect(recorded, isTrue);
        expect(
          env.environment.backupPrefs.lastBackupAt,
          DateTime(2026, 12, 14, 10, 30),
        );
      });
    }

    test('si se cierra la hoja sin elegir, no cambia la fecha', () async {
      final recorded = await service.recordShare(ShareResultStatus.dismissed);

      expect(recorded, isFalse);
      expect(env.environment.backupPrefs.lastBackupAt, DateTime(2020));
    });
  });

  group('deleteLeftovers', () {
    test('borra los .klk y deja los demás archivos', () {
      final klk = File(
        p.join(env.tempDir.path, 'Klinik-respaldo-2026-12-14.klk'),
      )..writeAsStringSync('respaldo');
      final other = File(p.join(env.tempDir.path, 'foto.jpg'))
        ..writeAsStringSync('no es un respaldo');

      BackupService.deleteLeftovers(env.tempDir);

      expect(klk.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
    });

    test('no falla si la carpeta no existe', () {
      expect(
        () => BackupService.deleteLeftovers(
          Directory(p.join(env.tempDir.path, 'no-existe')),
        ),
        returnsNormally,
      );
    });
  });
}

Map<String, dynamic> _readJson(File file) {
  return (jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>();
}
