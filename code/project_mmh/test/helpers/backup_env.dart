import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_database.dart';

/// Un "teléfono" de prueba: base, preferencias, carpeta de documentos y
/// carpeta temporal propias, para probar respaldar en uno y restaurar en otro.
class TestBackupEnv {
  TestBackupEnv._(
    this.db,
    this.helper,
    this.prefs,
    this.documentsDir,
    this.tempDir,
    this.environment,
  );

  final TestDb db;
  final DatabaseHelper helper;
  final SharedPreferences prefs;
  final Directory documentsDir;
  final Directory tempDir;
  final BackupEnvironment environment;

  /// Crea un entorno vacío. [initialPrefs] siembra las preferencias.
  static Future<TestBackupEnv> create({
    Map<String, Object> initialPrefs = const {},
    DateTime Function()? clock,
    String appVersion = '1.2.1',
  }) async {
    SharedPreferences.setMockInitialValues(Map.of(initialPrefs));
    final prefs = await SharedPreferences.getInstance();
    final db = TestDb.create();
    final helper = db.helper();
    final docs = Directory.systemTemp.createTempSync('klinik_docs_');
    final tmp = Directory.systemTemp.createTempSync('klinik_tmp_');
    return TestBackupEnv._(
      db,
      helper,
      prefs,
      docs,
      tmp,
      BackupEnvironment(
        dbHelper: helper,
        prefs: prefs,
        documentsDir: docs,
        tempDir: tmp,
        appVersion: appVersion,
        kdf: KdfParams.fast,
        clock: clock,
      ),
    );
  }

  /// Inserta un paciente con un nombre reconocible.
  Future<void> addPatient(String id, {String nombre = 'Ana'}) async {
    final database = await helper.database;
    await database.insert('pacientes', {
      'id_expediente': id,
      'nombre': nombre,
      'primer_apellido': 'López',
      'edad': 30,
      'sexo': 'F',
    });
  }

  /// Escribe una imagen de paciente en `patient_images/<id>/<name>`.
  File addImage(String id, String name, List<int> bytes) {
    final file = File(p.join(documentsDir.path, 'patient_images', id, name));
    file.parent.createSync(recursive: true);
    return file..writeAsBytesSync(bytes);
  }

  /// Escribe una foto de nota en `nota_images/<idNota>/<name>`.
  File addNotaImage(int idNota, String name, List<int> bytes) {
    final file = File(
      p.join(documentsDir.path, 'nota_images', '$idNota', name),
    );
    file.parent.createSync(recursive: true);
    return file..writeAsBytesSync(bytes);
  }

  Future<List<String>> patientIds() async {
    final database = await helper.database;
    final rows = await database.query('pacientes', orderBy: 'id_expediente');
    return rows.map((r) => r['id_expediente'] as String).toList();
  }

  Future<void> dispose() async {
    await helper.close();
    db.dispose();
    for (final d in [documentsDir, tempDir]) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  }
}
