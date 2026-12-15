import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/agenda/data/repositories/agenda_repository.dart';
import 'package:project_mmh/features/agenda/domain/estado_asistencia.dart';
import 'package:project_mmh/features/agenda/domain/estado_tratamiento.dart';
import 'package:project_mmh/features/agenda/domain/sesion.dart';
import 'package:project_mmh/features/agenda/domain/tratamiento.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

Tratamiento _tratamiento({
  int idClinica = 1,
  int? idObjetivo = 1,
  String nombre = 'Endodoncia pieza 36',
}) => Tratamiento(
  idClinica: idClinica,
  idExpediente: 'EXP-001',
  idObjetivo: idObjetivo,
  nombreTratamiento: nombre,
  fechaCreacion: '2026-01-01T10:00:00',
  estado: EstadoTratamiento.pendiente,
);

Sesion _sesion({String inicio = '2026-01-02T10:00:00'}) => Sesion(
  idTratamiento: 0, // se reemplaza por el id real del tratamiento
  fechaInicio: inicio,
  fechaFin: '2026-01-02T11:00:00',
  estadoAsistencia: EstadoAsistencia.programada,
);

Future<int> _count(DatabaseHelper helper, String table) async {
  final db = await helper.database;
  return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $table'),
      ) ??
      0;
}

Future<int> _progreso(DatabaseHelper helper, int idObjetivo) async {
  final db = await helper.database;
  final rows = await db.query(
    'objetivos',
    columns: ['cantidad_actual'],
    where: 'id_objetivo = ?',
    whereArgs: [idObjetivo],
  );
  return rows.single['cantidad_actual'] as int;
}

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late AgendaRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = AgendaRepository(dbHelper: helper);
    await seedBase(helper);
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  group('createTratamientosEnLote', () {
    test('crea cada tratamiento con una copia de las sesiones', () async {
      final ids = await repo.createTratamientosEnLote(
        [_tratamiento(nombre: 'A'), _tratamiento(nombre: 'B')],
        [_sesion(), _sesion(inicio: '2026-01-09T10:00:00')],
      );

      expect(ids, hasLength(2));
      expect(await _count(helper, 'tratamientos'), 2);
      expect(await _count(helper, 'sesiones'), 4);
      for (final id in ids) {
        expect(await repo.getSesionesByTratamiento(id), hasLength(2));
      }
    });

    test('es atómico: si uno falla no se guarda nada', () async {
      // El segundo tratamiento apunta a una clínica inexistente (viola la FK).
      await expectLater(
        repo.createTratamientosEnLote(
          [_tratamiento(nombre: 'A'), _tratamiento(idClinica: 99)],
          [_sesion()],
        ),
        throwsA(isA<DatabaseException>()),
      );

      expect(await _count(helper, 'tratamientos'), 0);
      expect(await _count(helper, 'sesiones'), 0);
    });
  });

  group('progreso de objetivos', () {
    test(
      'finalizar un tratamiento suma al objetivo y es idempotente',
      () async {
        final id = await repo.createTratamiento(_tratamiento());

        await repo.markTreatmentAsFinalized(id);
        expect(await _progreso(helper, 1), 1);

        await repo.markTreatmentAsFinalized(id);
        expect(await _progreso(helper, 1), 1);
      },
    );

    test('reasignar el objetivo recalcula ambos', () async {
      final db = await helper.database;
      await db.insert('objetivos', {
        'id_objetivo': 2,
        'id_clinica': 1,
        'nombre_tratamiento': 'Resina',
        'cantidad_meta': 3,
      });
      final id = await repo.createTratamiento(_tratamiento());
      await repo.markTreatmentAsFinalized(id);
      expect(await _progreso(helper, 1), 1);

      final actual = (await repo.getTratamientoById(id))!;
      await repo.updateTratamiento(actual.copyWith(idObjetivo: 2));

      expect(await _progreso(helper, 1), 0);
      expect(await _progreso(helper, 2), 1);
    });

    test('borrar un tratamiento concluido resta del objetivo', () async {
      final id = await repo.createTratamiento(_tratamiento());
      await repo.markTreatmentAsFinalized(id);
      expect(await _progreso(helper, 1), 1);

      await repo.deleteTratamiento(id);

      expect(await _progreso(helper, 1), 0);
    });
  });

  group('borrado', () {
    test('borrar un tratamiento borra sus sesiones', () async {
      final ids = await repo.createTratamientosEnLote(
        [_tratamiento()],
        [_sesion(), _sesion(inicio: '2026-01-09T10:00:00')],
      );
      expect(await _count(helper, 'sesiones'), 2);

      await repo.deleteTratamiento(ids.single);

      expect(await _count(helper, 'tratamientos'), 0);
      expect(await _count(helper, 'sesiones'), 0);
    });
  });

  group('getAllTratamientosRich', () {
    test(
      'enriquece con paciente y clínica y calcula la próxima sesión',
      () async {
        final futura = DateTime.now().add(const Duration(days: 1));
        final ids = await repo.createTratamientosEnLote(
          [_tratamiento()],
          [_sesion(inicio: futura.toIso8601String())],
        );

        final rich = await repo.getAllTratamientosRich();

        expect(rich, hasLength(1));
        expect(rich.single.nombrePaciente, 'Ana López');
        expect(rich.single.nombreClinica, 'Endodoncia I');
        expect(rich.single.tratamiento.idTratamiento, ids.single);
        expect(rich.single.proximaSesion, isNotNull);
      },
    );
  });
}
