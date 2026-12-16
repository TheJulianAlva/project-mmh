import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_image_strip.dart';
import 'package:project_mmh/core/presentation/widgets/app_image_viewer.dart';

import '_harness.dart';

const _imgs = [
  AppImageSource.stored('nota_images/1/a.jpg'),
  AppImageSource.stored('nota_images/1/b.jpg'),
  AppImageSource.stored('nota_images/1/c.jpg'),
];

Future<void> _open(WidgetTester t, {int initial = 0}) async {
  await t.pumpWidget(
    wrap(
      Builder(
        builder:
            (c) => ElevatedButton(
              onPressed: () => showAppImageViewer(c, _imgs, initial: initial),
              child: const Text('ver'),
            ),
      ),
    ),
  );
  await t.tap(find.text('ver'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('abre en la foto pedida con su contador', (t) async {
    await _open(t, initial: 1);
    expect(find.text('2 / 3'), findsOneWidget);
  });

  testWidgets('pagina entre fotos y actualiza el contador', (t) async {
    await _open(t);
    expect(find.text('1 / 3'), findsOneWidget);

    await t.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await t.pumpAndSettle();

    expect(find.text('2 / 3'), findsOneWidget);
  });

  testWidgets('cada foto se puede ampliar con InteractiveViewer', (t) async {
    await _open(t);
    expect(find.byType(InteractiveViewer), findsWidgets);
  });

  testWidgets('cerrar vuelve a la pantalla anterior', (t) async {
    await _open(t);
    await t.tap(find.byIcon(Icons.close));
    await t.pumpAndSettle();
    expect(find.byType(AppImageViewer), findsNothing);
    expect(find.text('ver'), findsOneWidget);
  });
}
