import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/application/prepaciente_conversion.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

import '../../helpers/fake_notas_repository.dart';
import '../../helpers/fakes.dart';

Nota _prepaciente({
  String? tratamiento = 'Endodoncia',
  String? observaciones = 'Prefiere tardes',
  String? telefono = '5512345678',
}) => Nota(
  idNota: 3,
  tipo: NotaTipo.prepaciente,
  fecha: '2026-12-01T09:00:00',
  nombreContacto: 'María López Ruiz',
  telefono: telefono,
  tratamientoProbable: tratamiento,
  contenido: observaciones,
);

void main() {
  group('prefill', () {
    test('une tratamiento probable y observaciones', () {
      final p = prefillFromPrepaciente(_prepaciente(), const []);

      expect(p.nombre, 'María López Ruiz');
      expect(p.telefono, '5512345678');
      expect(
        p.informacionAdicional,
        'Tratamiento probable: Endodoncia\n\nPrefiere tardes',
      );
      expect(p.idPrepaciente, 3);
    });

    test('sin observaciones solo lleva el tratamiento', () {
      final p = prefillFromPrepaciente(
        _prepaciente(observaciones: null),
        const [],
      );
      expect(p.informacionAdicional, 'Tratamiento probable: Endodoncia');
    });

    test('sin tratamiento lleva solo las observaciones', () {
      final p = prefillFromPrepaciente(
        _prepaciente(tratamiento: null),
        const [],
      );
      expect(p.informacionAdicional, 'Prefiere tardes');
    });

    test('sin tratamiento ni observaciones no lleva información', () {
      final p = prefillFromPrepaciente(
        _prepaciente(tratamiento: ' ', observaciones: ''),
        const [],
      );
      expect(p.informacionAdicional, isNull);
    });

    test('sin teléfono queda nulo', () {
      final p = prefillFromPrepaciente(_prepaciente(telefono: null), const []);
      expect(p.telefono, isNull);
    });

    test('las fotos de la nota viajan como archivos por agregar', () {
      final p = prefillFromPrepaciente(_prepaciente(), const [
        NotaImagen(
          idImagen: 1,
          idNota: 3,
          ruta: 'nota_images/3/a.jpg',
          fecha: '2026-12-01T10:00:00',
        ),
      ]);

      expect(p.fotos, hasLength(1));
      expect(p.fotos.single.path, endsWith('nota_images/3/a.jpg'));
    });
  });

  group('markConverted', () {
    late FakeNotasRepository repo;
    late FakeImageService images;
    late ProviderContainer container;

    setUp(() {
      repo = FakeNotasRepository([_prepaciente()])
        ..imagenes.addAll([
          const NotaImagen(
            idImagen: 1,
            idNota: 3,
            ruta: 'nota_images/3/a.jpg',
            fecha: '2026-12-01T10:00:00',
          ),
          const NotaImagen(
            idImagen: 2,
            idNota: 3,
            ruta: 'nota_images/3/b.jpg',
            fecha: '2026-12-01T10:01:00',
          ),
        ]);
      images = FakeImageService();
      container = ProviderContainer(
        overrides: [
          notasRepositoryProvider.overrideWithValue(repo),
          imageServiceProvider.overrideWithValue(images),
        ],
      );
      addTearDown(container.dispose);
    });

    test('marca convertido con el expediente y borra sus fotos', () async {
      await container.read(notasProvider.future);

      await container.read(notasProvider.notifier).markConverted(3, 'EXP-9');

      final nota = repo.stored.single;
      expect(nota.convertido, isTrue);
      expect(nota.idPacienteConvertido, 'EXP-9');
      expect(repo.imagenes, isEmpty);
      expect(images.deletedNotaFolders, [3]);
    });

    test('conserva el resto de los datos del prepaciente', () async {
      await container.read(notasProvider.future);

      await container.read(notasProvider.notifier).markConverted(3, 'EXP-9');

      expect(repo.stored.single.nombreContacto, 'María López Ruiz');
      expect(repo.stored.single.tratamientoProbable, 'Endodoncia');
    });

    test('un prepaciente que ya no existe no falla', () async {
      await container.read(notasProvider.future);
      await container.read(notasProvider.notifier).markConverted(99, 'EXP-9');
      expect(repo.stored.single.convertido, isFalse);
    });
  });
}
