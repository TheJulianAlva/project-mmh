import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/widgets/nota_images_section.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_notas_repository.dart';
import '../../helpers/fakes.dart';

const _nota = Nota(
  idNota: 1,
  tipo: NotaTipo.general,
  fecha: '2026-12-01T10:00:00',
  contenido: 'x',
);

XFile _pic(String n) => XFile('/tmp/$n', name: n);

class _Ctx {
  _Ctx(this.repo, this.images, this.pending, this.changes);
  final FakeNotasRepository repo;
  final FakeImageService images;
  final NotaImagesPending pending;
  final List<int> changes;
}

Future<_Ctx> _pump(
  WidgetTester t, {
  int? notaId,
  int saved = 0,
  XFile? next,
}) async {
  final repo = FakeNotasRepository([_nota]);
  for (var i = 0; i < saved; i++) {
    repo.imagenes.add(
      NotaImagen(
        idImagen: i + 1,
        idNota: 1,
        ruta: 'nota_images/1/$i.jpg',
        fecha: '2026-12-01T10:00:00',
      ),
    );
  }
  final images = FakeImageService()..pickResult = next ?? _pic('n.jpg');
  final pending = NotaImagesPending();
  final changes = <int>[];
  await t.pumpWidget(
    await appHarness(
      Scaffold(
        body: SingleChildScrollView(
          child: AppFormScope(
            markChanged: () => changes.add(1),
            flush: () async => true,
            child: NotaImagesSection(notaId: notaId, pending: pending),
          ),
        ),
      ),
      overrides: [
        notasRepositoryProvider.overrideWithValue(repo),
        imageServiceProvider.overrideWithValue(images),
      ],
    ),
  );
  await t.pumpAndSettle();
  return _Ctx(repo, images, pending, changes);
}

void main() {
  testWidgets('sin nota, agregar deja la foto en pendientes y no toca el '
      'repositorio', (t) async {
    final c = await _pump(t);

    await t.tap(find.text('Galería'));
    await t.pumpAndSettle();

    expect(c.pending.files, hasLength(1));
    expect(c.repo.imagenes, isEmpty);
    expect(c.images.savedNota, isEmpty);
    expect(c.changes, isNotEmpty);
    expect(find.text('Se guardan al ponerle nombre'), findsOneWidget);
  });

  testWidgets('con nota, agregar la guarda al instante', (t) async {
    final c = await _pump(t, notaId: 1);

    await t.tap(find.text('Cámara'));
    await t.pumpAndSettle();

    expect(c.repo.imagenes, hasLength(1));
    expect(c.images.savedNota, [('n.jpg', 1)]);
    expect(find.text('Se guardan al ponerle nombre'), findsNothing);
  });

  testWidgets('cancelar el selector no agrega nada', (t) async {
    final c = await _pump(t, notaId: 1);
    c.images.pickResult = null;

    await t.tap(find.text('Cámara'));
    await t.pumpAndSettle();

    expect(c.repo.imagenes, isEmpty);
  });

  testWidgets('flushTo guarda las pendientes y las vacía', (t) async {
    final c = await _pump(t);
    c.pending
      ..add(_pic('a.jpg'))
      ..add(_pic('b.jpg'));

    late WidgetRef ref;
    await t.pumpWidget(
      await appHarness(
        Consumer(
          builder: (_, r, __) {
            ref = r;
            return const SizedBox();
          },
        ),
        overrides: [
          notasRepositoryProvider.overrideWithValue(c.repo),
          imageServiceProvider.overrideWithValue(c.images),
        ],
      ),
    );
    await c.pending.flushTo(1, ref);

    expect(c.repo.imagenes.map((i) => i.ruta), [
      'nota_images/1/a.jpg',
      'nota_images/1/b.jpg',
    ]);
    expect(c.pending.files, isEmpty);
  });

  test('a la quinta foto pendiente avisa el máximo y no la agrega', () {
    final p = NotaImagesPending();
    for (var i = 0; i < 4; i++) {
      p.add(_pic('$i.jpg'));
    }

    expect(() => p.add(_pic('5.jpg')), throwsA(isA<AppException>()));
    expect(p.files, hasLength(4));
  });

  testWidgets('con el máximo guardado ya no se ofrece agregar', (t) async {
    await _pump(t, notaId: 1, saved: 4);
    expect(find.text('Cámara'), findsNothing);
  });

  testWidgets('borrar una guardada borra solo esa', (t) async {
    final c = await _pump(t, notaId: 1, saved: 2);

    await t.tap(find.byIcon(Icons.close).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Borrar'));
    await t.pumpAndSettle();

    expect(c.repo.imagenes.map((i) => i.ruta), ['nota_images/1/1.jpg']);
    expect(c.images.deletedImages, ['nota_images/1/0.jpg']);
  });

  testWidgets('quitar una pendiente la saca de la lista', (t) async {
    final c = await _pump(t);
    c.pending.add(_pic('a.jpg'));
    await t.pumpAndSettle();

    await t.tap(find.byIcon(Icons.close));
    await t.pumpAndSettle();
    await t.tap(find.text('Borrar'));
    await t.pumpAndSettle();

    expect(c.pending.files, isEmpty);
  });

  testWidgets('el fallo de guardado avisa y no pierde las demás', (t) async {
    final c = await _pump(t, notaId: 1, saved: 1);
    c.repo.failNext = StateError('boom');

    await t.tap(find.text('Cámara'));
    await t.pumpAndSettle();

    expect(
      find.text('No se pudo guardar la foto. Intenta de nuevo.'),
      findsOneWidget,
    );
    expect(c.repo.imagenes, hasLength(1));
    expect(find.byType(Image), findsOneWidget);
  });
}
