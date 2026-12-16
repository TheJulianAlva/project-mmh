import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';
import 'package:sqflite/sqflite.dart' show openReadOnlyDatabase;

/// Un respaldo ya descifrado y validado, listo para aplicarse o descartarse.
class PreparedRestore {
  const PreparedRestore({
    required this.manifest,
    required this.workDir,
    required this.recoveryPublicKey,
  });

  final BackupManifest manifest;
  final String workDir;
  final List<int> recoveryPublicKey;
}

/// Restauración todo o nada: [prepareRestore] descifra y valida (no toca
/// nada), el usuario confirma y [commitRestore] reemplaza los datos con
/// reversión si algo falla.
class RestoreService {
  RestoreService(this._env, {@visibleForTesting this.debugAfterSwap});

  final BackupEnvironment _env;

  /// Solo tests: se ejecuta tras reemplazar los datos, para simular fallos.
  final Future<void> Function()? debugAfterSwap;

  static const _safetyFolder = 'pre_restore_backup';

  Future<PreparedRestore> prepareRestore({
    required File backupFile,
    String? password,
    RecoveryKey? recoveryKey,
  }) async {
    final work = await Directory(
      p.join(
        _env.tempDir.path,
        'klinik_restore_${_env.now().microsecondsSinceEpoch}',
      ),
    ).create(recursive: true);
    try {
      final containerPath = p.join(work.path, 'container.bin');
      final extracted = p.join(work.path, 'extracted');
      final input = backupFile.path;

      final recoveryPub = await Isolate.run(() async {
        final pub = await BackupCrypto.decryptFile(
          inputPath: input,
          outputPath: containerPath,
          password: password,
          recoveryKey: recoveryKey,
        );
        await BackupContainer.unpack(containerPath, extracted);
        return pub;
      });

      final manifest = BackupManifest.fromJson(
        _readJson(File(p.join(extracted, BackupLayout.manifest))),
      );
      final dbFile = File(p.join(extracted, BackupLayout.database));
      if (!dbFile.existsSync()) throw const CorruptBackupException();
      await _validateDatabase(dbFile.path);

      return PreparedRestore(
        manifest: manifest,
        workDir: work.path,
        recoveryPublicKey: recoveryPub,
      );
    } catch (_) {
      if (work.existsSync()) work.deleteSync(recursive: true);
      rethrow;
    }
  }

  Future<void> discardRestore(PreparedRestore prepared) async {
    final dir = Directory(prepared.workDir);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }

  Future<void> commitRestore(PreparedRestore prepared) async {
    final extracted = p.join(prepared.workDir, 'extracted');
    final newDb = File(p.join(extracted, BackupLayout.database));
    final includesImages = prepared.manifest.includesImages;
    final dbPath = await _env.dbHelper.path;
    // Fotos de pacientes y de notas: se reemplazan juntas con la base.
    final roots = [
      _ImageRoot(
        live: _env.imagesDir,
        incoming: Directory(p.join(extracted, 'images')),
        safety: Directory(
          p.join(
            _env.documentsDir.path,
            _safetyFolder,
            BackupEnvironment.imagesFolder,
          ),
        ),
      ),
      _ImageRoot(
        live: _env.notaImagesDir,
        incoming: Directory(p.join(extracted, 'nota_images')),
        safety: Directory(
          p.join(
            _env.documentsDir.path,
            _safetyFolder,
            BackupEnvironment.notaImagesFolder,
          ),
        ),
      ),
    ];

    // Copia de seguridad de lo actual (se conserva solo la más reciente).
    final safety = Directory(p.join(_env.documentsDir.path, _safetyFolder));
    if (safety.existsSync()) safety.deleteSync(recursive: true);
    await safety.create(recursive: true);
    final safetyDb = File(p.join(safety.path, 'odontologia_student.db'));
    final prefsBefore = _env.backupPrefs.exportPortable();
    final pubBefore = _env.backupPrefs.recoveryPublicKey;
    final configuredBefore = _env.backupPrefs.recoveryConfiguredAt;

    await _env.dbHelper.close();
    final hadDb = File(dbPath).existsSync();
    if (hadDb) await File(dbPath).copy(safetyDb.path);

    try {
      _deleteSidecars(dbPath);
      await newDb.copy(dbPath);

      if (includesImages) {
        for (final root in roots) {
          if (root.live.existsSync()) {
            await _moveDirectory(root.live, root.safety);
            root.movedAway = true;
          }
          if (root.incoming.existsSync()) {
            await _moveDirectory(root.incoming, root.live);
            root.movedIn = true;
          }
        }
      }

      // Abrir aplica las migraciones si el respaldo es de una versión menor.
      await _env.dbHelper.database;

      final prefsFile = File(p.join(extracted, BackupLayout.prefs));
      if (prefsFile.existsSync()) {
        await _env.backupPrefs.importPortable(_readJson(prefsFile));
      }
      await _env.backupPrefs.saveRecoveryPublicKey(
        prepared.recoveryPublicKey,
        configuredBefore ?? _env.now(),
      );

      await debugAfterSwap?.call();
    } catch (error) {
      await _rollback(
        dbPath: dbPath,
        hadDb: hadDb,
        safetyDb: safetyDb,
        roots: roots,
        prefsBefore: prefsBefore,
        pubBefore: pubBefore,
        configuredBefore: configuredBefore,
      );
      throw BackupRestoreFailedException(
        'No se pudo restaurar el respaldo. Tus datos no cambiaron. ($error)',
      );
    } finally {
      await discardRestore(prepared);
    }
  }

  Future<void> _rollback({
    required String dbPath,
    required bool hadDb,
    required File safetyDb,
    required List<_ImageRoot> roots,
    required Map<String, Object> prefsBefore,
    required List<int>? pubBefore,
    required DateTime? configuredBefore,
  }) async {
    await _env.dbHelper.close();
    _deleteSidecars(dbPath);
    if (File(dbPath).existsSync()) File(dbPath).deleteSync();
    if (hadDb) await safetyDb.copy(dbPath);
    for (final root in roots) {
      if (root.movedAway) {
        if (root.live.existsSync()) root.live.deleteSync(recursive: true);
        await _moveDirectory(root.safety, root.live);
      } else if (root.movedIn && root.live.existsSync()) {
        // No había fotos antes: se quitan las recién colocadas.
        root.live.deleteSync(recursive: true);
      }
    }
    await _env.backupPrefs.importPortable(prefsBefore);
    if (pubBefore != null) {
      await _env.backupPrefs.saveRecoveryPublicKey(
        pubBefore,
        configuredBefore ?? _env.now(),
      );
    }
  }

  /// Comprueba que el archivo es una base SQLite íntegra, con la tabla de
  /// pacientes y de una versión que esta app entiende.
  Future<void> _validateDatabase(String path) async {
    try {
      final db = await openReadOnlyDatabase(path);
      try {
        final version =
            (await db.rawQuery('PRAGMA user_version')).first.values.first
                as int;
        if (version > DatabaseHelper.schemaVersion) {
          throw const UnsupportedBackupException(
            'Este respaldo es de una versión más nueva de Klinik. '
            'Actualiza la app para restaurarlo.',
          );
        }
        final integrity = await db.rawQuery('PRAGMA integrity_check');
        if (integrity.first.values.first != 'ok') {
          throw const CorruptBackupException();
        }
        final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'pacientes'",
        );
        if (tables.isEmpty) throw const CorruptBackupException();
      } finally {
        await db.close();
      }
    } on BackupException {
      rethrow;
    } on Object {
      throw const CorruptBackupException();
    }
  }

  void _deleteSidecars(String dbPath) {
    for (final suffix in const ['-journal', '-wal', '-shm']) {
      final f = File('$dbPath$suffix');
      if (f.existsSync()) f.deleteSync();
    }
  }

  /// Mueve un directorio; si `rename` falla (otro volumen), copia y borra.
  Future<void> _moveDirectory(Directory from, Directory to) async {
    if (to.existsSync()) to.deleteSync(recursive: true);
    await to.parent.create(recursive: true);
    try {
      await from.rename(to.path);
    } on FileSystemException {
      await _copyDirectory(from, to);
      from.deleteSync(recursive: true);
    }
  }

  Future<void> _copyDirectory(Directory from, Directory to) async {
    await to.create(recursive: true);
    await for (final entity in from.list(recursive: true)) {
      final target = p.join(to.path, p.relative(entity.path, from: from.path));
      if (entity is Directory) {
        await Directory(target).create(recursive: true);
      } else if (entity is File) {
        await Directory(p.dirname(target)).create(recursive: true);
        await entity.copy(target);
      }
    }
  }

  Map<String, dynamic> _readJson(File file) {
    try {
      return (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, dynamic>();
    } on Object {
      throw const CorruptBackupException();
    }
  }
}

/// Una carpeta de fotos durante la restauración: la de ahora, la que llega del
/// respaldo y dónde se guarda la anterior por si hay que revertir.
class _ImageRoot {
  _ImageRoot({
    required this.live,
    required this.incoming,
    required this.safety,
  });

  final Directory live;
  final Directory incoming;
  final Directory safety;

  /// La carpeta de ahora se movió a [safety].
  bool movedAway = false;

  /// La carpeta del respaldo se colocó como la de ahora.
  bool movedIn = false;
}
