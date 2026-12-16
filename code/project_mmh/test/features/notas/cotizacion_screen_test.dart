import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/screens/cotizacion_screen.dart';

import '../../helpers/fake_notas_repository.dart';

const _pause = Duration(seconds: 2);

// Campos de la pantalla: 0 = proveedor, 1.. = precio de cada ítem.
const _proveedor = 0;
const _precio1 = 1;
const _precio2 = 2;

Nota _lista() => const Nota(
  idNota: 1,
  tipo: NotaTipo.listaMateriales,
  fecha: '2026-12-01T09:00:00',
  contenido: 'Endodoncia',
  items: [
    NotaItem(nombre: 'Limas', cantidad: 3, unidad: 'cajas', precioUnitario: 99),
    NotaItem(nombre: 'Gutapercha', cantidad: 2),
  ],
);

Nota _cotizacion() => const Nota(
  idNota: 2,
  tipo: NotaTipo.cotizacion,
  fecha: '2026-12-02T09:00:00',
  proveedor: 'Dental Norte',
  idNotaRelacionada: 1,
  items: [
    NotaItem(nombre: 'Limas', cantidad: 3, precioUnitario: 10),
    NotaItem(nombre: 'Gutapercha', cantidad: 2, precioUnitario: 5),
  ],
);

Future<void> _enter(WidgetTester tester, int field, String text) async {
  await tester.enterText(find.byType(TextField).at(field), text);
  await tester.pump();
}

Future<void> _settleSave(WidgetTester tester) async {
  await tester.pump(_pause);
  await tester.pumpAndSettle();
}

void main() {
  group('nueva, desde una lista', () {
    testWidgets(
      'parte de los ítems de la lista y sin tocar nada no se guarda',
      (tester) async {
        final repo = FakeNotasRepository([_lista()]);
        await pumpNotasScreen(tester, const CotizacionScreen(listaId: 1), repo);

        expect(find.text('Limas'), findsOneWidget);
        expect(find.text('Gutapercha'), findsOneWidget);

        await tester.pump(_pause);
        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(repo.insertCount, 0);
      },
    );

    testWidgets('el proveedor crea una sola cotización ligada a la lista', (
      tester,
    ) async {
      final repo = FakeNotasRepository([_lista()]);
      await pumpNotasScreen(tester, const CotizacionScreen(listaId: 1), repo);

      await _enter(tester, _proveedor, 'Dental Norte');
      await _settleSave(tester);

      expect(repo.insertCount, 1);
      final c = repo.stored.last;
      expect(c.tipo, NotaTipo.cotizacion);
      expect(c.idNotaRelacionada, 1);
      expect(c.proveedor, 'Dental Norte');
      expect(c.items.map((i) => i.nombre), ['Limas', 'Gutapercha']);
      expect(
        c.items.every((i) => i.precioUnitario == null),
        isTrue,
        reason: 'la siembra no copia los precios de la lista',
      );
    });

    testWidgets(
      'la cotización nueva conserva los ids de los ítems de la lista',
      (tester) async {
        final repo = FakeNotasRepository([
          const Nota(
            idNota: 1,
            tipo: NotaTipo.listaMateriales,
            fecha: '2026-12-01T09:00:00',
            contenido: 'Endodoncia',
            items: [
              NotaItem(id: 'i1', nombre: 'Limas', cantidad: 3),
              NotaItem(id: 'i2', nombre: 'Gutapercha', cantidad: 2),
            ],
          ),
        ]);
        await pumpNotasScreen(tester, const CotizacionScreen(listaId: 1), repo);

        await _enter(tester, _proveedor, 'Dental Norte');
        await _settleSave(tester);

        final saved = repo.stored.last;
        expect(saved.items.map((i) => i.id), ['i1', 'i2']);
      },
    );

    testWidgets('un precio sin proveedor no guarda y dice qué falta', (
      tester,
    ) async {
      final repo = FakeNotasRepository([_lista()]);
      await pumpNotasScreen(tester, const CotizacionScreen(listaId: 1), repo);

      await _enter(tester, _precio1, '12.5');
      await tester.pump(_pause);
      await tester.pump();

      expect(repo.insertCount, 0);
      expect(find.text('Sin guardar · falta el proveedor'), findsOneWidget);

      await _enter(tester, _proveedor, 'Dental Sur');
      await _settleSave(tester);
      expect(repo.stored.last.items.first.precioUnitario, 12.5);
    });

    testWidgets('seguir poniendo precios actualiza la misma cotización', (
      tester,
    ) async {
      final repo = FakeNotasRepository([_lista()]);
      await pumpNotasScreen(tester, const CotizacionScreen(listaId: 1), repo);

      await _enter(tester, _proveedor, 'Dental Norte');
      await _settleSave(tester);
      await _enter(tester, _precio1, '10');
      await _enter(tester, _precio2, '5');
      await _settleSave(tester);

      expect(repo.insertCount, 1, reason: 'nunca una segunda inserción');
      final prices = repo.stored.last.items.map((i) => i.precioUnitario);
      expect(prices, [10.0, 5.0]);
    });

    testWidgets('una lista inexistente muestra "Lista no encontrada."', (
      tester,
    ) async {
      await pumpNotasScreen(
        tester,
        const CotizacionScreen(listaId: 99),
        FakeNotasRepository(),
      );

      expect(find.text('Lista no encontrada.'), findsOneWidget);
    });
  });

  group('existente', () {
    testWidgets('muestra el proveedor y los ítems guardados, sin re-sembrar', (
      tester,
    ) async {
      final repo = FakeNotasRepository([_lista(), _cotizacion()]);
      await pumpNotasScreen(
        tester,
        const CotizacionScreen(cotizacionId: 2),
        repo,
      );

      expect(find.text('Dental Norte'), findsWidgets);
      expect(find.text('10.0'), findsOneWidget); // no los 99 de la lista
    });

    testWidgets('editar un precio la actualiza sin duplicarla', (tester) async {
      final repo = FakeNotasRepository([_lista(), _cotizacion()]);
      await pumpNotasScreen(
        tester,
        const CotizacionScreen(cotizacionId: 2),
        repo,
      );

      await _enter(tester, _precio1, '12');
      await _settleSave(tester);

      expect(repo.insertCount, 0);
      expect(repo.stored.last.items.first.precioUnitario, 12.0);
      expect(repo.stored.last.items.last.precioUnitario, 5.0);
    });

    testWidgets('cambiar solo el proveedor conserva los ítems', (tester) async {
      final repo = FakeNotasRepository([_lista(), _cotizacion()]);
      await pumpNotasScreen(
        tester,
        const CotizacionScreen(cotizacionId: 2),
        repo,
      );

      await _enter(tester, _proveedor, 'Dental Centro');
      await _settleSave(tester);

      final c = repo.stored.last;
      expect(c.proveedor, 'Dental Centro');
      expect(c.items, hasLength(2));
    });

    testWidgets('se puede borrar', (tester) async {
      final repo = FakeNotasRepository([_lista(), _cotizacion()]);
      await pumpNotasScreen(
        tester,
        const CotizacionScreen(cotizacionId: 2),
        repo,
      );

      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      expect(find.text('Eliminar cotización'), findsOneWidget);
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();

      expect(repo.stored.map((n) => n.idNota), [1], reason: 'queda la lista');
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('un id inexistente muestra "Cotización no encontrada."', (
      tester,
    ) async {
      await pumpNotasScreen(
        tester,
        const CotizacionScreen(cotizacionId: 99),
        FakeNotasRepository(),
      );

      expect(find.text('Cotización no encontrada.'), findsOneWidget);
    });
  });

  testWidgets('muestra la ayuda la primera vez', (tester) async {
    await pumpNotasScreen(
      tester,
      const CotizacionScreen(listaId: 1),
      FakeNotasRepository([_lista()]),
    );

    expect(find.text('Cotizaciones'), findsOneWidget);
  });
}
