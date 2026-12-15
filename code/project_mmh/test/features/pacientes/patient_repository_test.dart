import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/pacientes/data/repositories/patient_repository.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';

import '../../helpers/fakes.dart';
import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late FakeImageService images;
  late PatientRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    images = FakeImageService();
    repo = PatientRepository(dbHelper: helper, imageService: images);
    await seedBase(helper); // incluye al paciente EXP-001
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  Future<void> addTratamiento(String idExpediente) async {
    final db = await helper.database;
    await db.insert('tratamientos', {
      'id_clinica': 1,
      'id_expediente': idExpediente,
      'nombre_tratamiento': 'Limpieza',
      'fecha_creacion': '2026-01-01T10:00:00',
      'estado': 'pendiente',
    });
  }

  Future<void> addOdontograma(String idExpediente) async {
    final db = await helper.database;
    await db.insert('odontogramas', {'id_expediente': idExpediente});
  }

  group('deletePatient', () {
    test('sin historial borra al paciente y sus imágenes', () async {
      await repo.deletePatient('EXP-001');

      final db = await helper.database;
      expect(await db.query('pacientes'), isEmpty);
      expect(await repo.getPatientById('EXP-001'), isNull);
      expect(images.deleted, ['EXP-001']);
    });

    test(
      'con historial hace soft delete y conserva los tratamientos',
      () async {
        await addTratamiento('EXP-001');
        await addOdontograma('EXP-001');

        await repo.deletePatient('EXP-001');

        final db = await helper.database;
        final fila = (await db.query('pacientes')).single;
        expect(fila['deleted_at'], isNotNull);
        expect(await db.query('tratamientos'), hasLength(1));
        expect(await db.query('odontogramas'), isEmpty);
        expect(images.deleted, isEmpty);
      },
    );

    test('un paciente archivado no aparece ni se recupera por id', () async {
      await addTratamiento('EXP-001');

      await repo.deletePatient('EXP-001');

      expect(await repo.getAllPatients(), isEmpty);
      expect(await repo.getPatientById('EXP-001'), isNull);
    });
  });

  group('updatePatientId', () {
    Patient conId(Patient base, String id) => base.copyWith(idExpediente: id);

    test('mueve tratamientos y odontograma al nuevo expediente', () async {
      await addTratamiento('EXP-001');
      await addOdontograma('EXP-001');
      final actual = (await repo.getPatientById('EXP-001'))!;

      await repo.updatePatientId('EXP-001', conId(actual, 'EXP-777'));

      final db = await helper.database;
      expect(await repo.getPatientById('EXP-001'), isNull);
      expect(await repo.getPatientById('EXP-777'), isNotNull);
      expect(
        (await db.query('tratamientos')).single['id_expediente'],
        'EXP-777',
      );
      expect(
        (await db.query('odontogramas')).single['id_expediente'],
        'EXP-777',
      );
      expect(images.moved, [('EXP-001', 'EXP-777')]);
    });

    test('rechaza un expediente que ya existe y no cambia nada', () async {
      final db = await helper.database;
      await db.insert('pacientes', {
        'id_expediente': 'EXP-002',
        'nombre': 'Luis',
        'primer_apellido': 'Pérez',
        'edad': 40,
        'sexo': 'M',
      });
      await addTratamiento('EXP-001');
      final actual = (await repo.getPatientById('EXP-001'))!;

      await expectLater(
        repo.updatePatientId('EXP-001', conId(actual, 'EXP-002')),
        throwsException,
      );

      expect(await repo.getPatientById('EXP-001'), isNotNull);
      expect(
        (await db.query('tratamientos')).single['id_expediente'],
        'EXP-001',
      );
      expect(images.moved, isEmpty);
    });
  });

  test('getAllPatients no incluye archivados', () async {
    final db = await helper.database;
    await db.insert('pacientes', {
      'id_expediente': 'EXP-002',
      'nombre': 'Luis',
      'primer_apellido': 'Pérez',
      'edad': 40,
      'sexo': 'M',
      'deleted_at': '2026-02-01T10:00:00',
    });

    final ids = (await repo.getAllPatients()).map((p) => p.idExpediente);

    expect(ids, ['EXP-001']);
  });
}
