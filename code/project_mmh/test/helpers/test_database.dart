import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Inicializa sqflite sobre FFI para tests de VM. Llamar en `setUpAll`.
void initSqfliteFfi() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}

/// Base SQLite temporal en archivo, aislada por test.
class TestDb {
  TestDb._(this._dir) : path = p.join(_dir.path, 'test.db');

  final Directory _dir;

  /// Ruta del archivo `.db` (aún no existe hasta que algo lo abra).
  final String path;

  static TestDb create() =>
      TestDb._(Directory.systemTemp.createTempSync('klinik_db_test_'));

  /// Helper no singleton apuntando a [path].
  DatabaseHelper helper() => DatabaseHelper.forTesting(path);

  void dispose() {
    if (_dir.existsSync()) _dir.deleteSync(recursive: true);
  }
}

/// Nombres de tablas de usuario, ordenados.
Future<List<String>> tableNames(Database db) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' ORDER BY name",
  );
  return rows.map((r) => r['name'] as String).toList();
}

/// Descripción estructural del esquema (columnas, llaves foráneas e índices
/// creados explícitamente). No incluye los `CHECK`: las bases migradas desde
/// v1 no los tienen y es un límite conocido de las migraciones.
Future<Map<String, Object>> describeSchema(Database db) async {
  final result = <String, Object>{};
  for (final table in await tableNames(db)) {
    final columns =
        (await db.rawQuery('PRAGMA table_info($table)'))
            .map(
              (c) =>
                  '${c['name']}|${c['type']}|${c['notnull']}|'
                  '${c['dflt_value']}|${c['pk']}',
            )
            .toList();
    final foreignKeys =
        (await db.rawQuery('PRAGMA foreign_key_list($table)'))
            .map(
              (f) => '${f['from']}->${f['table']}.${f['to']}|${f['on_delete']}',
            )
            .toList()
          ..sort();
    final indexes = <String>[];
    for (final idx in await db.rawQuery('PRAGMA index_list($table)')) {
      if (idx['origin'] != 'c') continue;
      final cols = (await db.rawQuery(
        'PRAGMA index_info(${idx['name']})',
      )).map((c) => c['name']).join(',');
      indexes.add('${idx['name']}|unique=${idx['unique']}|$cols');
    }
    indexes.sort();
    result[table] = {
      'columns': columns,
      'foreignKeys': foreignKeys,
      'indexes': indexes,
    };
  }
  return result;
}
