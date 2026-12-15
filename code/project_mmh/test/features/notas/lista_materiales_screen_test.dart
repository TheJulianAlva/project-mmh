import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/screens/lista_materiales_screen.dart';

import '../../helpers/fake_notas_repository.dart';

const _pause = Duration(seconds: 2);

Nota _lista() => const Nota(
  idNota: 1,
  tipo: NotaTipo.listaMateriales,
  fecha: '2026-12-01T09:00:00',
  contenido: 'Material de endodoncia',
  items: [NotaItem(nombre: 'Limas', cantidad: 3, unidad: 'cajas')],
);

Nota _cotizacion(int idLista, String proveedor) => Nota(
  tipo: NotaTipo.cotizacion,
  fecha: '2026-12-02T09:00:00',
  proveedor: proveedor,
  idNotaRelacionada: idLista,
  items: const [NotaItem(nombre: 'Limas', cantidad: 3, precioUnitario: 10)],
);

Future<void> _name(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump();
}

Future<void> _addItem(
  WidgetTester tester,
  String nombre,
  String cantidad,
) async {
  await tester.ensureVisible(find.text('Agregar ítem'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Agregar ítem'));
  await tester.pumpAndSettle();
  final sheetFields = find.descendant(
    of: find.byType(BottomSheet),
    matching: find.byType(TextField),
  );
  await tester.enterText(sheetFields.at(0), nombre);
  await tester.enterText(sheetFields.at(1), cantidad);
  await tester.tap(
    find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Guardar'),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _settleSave(WidgetTester tester) async {
  await tester.pump(_pause);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('escribir el nombre y borrarlo no crea nada', (tester) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

    await _name(tester, 'a');
    await _name(tester, '');
    await _settleSave(tester);

    expect(repo.insertCount, 0);
  });

  testWidgets('con nombre se crea una sola lista y los ítems la actualizan', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

    await _name(tester, 'Resinas');
    await _settleSave(tester);
    expect(repo.insertCount, 1);
    expect(repo.stored.single.tipo, NotaTipo.listaMateriales);
    expect(repo.stored.single.contenido, 'Resinas');

    await _addItem(tester, 'Resina A2', '2');
    await _settleSave(tester);

    expect(repo.insertCount, 1, reason: 'nunca una segunda inserción');
    expect(repo.updateCount, 1);
    expect(repo.stored.single.items.single.nombre, 'Resina A2');
    expect(repo.stored.single.items.single.cantidad, 2);
  });

  testWidgets('un ítem sin nombre de lista no guarda y dice qué falta', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

    await _addItem(tester, 'Guantes', '1');
    await tester.pump(_pause);
    await tester.pump();

    expect(repo.insertCount, 0);
    expect(
      find.text('Sin guardar · falta el nombre de la lista'),
      findsOneWidget,
    );

    await _name(tester, 'Consumibles');
    await _settleSave(tester);
    expect(repo.stored.single.items.single.nombre, 'Guantes');
  });

  testWidgets('una lista nueva sin guardar no ofrece cotizaciones ni borrar', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(),
      FakeNotasRepository(),
    );

    expect(find.text('Agregar cotización'), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('al guardarse aparecen las cotizaciones y el borrar', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(),
      FakeNotasRepository(),
    );

    await _name(tester, 'Resinas');
    await _settleSave(tester);

    expect(find.text('Agregar cotización'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsWidgets);
  });

  testWidgets('abrir una existente muestra nombre, ítems y cotizaciones', (
    tester,
  ) async {
    final repo = FakeNotasRepository([
      _lista(),
      _cotizacion(1, 'Dental Norte'),
    ]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    expect(find.text('Material de endodoncia'), findsWidgets);
    expect(find.text('Limas'), findsOneWidget);
    expect(find.text('Dental Norte'), findsOneWidget);
    expect(find.text('Total: \$30.00'), findsOneWidget);
    expect(find.text('Agregar cotización'), findsOneWidget);
  });

  testWidgets('sin cotizaciones muestra el estado vacío', (tester) async {
    final repo = FakeNotasRepository([_lista()]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    expect(find.text('Aún no hay cotizaciones.'), findsOneWidget);
  });

  testWidgets('editar solo el nombre conserva los ítems guardados', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_lista()]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    await _name(tester, 'Endodoncia 2027');
    await _settleSave(tester);

    expect(repo.insertCount, 0);
    expect(repo.stored.single.contenido, 'Endodoncia 2027');
    expect(repo.stored.single.items.single.nombre, 'Limas');
  });

  testWidgets('borrar avisa de que se borran también sus cotizaciones', (
    tester,
  ) async {
    final repo = FakeNotasRepository([
      _lista(),
      _cotizacion(1, 'Dental Norte'),
      _cotizacion(1, 'Dental Sur'),
    ]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    expect(find.text('Eliminar lista de materiales'), findsOneWidget);
    expect(
      find.textContaining('también eliminará sus 2 cotizaciones'),
      findsOneWidget,
    );

    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(repo.stored, isEmpty);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('un id inexistente muestra "Lista no encontrada."', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 99),
      FakeNotasRepository(),
    );

    expect(find.text('Lista no encontrada.'), findsOneWidget);
  });

  testWidgets('muestra la ayuda la primera vez', (tester) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(),
      FakeNotasRepository(),
    );

    expect(find.text('Listas de materiales'), findsOneWidget);
  });
}
