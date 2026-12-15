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
  /// El llamador lo comparte; se borra al crear el siguiente.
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
    _deleteOldBackups();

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

      await _env.backupPrefs.markBackupCreated(now);
      return File(outputPath);
    } finally {
      if (work.existsSync()) work.deleteSync(recursive: true);
    }
  }

  List<ContainerEntry> _imageEntries() {
    final root = _env.imagesDir;
    if (!root.existsSync()) return const [];
    return [
      for (final entity in root.listSync(recursive: true))
        if (entity is File)
          ContainerEntry.file(
            BackupLayout.imagesPrefix +
                p.posix.joinAll(
                  p.split(p.relative(entity.path, from: root.path)),
                ),
            entity.path,
          ),
    ];
  }

  void _deleteOldBackups() {
    for (final entity in _env.tempDir.listSync()) {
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
