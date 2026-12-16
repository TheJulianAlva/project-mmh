import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';
import 'package:share_plus/share_plus.dart' show ShareResultStatus;
import 'package:sqflite/sqflite.dart' show Sqflite;

/// Crea respaldos cifrados y administra la clave de recuperación.
class BackupService {
  BackupService(this._env);

  final BackupEnvironment _env;

  bool get hasRecoveryKey => _env.backupPrefs.hasRecoveryKey;

  /// Registra la clave pública de [key]. Llamar solo cuando el usuario ya
  /// confirmó que guardó la clave: la semilla no se almacena.
  Future<void> saveRecoveryKey(RecoveryKey key) async {
    final publicKey = await key.publicKey();
    await _env.backupPrefs.saveRecoveryPublicKey(publicKey.bytes, _env.now());
  }

  /// Crea el respaldo en la carpeta temporal y devuelve el archivo `.klk`.
  /// El llamador lo comparte o lo borra; si lo comparte, el archivo se
  /// elimina al arrancar la app o al crear el siguiente (la app que lo recibe
  /// puede seguir leyéndolo cuando se cierra la hoja de compartir).
  Future<File> createBackup({
    required String password,
    required bool includeImages,
  }) async {
    final recoveryPub = _env.backupPrefs.recoveryPublicKey;
    if (recoveryPub == null) {
      throw StateError(
        'Configura la clave de recuperación antes de crear un respaldo.',
      );
    }
    final now = _env.now();
    deleteLeftovers(_env.tempDir);

    final work = await Directory(
      p.join(_env.tempDir.path, 'klinik_backup_${now.microsecondsSinceEpoch}'),
    ).create(recursive: true);
    try {
      // Copia de la base: se cierra la conexión un instante para que el
      // archivo quede consistente (VACUUM INTO exige SQLite 3.27+).
      final dbCopy = File(p.join(work.path, 'database.db'));
      final dbPath = await _env.dbHelper.path;
      await _env.dbHelper.close();
      await File(dbPath).copy(dbCopy.path);
      final counts = await _countRows(_env.dbHelper);

      final manifest = BackupManifest(
        formatVersion: BackupCrypto.formatVersion,
        appVersion: _env.appVersion,
        dbVersion: DatabaseHelper.schemaVersion,
        createdAt: now,
        includesImages: includeImages,
        counts: counts,
      );
      final entries = <ContainerEntry>[
        ContainerEntry.bytes(
          BackupLayout.manifest,
          utf8.encode(jsonEncode(manifest.toJson())),
        ),
        ContainerEntry.bytes(
          BackupLayout.prefs,
          utf8.encode(jsonEncode(_env.backupPrefs.exportPortable())),
        ),
        ContainerEntry.file(BackupLayout.database, dbCopy.path),
        if (includeImages) ..._imageEntries(),
      ];

      final containerPath = p.join(work.path, 'container.bin');
      final outputPath = p.join(_env.tempDir.path, _fileName(now));
      final kdf = _env.kdf;
      // El zip, el cifrado y Argon2id corren en un isolate para no congelar la
      // interfaz. Solo se capturan valores simples (rutas y bytes).
      await Isolate.run(() async {
        await BackupContainer.pack(containerPath, entries);
        await BackupCrypto.encryptFile(
          inputPath: containerPath,
          outputPath: outputPath,
          password: password,
          recoveryPublicKey: recoveryPub,
          kdf: kdf,
        );
      });

      return File(outputPath);
    } finally {
      if (work.existsSync()) work.deleteSync(recursive: true);
    }
  }

  /// Fotos de pacientes (`images/…`) y de notas (`nota_images/…`).
  List<ContainerEntry> _imageEntries() => [
    ..._entriesOf(_env.imagesDir, BackupLayout.imagesPrefix),
    ..._entriesOf(_env.notaImagesDir, BackupLayout.notaImagesPrefix),
  ];

  List<ContainerEntry> _entriesOf(Directory root, String prefix) {
    if (!root.existsSync()) return const [];
    return [
      for (final entity in root.listSync(recursive: true))
        if (entity is File)
          ContainerEntry.file(
            prefix +
                p.posix.joinAll(
                  p.split(p.relative(entity.path, from: root.path)),
                ),
            entity.path,
          ),
    ];
  }

  /// Registra el respaldo como hecho según lo que respondió la hoja de
  /// compartir. Un archivo que no salió del teléfono no cuenta como respaldo,
  /// así que si el usuario la cerró sin elegir destino no se registra nada.
  /// Si la plataforma no informa el resultado se asume que sí lo envió, para
  /// no dejar el aviso de Inicio activo para siempre.
  /// Devuelve si se registró.
  Future<bool> recordShare(ShareResultStatus status) async {
    if (status == ShareResultStatus.dismissed) return false;
    await _env.backupPrefs.markBackupDelivered(_env.now());
    return true;
  }

  /// Borra los `.klk` que hayan quedado en [tempDir]. El respaldo solo existe
  /// para entregarlo a la hoja de compartir; no es una copia que se conserve.
  static void deleteLeftovers(Directory tempDir) {
    if (!tempDir.existsSync()) return;
    for (final entity in tempDir.listSync()) {
      final name = p.basename(entity.path);
      if (entity is File &&
          name.startsWith('Klinik-respaldo-') &&
          name.endsWith('.klk')) {
        entity.deleteSync();
      }
    }
  }

  static String _fileName(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Klinik-respaldo-${d.year}-${two(d.month)}-${two(d.day)}.klk';
  }

  static Future<Map<String, int>> _countRows(DatabaseHelper helper) async {
    final db = await helper.database;
    final counts = <String, int>{};
    for (final table in const [
      'pacientes',
      'tratamientos',
      'sesiones',
      'notas',
    ]) {
      counts[table] =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM $table'),
          ) ??
          0;
    }
    return counts;
  }
}
