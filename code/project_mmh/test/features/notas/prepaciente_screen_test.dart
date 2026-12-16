import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/screens/prepaciente_screen.dart';

import '../../helpers/fake_notas_repository.dart';

const _pause = Duration(seconds: 2);

// Orden de los campos en pantalla.
const _nombre = 0;
const _telefono = 1;
const _tratamiento = 2;
const _observaciones = 3;

Nota _existing({String? telefono = '5512345678'}) => Nota(
  idNota: 3,
  tipo: NotaTipo.prepaciente,
  fecha: '2026-12-01T09:00:00',
  nombreContacto: 'Ana Pérez',
  telefono: telefono,
  tratamientoProbable: 'Limpieza',
  contenido: 'Llamar el lunes',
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
  testWidgets('escribir y borrar el nombre antes de guardar no crea nada', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const PrepacienteScreen(), repo);

    await _enter(tester, _nombre, 'Ana');
    await _enter(tester, _nombre, '');
    await _settleSave(tester);

    expect(repo.insertCount, 0);
  });

  testWidgets('con el nombre se crea una sola nota con los cuatro campos', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const PrepacienteScreen(), repo);

    await _enter(tester, _nombre, 'Ana Pérez');
    await _enter(tester, _telefono, '5512345678');
    await _enter(tester, _tratamiento, 'Limpieza');
    await _enter(tester, _observaciones, 'Llamar el lunes');
    await _settleSave(tester);

    expect(repo.insertCount, 1);
    final nota = repo.stored.single;
    expect(nota.tipo, NotaTipo.prepaciente);
    expect(nota.nombreContacto, 'Ana Pérez');
    expect(nota.telefono, '5512345678');
    expect(nota.tratamientoProbable, 'Limpieza');
    expect(nota.contenido, 'Llamar el lunes');
  });

  testWidgets('los campos vacíos se guardan como nulos', (tester) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const PrepacienteScreen(), repo);

    await _enter(tester, _nombre, 'Ana');
    await _settleSave(tester);

    final nota = repo.stored.single;
    expect(nota.telefono, isNull);
    expect(nota.tratamientoProbable, isNull);
    expect(nota.contenido, isNull);
  });

  testWidgets('teléfono sin nombre no guarda y dice qué falta', (tester) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const PrepacienteScreen(), repo);

    await _enter(tester, _telefono, '5512345678');
    await tester.pump(_pause);
    await tester.pump();

    expect(repo.insertCount, 0);
    expect(find.text('Sin guardar · falta el nombre'), findsOneWidget);

    await _enter(tester, _nombre, 'Ana');
    await _settleSave(tester);

    expect(repo.insertCount, 1);
    expect(repo.stored.single.telefono, '5512345678');
    expect(repo.stored.single.nombreContacto, 'Ana');
  });

  testWidgets(
    'uno nuevo, al guardarse, muestra su nombre y el botón de borrar',
    (tester) async {
      final repo = FakeNotasRepository();
      await pumpNotasScreen(tester, const PrepacienteScreen(), repo);
      expect(find.byIcon(Icons.delete_outline), findsNothing);

      await _enter(tester, _nombre, 'Luis');
      await _enter(tester, _telefono, '5511112222');
      await _settleSave(tester);

      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
      expect(find.text('Contactar por WhatsApp'), findsOneWidget);
    },
  );

  testWidgets('abrir uno existente muestra sus datos y el botón de WhatsApp', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_existing()]);
    await pumpNotasScreen(tester, const PrepacienteScreen(notaId: 3), repo);

    expect(find.text('Ana Pérez'), findsWidgets);
    expect(find.text('5512345678'), findsOneWidget);
    expect(find.text('Limpieza'), findsOneWidget);
    expect(find.text('Llamar el lunes'), findsOneWidget);
    expect(find.text('Contactar por WhatsApp'), findsOneWidget);
  });

  testWidgets('sin teléfono no hay botón de WhatsApp, y aparece al guardarlo', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_existing(telefono: null)]);
    await pumpNotasScreen(tester, const PrepacienteScreen(notaId: 3), repo);
    expect(find.text('Contactar por WhatsApp'), findsNothing);

    await _enter(tester, _telefono, '5598765432');
    await _settleSave(tester);

    expect(repo.stored.single.telefono, '5598765432');
    expect(find.text('Contactar por WhatsApp'), findsOneWidget);
  });

  testWidgets('editar uno existente lo actualiza sin duplicarlo', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_existing()]);
    await pumpNotasScreen(tester, const PrepacienteScreen(notaId: 3), repo);

    await _enter(tester, _tratamiento, 'Endodoncia');
    await _settleSave(tester);

    expect(repo.insertCount, 0);
    expect(repo.stored.single.tratamientoProbable, 'Endodoncia');
    expect(repo.stored.single.nombreContacto, 'Ana Pérez');
    expect(find.text('Endodoncia'), findsOneWidget, reason: 'sin reinicios');
  });

  testWidgets('se puede borrar', (tester) async {
    final repo = FakeNotasRepository([_existing()]);
    await pumpNotasScreen(tester, const PrepacienteScreen(notaId: 3), repo);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar prepaciente'), findsOneWidget);
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(repo.stored, isEmpty);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('un id inexistente muestra "Prepaciente no encontrado."', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const PrepacienteScreen(notaId: 99),
      FakeNotasRepository(),
    );

    expect(find.text('Prepaciente no encontrado.'), findsOneWidget);
  });

  testWidgets('muestra la ayuda la primera vez', (tester) async {
    await pumpNotasScreen(
      tester,
      const PrepacienteScreen(),
      FakeNotasRepository(),
    );

    expect(find.text('Prepacientes'), findsOneWidget);
  });

  testWidgets('un prepaciente nuevo sin guardar no ofrece convertir', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const PrepacienteScreen(), repo);
    expect(find.text('Convertir en paciente'), findsNothing);
  });

  testWidgets('guardar un prepaciente que se convirtió no lo desmarca', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_existing()]);
    await pumpNotasScreen(tester, const PrepacienteScreen(notaId: 3), repo);
    // Se convierte desde el formulario de paciente mientras esta pantalla
    // sigue abierta.
    repo.stored[0] = repo.stored[0].copyWith(
      convertido: true,
      idPacienteConvertido: 'EXP-1',
    );

    await _enter(tester, _observaciones, 'cambio');
    await _settleSave(tester);

    expect(repo.stored.single.contenido, 'cambio');
    expect(repo.stored.single.convertido, isTrue);
    expect(repo.stored.single.idPacienteConvertido, 'EXP-1');
  });
}
