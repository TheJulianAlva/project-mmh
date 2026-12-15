import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/features/pacientes/application/patient_saver.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

import '../../helpers/fake_patient_repository.dart';
import '../../helpers/fakes.dart';

Patient _ana({List<String> imagenes = const []}) => Patient(
  idExpediente: 'EXP-001',
  nombre: 'Ana',
  primerApellido: 'López',
  edad: 30,
  sexo: 'Femenino',
  imagenesPaths: imagenes,
);

Map<String, dynamic> _values({String id = 'EXP-001', String nombre = 'Ana'}) =>
    {
      'id_expediente': id,
      'nombre': nombre,
      'primer_apellido': 'López',
      'segundo_apellido': null,
      'edad': '30',
      'sexo': 'Femenino',
      'telefono': '5512345678',
      'padecimiento_relevante': null,
      'informacion_adicional': null,
    };

void main() {
  late FakePatientRepository repo;
  late FakeImageService images;
  late ProviderContainer container;
  late PatientSaver saver;
  final log = <String>[];

  setUp(() async {
    log.clear();
    repo = FakePatientRepository([
      _ana(imagenes: ['patient_images/EXP-001/a.jpg']),
    ]);
    images = FakeImageService();
    container = ProviderContainer(
      overrides: [patientRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    await container.read(patientsProvider.future);
    saver = PatientSaver(
      notifier: container.read(patientsProvider.notifier),
      images: images,
    );
  });

  group('crear', () {
    test('recorta los textos y los opcionales vacíos quedan en null', () async {
      await saver.create(
        PatientDraft(
          values: {
            ..._values(id: ' EXP-009 ', nombre: ' Luis '),
            'segundo_apellido': '  ',
            'telefono': '',
            'padecimiento_relevante': ' ',
            'informacion_adicional': '',
          },
        ),
      );

      final p = repo.stored.last;
      expect(p.idExpediente, 'EXP-009');
      expect(p.nombre, 'Luis');
      expect(p.segundoApellido, isNull);
      expect(p.telefono, isNull);
      expect(p.padecimientoRelevante, isNull);
      expect(p.informacionAdicional, isNull);
    });

    test('guarda las imágenes bajo el expediente y crea al paciente', () async {
      final id = await saver.create(
        PatientDraft(
          values: _values(id: 'EXP-009', nombre: 'Luis'),
          added: [XFile('/tmp/foto.jpg', name: 'foto.jpg')],
        ),
      );

      expect(id, 'EXP-009');
      expect(images.saved, [('foto.jpg', 'EXP-009')]);
      final p = repo.stored.last;
      expect(p.idExpediente, 'EXP-009');
      expect(p.nombre, 'Luis');
      expect(p.edad, 30);
      expect(p.imagenesPaths, ['patient_images/EXP-009/foto.jpg']);
    });

    test(
      'si falla guardar, borra las imágenes ya copiadas y relanza',
      () async {
        repo.failNext = StateError('boom');

        await expectLater(
          saver.create(
            PatientDraft(
              values: _values(id: 'EXP-009'),
              added: [XFile('/tmp/foto.jpg', name: 'foto.jpg')],
            ),
          ),
          throwsStateError,
        );

        expect(images.deletedImages, ['patient_images/EXP-009/foto.jpg']);
        expect(repo.stored, hasLength(1));
      },
    );
  });

  group('actualizar', () {
    test(
      'sin cambio de expediente actualiza y conserva las imágenes',
      () async {
        final original = repo.stored.single;

        final id = await saver.update(
          original,
          PatientDraft(
            values: _values(nombre: 'Ana María'),
            kept: ['patient_images/EXP-001/a.jpg'],
          ),
        );

        expect(id, 'EXP-001');
        expect(repo.updateCount, 1);
        expect(repo.updateIdCalls, isEmpty);
        expect(repo.stored.single.nombre, 'Ana María');
        expect(repo.stored.single.imagenesPaths, [
          'patient_images/EXP-001/a.jpg',
        ]);
      },
    );

    test('borra del disco las imágenes quitadas antes de actualizar', () async {
      final original = repo.stored.single;
      final order = <String>[];
      final spyRepo = _OrderRepo(repo, order);
      final c = ProviderContainer(
        overrides: [patientRepositoryProvider.overrideWithValue(spyRepo)],
      );
      addTearDown(c.dispose);
      await c.read(patientsProvider.future);
      final spyImages = _OrderImages(order);
      final s = PatientSaver(
        notifier: c.read(patientsProvider.notifier),
        images: spyImages,
      );

      await s.update(
        original,
        PatientDraft(
          values: _values(),
          removed: ['patient_images/EXP-001/a.jpg'],
        ),
      );

      expect(order, ['deleteImage', 'updatePatient']);
      expect(repo.stored.single.imagenesPaths, isEmpty);
    });

    test(
      'con cambio de expediente llama updatePatientId y devuelve el nuevo',
      () async {
        final original = repo.stored.single;

        final id = await saver.update(
          original,
          PatientDraft(
            values: _values(id: 'EXP-002'),
            kept: ['patient_images/EXP-001/a.jpg'],
          ),
        );

        expect(id, 'EXP-002');
        expect(repo.updateIdCalls, [('EXP-001', 'EXP-002')]);
        expect(repo.updateCount, 0);
      },
    );

    test('las imágenes nuevas se guardan bajo el expediente anterior', () async {
      // El repositorio renombra la carpeta y reescribe las rutas al cambiar de
      // expediente, así que lo nuevo debe estar con lo viejo.
      final original = repo.stored.single;

      await saver.update(
        original,
        PatientDraft(
          values: _values(id: 'EXP-002'),
          added: [XFile('/tmp/n.jpg', name: 'n.jpg')],
        ),
      );

      expect(images.saved, [('n.jpg', 'EXP-001')]);
    });

    test('si falla, borra las imágenes nuevas y relanza', () async {
      final original = repo.stored.single;
      repo.failNext = StateError('boom');

      await expectLater(
        saver.update(
          original,
          PatientDraft(
            values: _values(),
            added: [XFile('/tmp/n.jpg', name: 'n.jpg')],
          ),
        ),
        throwsStateError,
      );

      expect(images.deletedImages, ['patient_images/EXP-001/n.jpg']);
    });
  });
}

class _OrderRepo extends FakePatientRepository {
  _OrderRepo(this._inner, this._order) : super(_inner.stored);
  final FakePatientRepository _inner;
  final List<String> _order;

  @override
  Future<int> updatePatient(Patient patient) {
    _order.add('updatePatient');
    return _inner.updatePatient(patient);
  }
}

class _OrderImages extends FakeImageService {
  _OrderImages(this._order);
  final List<String> _order;

  @override
  Future<void> deleteImage(String storedPath) async {
    _order.add('deleteImage');
    await super.deleteImage(storedPath);
  }
}
