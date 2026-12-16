import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

/// Nombres de entradas del contenedor y reglas de qué preferencias viajan.
class BackupLayout {
  BackupLayout._();

  static const manifest = 'manifest.json';
  static const prefs = 'prefs.json';
  static const database = 'database/odontologia_student.db';
  static const imagesPrefix = 'images/';
  static const notaImagesPrefix = 'nota_images/';

  /// Preferencias que se incluyen en el respaldo: tema, último periodo visto
  /// y ajustes de recordatorios. Las claves de estado del respaldo no.
  static bool isPortablePref(String key) =>
      key == 'theme_mode' ||
      key == 'last_viewed_period_id' ||
      key.startsWith('reminder_');
}

/// Metadatos del respaldo (viajan cifrados dentro del contenedor).
class BackupManifest {
  const BackupManifest({
    required this.formatVersion,
    required this.appVersion,
    required this.dbVersion,
    required this.createdAt,
    required this.includesImages,
    required this.counts,
  });

  final int formatVersion;
  final String appVersion;
  final int dbVersion;
  final DateTime createdAt;
  final bool includesImages;
  final Map<String, int> counts;

  Map<String, Object> toJson() => {
    'formatVersion': formatVersion,
    'appVersion': appVersion,
    'dbVersion': dbVersion,
    'createdAt': createdAt.toIso8601String(),
    'includesImages': includesImages,
    'counts': counts,
  };

  factory BackupManifest.fromJson(Map<String, dynamic> json) {
    try {
      return BackupManifest(
        formatVersion: json['formatVersion'] as int,
        appVersion: json['appVersion'] as String,
        dbVersion: json['dbVersion'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String),
        includesImages: json['includesImages'] as bool,
        counts: (json['counts'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, v as int),
        ),
      );
    } on Object {
      throw const CorruptBackupException();
    }
  }
}
