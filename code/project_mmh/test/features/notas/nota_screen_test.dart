import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/screens/nota_screen.dart';

import '../../helpers/fake_notas_repository.dart';

const _pause = Duration(seconds: 2);

Nota _existing() => const Nota(
  idNota: 5,
  tipo: NotaTipo.general,
  contenido: 'ya escrita',
  fecha: '2026-12-01T09:00:00',
);

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
}

void main() {
  testWidgets('una nota nueva no se guarda hasta que se escribe algo', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const NotaScreen(), repo);

    await tester.pump(_pause);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(repo.insertCount, 0);
    expect(repo.stored, isEmpty);
  });

  testWidgets('escribir y borrarlo todo antes de guardar no crea la nota', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const NotaScreen(), repo);

    await _type(tester, 'a');
    await _type(tester, '   ');
    await tester.pump(_pause);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(repo.insertCount, 0);
  });

  testWidgets('vaciar una nota que ya existe la guarda vacía, no la borra', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_existing()]);
    await pumpNotasScreen(tester, const NotaScreen(notaId: 5), repo);

    await _type(tester, '');
    await tester.pump(_pause);
    await tester.pumpAndSettle();

    expect(repo.stored, hasLength(1));
    expect(repo.stored.single.contenido, '');
  });

  testWidgets('escribir crea una sola nota y seguir escribiendo la actualiza', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const NotaScreen(), repo);

    await _type(tester, 'hola');
    await tester.pump(_pause);
    await tester.pump();
    expect(repo.insertCount, 1);
    expect(repo.stored.single.contenido, 'hola');
    expect(repo.stored.single.tipo, NotaTipo.general);

    await _type(tester, 'hola mundo');
    await tester.pump(_pause);
    await tester.pump();

    expect(repo.insertCount, 1, reason: 'nunca una segunda inserción');
    expect(repo.updateCount, 1);
    expect(repo.stored.single.contenido, 'hola mundo');
  });

  testWidgets('salir de inmediato guarda lo escrito', (tester) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const NotaScreen(), repo);

    await _type(tester, 'urgente');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(repo.stored.single.contenido, 'urgente');
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('una nota nueva ya guardada se puede borrar', (tester) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const NotaScreen(), repo);
    expect(find.byIcon(Icons.delete_outline), findsNothing);

    await _type(tester, 'hola');
    await tester.pump(_pause);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(repo.stored, isEmpty);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('abrir una nota existente muestra su contenido', (tester) async {
    final repo = FakeNotasRepository([_existing()]);
    await pumpNotasScreen(tester, const NotaScreen(notaId: 5), repo);

    expect(find.text('ya escrita'), findsOneWidget);
  });

  testWidgets('editar una nota existente la actualiza sin duplicarla', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_existing()]);
    await pumpNotasScreen(tester, const NotaScreen(notaId: 5), repo);

    await _type(tester, 'cambiada');
    await tester.pump(_pause);
    await tester.pumpAndSettle();

    expect(repo.insertCount, 0);
    expect(repo.stored.single.contenido, 'cambiada');
    expect(repo.stored.single.fecha, '2026-12-01T09:00:00');
    expect(find.text('cambiada'), findsOneWidget, reason: 'sin reinicios');
  });

  testWidgets('un id inexistente muestra "Nota no encontrada."', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const NotaScreen(notaId: 99),
      FakeNotasRepository(),
    );

    expect(find.text('Nota no encontrada.'), findsOneWidget);
  });

  testWidgets(
    'si falla la base se conserva el texto y se avisa sin tecnicismos',
    (tester) async {
      final repo =
          FakeNotasRepository()..failNext = StateError('SqliteException');
      await pumpNotasScreen(tester, const NotaScreen(), repo);

      await _type(tester, 'importante');
      await tester.pump(_pause);
      await tester.pump();

      expect(find.text('Sin guardar · Reintentar'), findsOneWidget);
      expect(find.text('importante'), findsOneWidget);
      expect(find.textContaining('Sqlite'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.text('Sin guardar · Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(repo.stored.single.contenido, 'importante');
    },
  );

  testWidgets('muestra la ayuda la primera vez', (tester) async {
    await pumpNotasScreen(tester, const NotaScreen(), FakeNotasRepository());

    expect(find.text('Notas rápidas'), findsOneWidget);
  });
}
