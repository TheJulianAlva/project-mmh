import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/objetivos_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/screens/clinicas_metas_screen.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_clinicas_repositories.dart';

// Pruebas de caracterización: describen lo que hace HOY la pantalla y deben
// seguir verdes cuando sus hojas pasen a la hoja de formulario única.

late FakeClinicasRepository clinicas;
late FakeObjetivosRepository objetivos;

const _periodo = Periodo(idPeriodo: 1, nombrePeriodo: '2026-1');
const _clinica = Clinica(
  idClinica: 1,
  idPeriodo: 1,
  nombreClinica: 'Endodoncia I',
  color: '#fc4391',
);
const _objetivo = Objetivo(
  idObjetivo: 1,
  idClinica: 1,
  nombreTratamiento: 'Endodoncia',
  cantidadMeta: 5,
);

Future<void> _pump(
  WidgetTester tester, {
  bool withData = true,
  List<Periodo>? periodos,
  List<Clinica>? clinicasIniciales,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  clinicas = FakeClinicasRepository(
    periodos: periodos ?? (withData ? [_periodo] : const []),
    clinicas: clinicasIniciales ?? (withData ? [_clinica] : const []),
  );
  objetivos = FakeObjetivosRepository(withData ? [_objetivo] : const []);
  await tester.pumpWidget(
    await appHarness(
      const ClinicasMetasScreen(),
      overrides: [
        clinicasRepositoryProvider.overrideWithValue(clinicas),
        objetivosRepositoryProvider.overrideWithValue(objetivos),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Finder _field(String name) =>
    find.byWidgetPredicate((w) => w is FormBuilderTextField && w.name == name);

Future<void> _type(WidgetTester tester, String name, String text) async {
  await tester.enterText(_field(name), text);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _expandPeriodo(WidgetTester tester) async {
  // Idempotente: tocar el título alterna, así que solo si está contraído.
  if (find.text('Endodoncia I').evaluate().isEmpty) {
    await _tap(tester, find.text('2026-1'));
  }
}

Future<void> _openClinicaOptions(WidgetTester tester) async {
  await _expandPeriodo(tester);
  await _tap(tester, find.byIcon(Icons.more_horiz));
}

Future<void> _openMetas(WidgetTester tester) async {
  await _expandPeriodo(tester);
  await _tap(tester, find.text('Endodoncia I'));
}

void main() {
  group('periodos', () {
    testWidgets('sin periodos muestra el estado vacío', (tester) async {
      await _pump(tester, withData: false);

      expect(find.text('No hay periodos registrados'), findsOneWidget);
      expect(find.text('Agregar Periodo'), findsOneWidget);
    });

    testWidgets('agregar con nombre vacío muestra Requerido', (tester) async {
      await _pump(tester);

      await _tap(tester, find.text('Añadir'));
      await _tap(tester, find.text('Guardar'));

      expect(find.text('Nuevo Periodo'), findsOneWidget);
      expect(find.text('Requerido'), findsOneWidget);
      expect(clinicas.periodos, hasLength(1));
    });

    testWidgets('un nombre repetido, sin importar mayúsculas, se rechaza', (
      tester,
    ) async {
      await _pump(
        tester,
        periodos: const [Periodo(idPeriodo: 1, nombrePeriodo: 'Otoño')],
      );

      await _tap(tester, find.text('Añadir'));
      await _type(tester, 'nombre', 'OTOÑO');
      await _tap(tester, find.text('Guardar'));

      expect(find.text('Este nombre ya existe'), findsOneWidget);
      expect(clinicas.periodos, hasLength(1));
    });

    testWidgets('agregar un periodo lo crea y lo muestra', (tester) async {
      await _pump(tester);

      await _tap(tester, find.text('Añadir'));
      await _type(tester, 'nombre', '2026-2');
      await _tap(tester, find.text('Guardar'));

      expect(clinicas.periodos.map((p) => p.nombrePeriodo), [
        '2026-1',
        '2026-2',
      ]);
      expect(find.text('2026-2'), findsOneWidget);
      expect(find.text('Nuevo Periodo'), findsNothing);
    });

    testWidgets('editar un periodo cambia el nombre', (tester) async {
      await _pump(tester);

      await _tap(tester, find.byTooltip('Editar Periodo'));
      expect(find.text('Editar Periodo'), findsOneWidget);
      await _type(tester, 'nombre', '2026-A');
      await _tap(tester, find.text('Guardar'));

      expect(clinicas.periodos.single.nombrePeriodo, '2026-A');
      expect(find.text('2026-A'), findsOneWidget);
    });

    testWidgets('editar un periodo conservando su nombre no lo rechaza', (
      tester,
    ) async {
      await _pump(tester);

      await _tap(tester, find.byTooltip('Editar Periodo'));
      await _tap(tester, find.text('Guardar'));

      expect(find.text('Este nombre ya existe'), findsNothing);
      expect(find.text('Editar Periodo'), findsNothing);
    });

    testWidgets('eliminar pide confirmación; cancelar conserva el periodo', (
      tester,
    ) async {
      await _pump(tester);

      await _tap(tester, find.byTooltip('Eliminar Periodo'));
      expect(find.text('Eliminar Periodo'), findsOneWidget);
      await _tap(tester, find.text('Cancelar'));
      expect(clinicas.periodos, hasLength(1));

      await _tap(tester, find.byTooltip('Eliminar Periodo'));
      await _tap(tester, find.text('Eliminar'));
      expect(clinicas.periodos, isEmpty);
    });

    testWidgets('un error al guardar avisa y no cierra la hoja', (
      tester,
    ) async {
      await _pump(tester);
      clinicas.failNext = StateError('boom');

      await _tap(tester, find.text('Añadir'));
      await _type(tester, 'nombre', '2026-2');
      await _tap(tester, find.text('Guardar'));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Nuevo Periodo'), findsOneWidget);
      expect(clinicas.periodos, hasLength(1));
    });
  });

  group('clínicas', () {
    testWidgets('agregar una clínica con nombre y color por defecto', (
      tester,
    ) async {
      await _pump(tester, clinicasIniciales: const []);

      await _expandPeriodo(tester);
      await _tap(tester, find.text('Agregar Clínica'));
      expect(find.text('Nueva Clínica'), findsOneWidget);
      await _type(tester, 'nombre', 'Cirugía');
      await _tap(tester, find.text('Guardar'));

      final c = clinicas.clinicas.single;
      expect(c.nombreClinica, 'Cirugía');
      expect(c.horarios ?? '', isEmpty);
      expect(c.color, '#007AFF');
      expect(c.idPeriodo, 1);
      expect(find.text('Nueva Clínica'), findsNothing);
    });

    testWidgets('el menú de la clínica ofrece Editar y Eliminar', (
      tester,
    ) async {
      await _pump(tester);

      await _openClinicaOptions(tester);

      expect(find.text('Selecciona una opción'), findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Eliminar'), findsOneWidget);
    });

    testWidgets('editar una clínica cambia su nombre', (tester) async {
      await _pump(tester);

      await _openClinicaOptions(tester);
      await _tap(tester, find.text('Editar'));
      expect(find.text('Editar Clínica'), findsOneWidget);
      await _type(tester, 'nombre', 'Endodoncia II');
      await _tap(tester, find.text('Guardar'));

      expect(clinicas.clinicas.single.nombreClinica, 'Endodoncia II');
      expect(find.text('Editar Clínica'), findsNothing);
    });

    testWidgets('el nombre de otra clínica del periodo se rechaza', (
      tester,
    ) async {
      await _pump(tester);

      await _expandPeriodo(tester);
      await _tap(tester, find.text('Agregar Clínica').last);
      await _type(tester, 'nombre', 'endodoncia i');
      await _tap(tester, find.text('Guardar'));

      expect(find.text('Este nombre ya existe'), findsOneWidget);
      expect(clinicas.clinicas, hasLength(1));
    });

    testWidgets('editar una clínica conservando su nombre no la rechaza', (
      tester,
    ) async {
      await _pump(tester);

      await _openClinicaOptions(tester);
      await _tap(tester, find.text('Editar'));
      await _tap(tester, find.text('Guardar'));

      expect(find.text('Este nombre ya existe'), findsNothing);
      expect(find.text('Editar Clínica'), findsNothing);
    });

    testWidgets('un error al guardar una clínica avisa y no cierra la hoja', (
      tester,
    ) async {
      await _pump(tester, clinicasIniciales: const []);
      clinicas.failNext = StateError('boom');

      await _expandPeriodo(tester);
      await _tap(tester, find.text('Agregar Clínica'));
      await _type(tester, 'nombre', 'Cirugía');
      await _tap(tester, find.text('Guardar'));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Nueva Clínica'), findsOneWidget);
      expect(clinicas.clinicas, isEmpty);
    });

    testWidgets('eliminar una clínica pide confirmación', (tester) async {
      await _pump(tester);

      await _openClinicaOptions(tester);
      await _tap(tester, find.text('Eliminar'));
      expect(find.text('Eliminar Clínica'), findsOneWidget);
      await _tap(tester, find.text('Cancelar'));
      expect(clinicas.clinicas, hasLength(1));

      await _openClinicaOptions(tester);
      await _tap(tester, find.text('Eliminar'));
      await _tap(tester, find.text('Eliminar').last);
      expect(clinicas.clinicas, isEmpty);
    });
  });

  group('metas', () {
    testWidgets('la clínica abre sus metas con avance y meta', (tester) async {
      await _pump(tester);

      await _openMetas(tester);

      expect(find.text('Metas: Endodoncia I'), findsOneWidget);
      expect(find.text('Endodoncia'), findsOneWidget);
      expect(find.text('Meta: 5'), findsOneWidget);
      expect(find.text('0 / 5'), findsOneWidget);
    });

    testWidgets('agregar una meta', (tester) async {
      await _pump(tester);

      await _openMetas(tester);
      await _tap(tester, find.text('Agregar Meta'));
      await _type(tester, 'nombre', 'Resina');
      await _type(tester, 'meta', '3');
      await _tap(tester, find.text('Guardar'));

      expect(objetivos.objetivos.last.nombreTratamiento, 'Resina');
      expect(objetivos.objetivos.last.cantidadMeta, 3);
      expect(find.text('Nueva Meta'), findsNothing);
    });

    testWidgets('una meta de 0 se rechaza', (tester) async {
      await _pump(tester);

      await _openMetas(tester);
      await _tap(tester, find.text('Agregar Meta'));
      await _type(tester, 'nombre', 'Resina');
      await _type(tester, 'meta', '0');
      await _tap(tester, find.text('Guardar'));

      expect(find.text('Válido > 0'), findsOneWidget);
      expect(objetivos.objetivos, hasLength(1));
    });

    testWidgets('editar una meta', (tester) async {
      await _pump(tester);

      await _openMetas(tester);
      await _tap(tester, find.byIcon(Icons.edit).last);
      expect(find.text('Editar Meta'), findsOneWidget);
      await _type(tester, 'meta', '8');
      await _tap(tester, find.text('Guardar'));

      expect(objetivos.objetivos.single.cantidadMeta, 8);
    });

    testWidgets('eliminar una meta pide confirmación', (tester) async {
      await _pump(tester);

      await _openMetas(tester);
      await _tap(tester, find.byIcon(Icons.delete).last);
      expect(find.text('¿Eliminar objetivo?'), findsOneWidget);
      await _tap(tester, find.text('Eliminar'));

      expect(objetivos.objetivos, isEmpty);
    });
  });
}
