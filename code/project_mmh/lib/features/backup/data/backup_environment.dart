import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dependencias compartidas por el respaldo y la restauración. Agruparlas
/// permite probar contra una base y carpetas temporales.
class BackupEnvironment {
  BackupEnvironment({
    required this.dbHelper,
    required SharedPreferences prefs,
    required this.documentsDir,
    required this.tempDir,
    required this.appVersion,
    this.kdf = KdfParams.production,
    DateTime Function()? clock,
  }) : backupPrefs = BackupPrefs(prefs),
       prefs = prefs,
       _clock = clock ?? DateTime.now;

  /// Carpeta de imágenes de pacientes dentro de documentos (la misma que usa
  /// `ImageService`).
  static const imagesFolder = 'patient_images';

  /// Carpeta de fotos de notas (la misma que usa `ImageService`).
  static const notaImagesFolder = 'nota_images';

  final DatabaseHelper dbHelper;
  final SharedPreferences prefs;
  final BackupPrefs backupPrefs;
  final Directory documentsDir;
  final Directory tempDir;
  final String appVersion;
  final KdfParams kdf;
  final DateTime Function() _clock;

  DateTime now() => _clock();

  Directory get imagesDir => Directory(p.join(documentsDir.path, imagesFolder));

  Directory get notaImagesDir =>
      Directory(p.join(documentsDir.path, notaImagesFolder));
}
