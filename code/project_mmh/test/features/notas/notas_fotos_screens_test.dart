import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/screens/cotizacion_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/lista_materiales_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/nota_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/prepaciente_screen.dart';

import '../../helpers/fake_notas_repository.dart';
import '../../helpers/fakes.dart';

const _pause = Duration(seconds: 2);

/// Cada tipo de nota: cómo se abre, cómo se crea con foto y qué la hace nacer.
class _Caso {
  const _Caso(
    this.nombre,
    this.tipo,
    this.existente,
    this.nueva,
    this.abrir,
    this.campoNombre,
    this.tituloBorrar,
  );
  final String nombre;
  final NotaTipo tipo;
  final Nota existente;
  final Widget nueva;
  final Widget abrir;

  /// Índice del TextField que da nombre a la nota.
  final int campoNombre;
  final String tituloBorrar;
}

const _casos = [
  _Caso(
    'nota general',
    NotaTipo.general,
    Nota(
      idNota: 1,
      tipo: NotaTipo.general,
      contenido: 'hola',
      fecha: '2026-12-01T09:00:00',
    ),
    NotaScreen(),
    NotaScreen(notaId: 1),
    0,
    'Eliminar nota',
  ),
  _Caso(
    'prepaciente',
    NotaTipo.prepaciente,
    Nota(
      idNota: 1,
      tipo: NotaTipo.prepaciente,
      nombreContacto: 'Ana',
      fecha: '2026-12-01T09:00:00',
    ),
    PrepacienteScreen(),
    PrepacienteScreen(notaId: 1),
    0,
    'Eliminar prepaciente',
  ),
  _Caso(
    'lista de materiales',
    NotaTipo.listaMateriales,
    Nota(
      idNota: 1,
      tipo: NotaTipo.listaMateriales,
      contenido: 'Endodoncia',
      fecha: '2026-12-01T09:00:00',
    ),
    ListaMaterialesScreen(),
    ListaMaterialesScreen(listaId: 1),
    0,
    'Eliminar lista de materiales',
  ),
];

NotaImagen _img(int n) => NotaImagen(
  idImagen: n,
  idNota: 1,
  ruta: 'nota_images/1/$n.jpg',
  fecha: '2026-12-01T10:00:00',
);

Future<void> _settle(WidgetTester t) async {
  await t.pump(_pause);
  await t.pumpAndSettle();
}

void main() {
  for (final c in _casos) {
    group(c.nombre, () {
      testWidgets('muestra las fotos de la nota guardada', (t) async {
        final repo = FakeNotasRepository([c.existente])
          ..imagenes.addAll([_img(1), _img(2)]);
        await pumpNotasScreen(t, c.abrir, repo);

        expect(find.byType(Image), findsNWidgets(2));
      });

      testWidgets(
        'una nota nueva con foto y nombre la crea y guarda sus fotos',
        (t) async {
          final repo = FakeNotasRepository();
          final images =
              FakeImageService()
                ..pickResult = XFile('/tmp/a.jpg', name: 'a.jpg');
          await pumpNotasScreen(t, c.nueva, repo, images: images);

          await t.ensureVisible(find.text('Galería'));
          await t.pumpAndSettle();
          await t.tap(find.text('Galería'));
          await t.pumpAndSettle();
          // Con solo la foto, una nota general ya cuenta como contenido; las
          // demás esperan su nombre.
          if (c.tipo != NotaTipo.general) {
            await t.pump(_pause);
            expect(repo.insertCount, 0);
            await t.enterText(find.byType(TextField).at(c.campoNombre), 'Ana');
            await t.pump();
          }
          await _settle(t);

          expect(repo.insertCount, 1);
          expect(repo.imagenes, hasLength(1));
          expect(repo.imagenes.single.idNota, repo.stored.single.idNota);
          expect(images.savedNota.single.$1, 'a.jpg');
        },
      );

      testWidgets('borrar una foto no borra la nota', (t) async {
        final repo = FakeNotasRepository([c.existente])
          ..imagenes.addAll([_img(1), _img(2)]);
        final images = FakeImageService();
        await pumpNotasScreen(t, c.abrir, repo, images: images);

        await t.ensureVisible(find.byIcon(Icons.close).first);
        await t.pumpAndSettle();
        await t.tap(find.byIcon(Icons.close).first);
        await t.pumpAndSettle();
        await t.tap(find.text('Borrar'));
        await t.pumpAndSettle();

        expect(repo.imagenes, hasLength(1));
        expect(repo.stored, hasLength(1));
      });

      testWidgets('borrar la nota borra sus fotos', (t) async {
        final repo = FakeNotasRepository([c.existente])
          ..imagenes.addAll([_img(1), _img(2)]);
        final images = FakeImageService();
        await pumpNotasScreen(t, c.abrir, repo, images: images);

        await t.tap(find.byIcon(Icons.delete_outline));
        await t.pumpAndSettle();
        await t.tap(find.text('Eliminar'));
        await t.pumpAndSettle();

        expect(repo.stored, isEmpty);
        expect(repo.imagenes, isEmpty);
        expect(images.deletedNotaFolders, contains(1));
      });
    });
  }

  testWidgets('nota general: una foto sola, sin texto, sí crea la nota', (
    t,
  ) async {
    final repo = FakeNotasRepository();
    final images =
        FakeImageService()..pickResult = XFile('/tmp/a.jpg', name: 'a.jpg');
    await pumpNotasScreen(t, const NotaScreen(), repo, images: images);

    await t.ensureVisible(find.text('Cámara'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cámara'));
    await t.pumpAndSettle();
    await _settle(t);

    expect(repo.stored, hasLength(1));
    expect(repo.stored.single.contenido ?? '', isEmpty);
    expect(repo.imagenes, hasLength(1));
  });

  testWidgets('nota general: sin foto ni texto no se crea', (t) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(t, const NotaScreen(), repo);

    await t.pump(_pause);
    await t.pageBack();
    await t.pumpAndSettle();

    expect(repo.insertCount, 0);
  });

  testWidgets('cotización: muestra, guarda y borra sus fotos', (t) async {
    const lista = Nota(
      idNota: 1,
      tipo: NotaTipo.listaMateriales,
      contenido: 'Endodoncia',
      fecha: '2026-12-01T09:00:00',
    );
    const cot = Nota(
      idNota: 2,
      tipo: NotaTipo.cotizacion,
      proveedor: 'Dental Norte',
      idNotaRelacionada: 1,
      fecha: '2026-12-02T09:00:00',
    );
    final repo = FakeNotasRepository([lista, cot])
      ..imagenes.add(
        const NotaImagen(
          idImagen: 9,
          idNota: 2,
          ruta: 'nota_images/2/9.jpg',
          fecha: '2026-12-02T10:00:00',
        ),
      );
    await pumpNotasScreen(t, const CotizacionScreen(cotizacionId: 2), repo);
    expect(find.byType(Image), findsOneWidget);

    await t.ensureVisible(find.byIcon(Icons.close).first);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.close).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Borrar'));
    await t.pumpAndSettle();

    expect(repo.imagenes, isEmpty);
    expect(repo.stored, hasLength(2));
  });

  testWidgets('cotización nueva: con foto y proveedor crea y guarda la foto', (
    t,
  ) async {
    final repo = FakeNotasRepository([
      const Nota(
        idNota: 1,
        tipo: NotaTipo.listaMateriales,
        contenido: 'Endodoncia',
        fecha: '2026-12-01T09:00:00',
      ),
    ]);
    final images =
        FakeImageService()..pickResult = XFile('/tmp/a.jpg', name: 'a.jpg');
    await pumpNotasScreen(
      t,
      const CotizacionScreen(listaId: 1),
      repo,
      images: images,
    );

    await t.ensureVisible(find.text('Galería'));
    await t.pumpAndSettle();
    await t.tap(find.text('Galería'));
    await t.pumpAndSettle();
    await t.pump(_pause);
    expect(repo.insertCount, 0);
    await t.enterText(find.byType(TextField).first, 'Dental Norte');
    await t.pump();
    await _settle(t);

    expect(repo.insertCount, 1);
    expect(repo.imagenes, hasLength(1));
  });

  testWidgets('lista: las miniaturas quedan sobre los ítems', (t) async {
    final repo = FakeNotasRepository([_casos[2].existente])
      ..imagenes.add(_img(1));
    await pumpNotasScreen(t, const ListaMaterialesScreen(listaId: 1), repo);

    final foto = t.getTopLeft(find.byType(Image)).dy;
    final items = t.getTopLeft(find.text('ÍTEMS')).dy;

    expect(foto, lessThan(items));
  });
}
