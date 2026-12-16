import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/presentation/widgets/app_image_strip.dart';
import 'package:project_mmh/core/presentation/widgets/app_image_viewer.dart';

import '_harness.dart';

const _a = AppImageSource.stored('nota_images/1/a.jpg');
const _b = AppImageSource.stored('nota_images/1/b.jpg');

Widget _strip({
  List<AppImageSource> images = const [_a, _b],
  int max = 4,
  ValueChanged<ImageSource>? onAdd,
  ValueChanged<int>? onRemove,
  ValueChanged<int>? onOpen,
  String? hint,
}) => wrap(
  SingleChildScrollView(
    child: AppImageStrip(
      images: images,
      max: max,
      onAdd: onAdd ?? (_) {},
      onRemove: onRemove ?? (_) {},
      onOpen: onOpen,
      hint: hint,
    ),
  ),
);

void main() {
  testWidgets('muestra una miniatura por foto', (t) async {
    await t.pumpWidget(_strip());
    expect(find.byType(Image), findsNWidgets(2));
  });

  testWidgets('con max fotos no ofrece agregar', (t) async {
    await t.pumpWidget(_strip(max: 2));
    expect(find.text('Cámara'), findsNothing);
    expect(find.text('Galería'), findsNothing);
  });

  testWidgets('con menos de max ofrece agregar', (t) async {
    await t.pumpWidget(_strip(max: 3));
    expect(find.text('Cámara'), findsOneWidget);
    expect(find.text('Galería'), findsOneWidget);
  });

  testWidgets('agregar llama onAdd con la fuente elegida', (t) async {
    final calls = <ImageSource>[];
    await t.pumpWidget(_strip(onAdd: calls.add));

    await t.tap(find.text('Cámara'));
    await t.tap(find.text('Galería'));

    expect(calls, [ImageSource.camera, ImageSource.gallery]);
  });

  testWidgets('borrar pide confirmación y llama onRemove(index)', (t) async {
    final removed = <int>[];
    await t.pumpWidget(_strip(onRemove: removed.add));

    await t.tap(find.byIcon(Icons.close).at(1));
    await t.pumpAndSettle();
    expect(removed, isEmpty);
    await t.tap(find.text('Borrar'));
    await t.pumpAndSettle();

    expect(removed, [1]);
  });

  testWidgets('cancelar no borra', (t) async {
    final removed = <int>[];
    await t.pumpWidget(_strip(onRemove: removed.add));

    await t.tap(find.byIcon(Icons.close).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();

    expect(removed, isEmpty);
  });

  testWidgets('tocar una miniatura llama onOpen con su índice', (t) async {
    final opened = <int>[];
    await t.pumpWidget(_strip(onOpen: opened.add));

    await t.tap(find.byType(Image).at(1));

    expect(opened, [1]);
  });

  testWidgets('sin onOpen, tocar abre el visor en esa foto', (t) async {
    await t.pumpWidget(_strip());

    await t.tap(find.byType(Image).at(1));
    await t.pumpAndSettle();

    expect(find.byType(AppImageViewer), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('hint se muestra si se da y no si falta', (t) async {
    await t.pumpWidget(_strip(hint: 'Se mueven al paciente'));
    expect(find.text('Se mueven al paciente'), findsOneWidget);

    await t.pumpWidget(_strip());
    expect(find.text('Se mueven al paciente'), findsNothing);
  });
}
