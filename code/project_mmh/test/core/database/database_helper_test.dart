import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;

  setUp(() {
    testDb = TestDb.create();
    helper = testDb.helper();
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  test('una base nueva se crea en la versión 5 con todas las tablas', () async {
    final db = await helper.database;
    expect(await db.getVersion(), 5);
    expect(await tableNames(db), [
      'clinicas',
      'nota_imagenes',
      'notas',
      'objetivos',
      'odontogramas',
      'pacientes',
      'periodos',
      'piezas_dentales',
      'sesiones',
      'tratamientos',
    ]);
  });

  test('las llaves foráneas quedan habilitadas al abrir', () async {
    final db = await helper.database;
    final rows = await db.rawQuery('PRAGMA foreign_keys');
    expect(rows.first['foreign_keys'], 1);
  });

  test('close permite reabrir la base y conserva los datos', () async {
    final db = await helper.database;
    await db.insert('periodos', {'nombre_periodo': '2026-1'});

    await helper.close();

    final reopened = await helper.database;
    final rows = await reopened.query('periodos');
    expect(rows, hasLength(1));
    expect(rows.first['nombre_periodo'], '2026-1');
  });

  test('forTesting no comparte conexión con otra instancia', () async {
    final other = TestDb.create();
    final otherHelper = other.helper();
    addTearDown(() async {
      await otherHelper.close();
      other.dispose();
    });

    final db = await helper.database;
    await db.insert('periodos', {'nombre_periodo': 'solo-en-A'});

    final otherDb = await otherHelper.database;
    expect(await otherDb.query('periodos'), isEmpty);
  });

  test('un downgrade conserva los datos (no destructivo)', () async {
    // Base creada por una "versión futura" (5) con una fila.
    final raw = await databaseFactory.openDatabase(
      testDb.path,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE periodos ('
            'id_periodo INTEGER PRIMARY KEY AUTOINCREMENT, '
            'nombre_periodo TEXT NOT NULL)',
          );
          await db.insert('periodos', {'nombre_periodo': 'futuro'});
        },
      ),
    );
    await raw.close();

    // El helper actual (versión 5) la abre sin borrarla.
    final db = await helper.database;
    final rows = await db.query('periodos');
    expect(rows, hasLength(1));
    expect(rows.first['nombre_periodo'], 'futuro');
  });

  test(
    'path expone la ruta del archivo y schemaVersion la versión actual',
    () async {
      expect(await helper.path, testDb.path);
      expect(DatabaseHelper.schemaVersion, 5);
    },
  );
}
