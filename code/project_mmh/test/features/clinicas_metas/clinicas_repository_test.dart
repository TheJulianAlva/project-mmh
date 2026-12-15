import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/clinicas_metas/data/repositories/clinicas_repository.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late ClinicasRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = ClinicasRepository(dbHelper: helper);
    await seedBase(helper); // periodo 1 con la clínica "Endodoncia I"
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  test('la misma clínica puede existir en otro periodo', () async {
    final idPeriodo = await repo.insertPeriodo(
      const Periodo(nombrePeriodo: '2026-2'),
    );

    await repo.insertClinica(
      Clinica(
        idPeriodo: idPeriodo,
        nombreClinica: 'Endodoncia I',
        color: '#000',
      ),
    );

    expect(await repo.getClinicasByPeriodo(idPeriodo), hasLength(1));
    expect(await repo.getClinicasByPeriodo(1), hasLength(1));
  });

  test('no se repite el nombre de clínica dentro de un periodo', () async {
    await expectLater(
      repo.insertClinica(
        const Clinica(
          idPeriodo: 1,
          nombreClinica: 'Endodoncia I',
          color: '#000',
        ),
      ),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('borrar un periodo borra clínicas, objetivos y tratamientos', () async {
    final db = await helper.database;
    await db.insert('tratamientos', {
      'id_clinica': 1,
      'id_expediente': 'EXP-001',
      'id_objetivo': 1,
      'nombre_tratamiento': 'Limpieza',
      'fecha_creacion': '2026-01-01T10:00:00',
      'estado': 'pendiente',
    });

    await repo.deletePeriodo(1);

    expect(await db.query('clinicas'), isEmpty);
    expect(await db.query('objetivos'), isEmpty);
    expect(await db.query('tratamientos'), isEmpty);
    // Los pacientes no dependen del periodo.
    expect(await db.query('pacientes'), hasLength(1));
  });
}
