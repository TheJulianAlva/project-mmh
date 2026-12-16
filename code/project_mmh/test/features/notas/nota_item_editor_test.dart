import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/presentation/widgets/nota_item_editor.dart';

import '../../helpers/app_harness.dart';

Future<List<NotaItem>> _pump(
  WidgetTester tester,
  List<NotaItem> initial,
  void Function(List<NotaItem>) onChanged,
) async {
  await tester.pumpWidget(
    await appHarness(
      Scaffold(
        body: SingleChildScrollView(
          child: NotaItemEditor(initialItems: initial, onChanged: onChanged),
        ),
      ),
    ),
  );
  return initial;
}

void main() {
  testWidgets('un ítem nuevo recibe un id', (tester) async {
    List<NotaItem> last = [];
    await _pump(tester, const [], (l) => last = l);

    await tester.tap(find.text('Agregar ítem'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Guantes');
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(last.single.nombre, 'Guantes');
    expect(last.single.id, isNotEmpty);
  });

  testWidgets('editar un ítem conserva su id', (tester) async {
    List<NotaItem> last = [];
    await _pump(tester, const [
      NotaItem(id: 'fijo', nombre: 'Resina', cantidad: 1),
    ], (l) => last = l);

    await tester.tap(find.text('Resina'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Resina A2');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(last.single.nombre, 'Resina A2');
    expect(last.single.id, 'fijo');
  });
}
