import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/legacy_schemas.dart';
import '../../helpers/test_database.dart';

typedef _LegacyCase = ({int version, List<String> schema, bool duplicate});

void main() {
  setUpAll(initSqfliteFfi);

  final cases = <_LegacyCase>[
    (version: 1, schema: schemaV1, duplicate: true),
    (version: 2, schema: schemaV2, duplicate: true),
    (version: 3, schema: schemaV3, duplicate: false),
  ];

  // Esquema de referencia: base nueva creada con `onCreate`.
  late Map<String, Object> freshSchema;

  setUpAll(() async {
    final fresh = TestDb.create();
    final helper = fresh.helper();
    freshSchema = await describeSchema(await helper.database);
    await helper.close();
    fresh.dispose();
  });

  for (final c in cases) {
    group('migración v${c.version} → v4', () {
      late TestDb testDb;
      late DatabaseHelper helper;

      setUp(() async {
        testDb = TestDb.create();
        await createLegacyDb(
          testDb.path,
          c.version,
          c.schema,
          duplicateOdontograma: c.duplicate,
        );
        helper = testDb.helper();
      });

      tearDown(() async {
        await helper.close();
        testDb.dispose();
      });

      test('queda en la versión 4 y crea la tabla notas vacía', () async {
        final db = await helper.database;
        expect(await db.getVersion(), 4);
        expect(await db.query('notas'), isEmpty);
      });

      test('conserva los datos de todas las tablas', () async {
        final db = await helper.database;
        expect((await db.query('periodos')).single['nombre_periodo'], '2025-2');
        expect(
          (await db.query('clinicas')).single['nombre_clinica'],
          'Integral I',
        );
        expect((await db.query('objetivos')).single['cantidad_actual'], 2);
        expect((await db.query('pacientes')).single['id_expediente'], 'EXP-1');
        // Reconstruir `clinicas` no debe disparar ON DELETE CASCADE.
        expect(await db.query('tratamientos'), hasLength(1));
        expect(await db.query('sesiones'), hasLength(1));
      });

      test('de-duplica odontogramas y limpia piezas huérfanas', () async {
        final db = await helper.database;
        expect(await db.query('odontogramas'), hasLength(1));
        final piezas = await db.query('piezas_dentales');
        expect(piezas.map((r) => r['id_pieza']), ['p1']);
      });

      test('el paciente tiene la columna deleted_at', () async {
        final db = await helper.database;
        final columns = (await db.rawQuery(
          'PRAGMA table_info(pacientes)',
        )).map((r) => r['name']);
        expect(columns, contains('deleted_at'));
      });

      test('no deja violaciones de llaves foráneas', () async {
        final db = await helper.database;
        expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      });

      test('la clínica es única por periodo, no global', () async {
        final db = await helper.database;
        await db.insert('periodos', {
          'id_periodo': 2,
          'nombre_periodo': '2026-1',
        });
        // Mismo nombre en otro periodo: permitido.
        await db.insert('clinicas', {
          'id_periodo': 2,
          'nombre_clinica': 'Integral I',
          'color': '#000000',
        });
        // Mismo nombre en el mismo periodo: rechazado.
        expect(
          () => db.insert('clinicas', {
            'id_periodo': 2,
            'nombre_clinica': 'Integral I',
            'color': '#111111',
          }),
          throwsA(isA<DatabaseException>()),
        );
      });

      test('el esquema migrado es equivalente al de una base nueva', () async {
        final db = await helper.database;
        expect(await describeSchema(db), freshSchema);
      });
    });
  }
}
