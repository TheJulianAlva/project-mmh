import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

import '../../helpers/fake_notas_repository.dart';
import '../../helpers/fakes.dart';

Nota _nota(int id, {NotaTipo tipo = NotaTipo.general, int? lista}) => Nota(
  idNota: id,
  tipo: tipo,
  fecha: '2026-12-01T10:00:00',
  contenido: 'n$id',
  idNotaRelacionada: lista,
);

void main() {
  late FakeNotasRepository repo;
  late FakeImageService images;
  late ProviderContainer container;

  setUp(() {
    repo = FakeNotasRepository([
      _nota(1),
      _nota(2, tipo: NotaTipo.listaMateriales),
      _nota(3, tipo: NotaTipo.cotizacion, lista: 2),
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

  NotaImagenesNotifier notifier(int id) =>
      container.read(notaImagenesProvider(id).notifier);

  test('add guarda el archivo y la fila', () async {
    await container.read(notaImagenesProvider(1).future);

    await notifier(1).add(XFile('/tmp/a.jpg', name: 'a.jpg'));

    expect(images.savedNota, [('a.jpg', 1)]);
    final list = await container.read(notaImagenesProvider(1).future);
    expect(list.single.ruta, 'nota_images/1/a.jpg');
    expect(repo.imagenes, hasLength(1));
  });

  test('la quinta foto falla sin guardar nada', () async {
    await container.read(notaImagenesProvider(1).future);
    for (var i = 0; i < 4; i++) {
      await notifier(1).add(XFile('/tmp/$i.jpg', name: '$i.jpg'));
    }

    await expectLater(
      notifier(1).add(XFile('/tmp/5.jpg', name: '5.jpg')),
      throwsA(isA<AppException>()),
    );

    expect(images.savedNota, hasLength(4));
    expect(repo.imagenes, hasLength(4));
  });

  test('addAll respeta el máximo contando las que ya hay', () async {
    await container.read(notaImagenesProvider(1).future);
    await notifier(1).add(XFile('/tmp/a.jpg', name: 'a.jpg'));

    await expectLater(
      notifier(1).addAll([
        for (var i = 0; i < 4; i++) XFile('/tmp/$i.jpg', name: '$i.jpg'),
      ]),
      throwsA(isA<AppException>()),
    );
    expect(repo.imagenes, hasLength(1));
  });

  test('si falla guardar la fila, se borra el archivo ya copiado', () async {
    await container.read(notaImagenesProvider(1).future);
    repo.failNext = StateError('boom');

    await expectLater(
      notifier(1).add(XFile('/tmp/a.jpg', name: 'a.jpg')),
      throwsStateError,
    );

    expect(images.deletedImages, ['nota_images/1/a.jpg']);
    expect(repo.imagenes, isEmpty);
  });

  test('remove borra fila y archivo y deja las demás', () async {
    await container.read(notaImagenesProvider(1).future);
    await notifier(1).add(XFile('/tmp/a.jpg', name: 'a.jpg'));
    await notifier(1).add(XFile('/tmp/b.jpg', name: 'b.jpg'));
    final first = (await container.read(notaImagenesProvider(1).future)).first;

    await notifier(1).remove(first.idImagen!);

    expect(images.deletedImages, ['nota_images/1/a.jpg']);
    final left = await container.read(notaImagenesProvider(1).future);
    expect(left.map((i) => i.ruta), ['nota_images/1/b.jpg']);
  });

  test(
    'borrar una lista borra las carpetas de ella y de sus cotizaciones',
    () async {
      await container.read(notasProvider.future);

      await container.read(notasProvider.notifier).deleteNota(2);

      expect(images.deletedNotaFolders, containsAll([2, 3]));
      expect(images.deletedNotaFolders, isNot(contains(1)));
    },
  );

  test('borrar una nota general borra solo su carpeta', () async {
    await container.read(notasProvider.future);

    await container.read(notasProvider.notifier).deleteNota(1);

    expect(images.deletedNotaFolders, [1]);
  });
}
