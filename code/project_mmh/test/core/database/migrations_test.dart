import 'dart:convert';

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
    (version: 4, schema: schemaV4, duplicate: false),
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
    group('migración v${c.version} → v5', () {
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

      test('queda en la versión 5 con notas, fotos de notas y plan', () async {
        final db = await helper.database;
        expect(await db.getVersion(), 5);
        expect(await db.query('notas'), isEmpty);
        expect(await db.query('nota_imagenes'), isEmpty);
        final columns = (await db.rawQuery(
          'PRAGMA table_info(notas)',
        )).map((r) => r['name']);
        expect(columns, contains('plan_json'));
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

  group('migración v4 → v5 con notas', () {
    late TestDb testDb;
    late DatabaseHelper helper;

    Future<void> seedNotas(List<Map<String, Object?>> rows) async {
      final db = await databaseFactory.openDatabase(testDb.path);
      for (final r in rows) {
        await db.insert('notas', r);
      }
      await db.close();
    }

    Map<String, Object?> nota(
      int id,
      String tipo, {
      String? items,
      int? relacionada,
    }) => {
      'id_nota': id,
      'tipo': tipo,
      'fecha': '2026-12-01T10:00:00',
      'contenido': 'n$id',
      'items_json': items,
      'id_nota_relacionada': relacionada,
    };

    setUp(() async {
      testDb = TestDb.create();
      await createLegacyDb(testDb.path, 4, schemaV4);
      helper = testDb.helper();
    });

    tearDown(() async {
      await helper.close();
      testDb.dispose();
    });

    Future<List<Map<String, dynamic>>> itemsOf(int id) async {
      final db = await helper.database;
      final row =
          (await db.query(
            'notas',
            where: 'id_nota = ?',
            whereArgs: [id],
          )).single;
      final raw = row['items_json'] as String?;
      if (raw == null) return [];
      return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    }

    test('conserva las notas existentes', () async {
      await seedNotas([nota(1, 'general'), nota(2, 'prepaciente')]);
      final db = await helper.database;
      expect(await db.query('notas'), hasLength(2));
    });

    test('asigna id a los ítems y empareja por nombre normalizado', () async {
      await seedNotas([
        nota(
          1,
          'lista_materiales',
          items:
              '[{"nombre":"Resina A2","cantidad":2},'
              '{"nombre":"guantes","cantidad":1}]',
        ),
        nota(
          2,
          'cotizacion',
          relacionada: 1,
          items:
              '[{"nombre":"  resina   a2 ","cantidad":2,"precio_unitario":180},'
              '{"nombre":"Adhesivo","cantidad":1}]',
        ),
      ]);

      final lista = await itemsOf(1);
      final cot = await itemsOf(2);

      expect(
        lista.every((i) => (i['id'] as String?)?.isNotEmpty ?? false),
        isTrue,
      );
      expect(lista[0]['id'], isNot(lista[1]['id']));
      expect(cot[0]['id'], lista[0]['id']); // emparejado
      expect(cot[1]['id'], isNotNull);
      expect(lista.map((i) => i['id']), isNot(contains(cot[1]['id'])));
    });

    test('los ítems que ya traen id no se tocan', () async {
      await seedNotas([
        nota(
          1,
          'lista_materiales',
          items: '[{"id":"fijo","nombre":"Resina","cantidad":1}]',
        ),
      ]);
      expect((await itemsOf(1)).single['id'], 'fijo');
    });

    test('una nota sin ítems queda sin ítems', () async {
      await seedNotas([nota(1, 'general')]);
      expect(await itemsOf(1), isEmpty);
    });

    test('borrar una nota borra sus fotos (FK)', () async {
      await seedNotas([nota(1, 'general')]);
      final db = await helper.database;
      await db.insert('nota_imagenes', {
        'id_nota': 1,
        'ruta': 'nota_images/1/a.jpg',
        'fecha': '2026-12-01T10:00:00',
      });
      await db.delete('notas', where: 'id_nota = 1');
      expect(await db.query('nota_imagenes'), isEmpty);
    });
  });
}
