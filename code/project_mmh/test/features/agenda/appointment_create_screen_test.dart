import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';
import 'package:project_mmh/features/agenda/presentation/screens/appointment_create_screen.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/objetivos_providers.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_agenda_repository.dart';
import '../../helpers/fake_clinicas_repositories.dart';
import '../../helpers/fake_patient_repository.dart';

// Pruebas de caracterización de la pantalla de nueva cita: lo que hace HOY y
// debe seguir haciendo cuando pase a la pantalla base y al selector único.
// (Las fechas inválidas de las sesiones las cubre appointment_plan_test.)

late FakeAgendaRepository agenda;
late FakeClinicasRepository clinicas;
late FakeObjetivosRepository objetivos;

const _p1 = Periodo(idPeriodo: 1, nombrePeriodo: '2026-1');
const _p2 = Periodo(idPeriodo: 2, nombrePeriodo: '2026-2');
const _c1 = Clinica(
  idClinica: 1,
  idPeriodo: 1,
  nombreClinica: 'Endodoncia I',
  color: '#fc4391',
);
const _c2 = Clinica(
  idClinica: 2,
  idPeriodo: 2,
  nombreClinica: 'Ortodoncia I',
  color: '#007AFF',
);
const _obj = Objetivo(
  idObjetivo: 1,
  idClinica: 1,
  nombreTratamiento: 'Endodoncia',
  cantidadMeta: 5,
);
const _ana = Patient(
  idExpediente: 'EXP-001',
  nombre: 'Ana',
  primerApellido: 'López',
  edad: 30,
  sexo: 'Femenino',
);

Future<void> _pump(
  WidgetTester tester, {
  Widget screen = const AppointmentCreateScreen(),
  List<Periodo> periodos = const [_p1],
  List<Clinica> clinicasIniciales = const [_c1],
}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  agenda = FakeAgendaRepository();
  clinicas = FakeClinicasRepository(
    periodos: periodos,
    clinicas: clinicasIniciales,
  );
  objetivos = FakeObjetivosRepository([_obj]);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder:
            (context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => context.push('/cita'),
                  child: const Text('abrir'),
                ),
              ),
            ),
      ),
      GoRoute(path: '/cita', builder: (_, __) => screen),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        patientRepositoryProvider.overrideWithValue(
          FakePatientRepository([_ana]),
        ),
        clinicasRepositoryProvider.overrideWithValue(clinicas),
        objetivosRepositoryProvider.overrideWithValue(objetivos),
        agendaRepositoryProvider.overrideWithValue(agenda),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _pickPatient(WidgetTester tester) async {
  await _tap(tester, find.text('Paciente'));
  await _tap(tester, find.text('Ana López'));
}

Future<void> _pickClinica(
  WidgetTester tester, [
  String name = 'Endodoncia I',
]) async {
  await _tap(tester, find.text('Clínica'));
  await _tap(tester, find.text(name));
}

Future<void> _name(WidgetTester tester, String text, {int index = 0}) async {
  await tester.enterText(find.byType(TextField).at(index), text);
  await tester.pump();
}

Future<void> _save(WidgetTester tester) async {
  await _tap(tester, find.text('Guardar'));
}

Future<void> _fillAll(WidgetTester tester) async {
  await _pickPatient(tester);
  await _pickClinica(tester);
  await _name(tester, 'Endodoncia molar');
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('sin paciente avisa "Seleccione un paciente"', (tester) async {
    await _pump(tester);

    await _save(tester);

    expect(find.text('Seleccione un paciente'), findsOneWidget);
    expect(agenda.tratamientoBatches, isEmpty);
  });

  testWidgets('sin clínica avisa "Seleccione una clínica"', (tester) async {
    await _pump(tester);

    await _pickPatient(tester);
    await _save(tester);

    expect(find.text('Seleccione una clínica'), findsOneWidget);
  });

  testWidgets('sin nombre de tratamiento avisa', (tester) async {
    await _pump(tester);

    await _pickPatient(tester);
    await _pickClinica(tester);
    await _save(tester);

    expect(
      find.text('Ingrese al menos un tratamiento con nombre'),
      findsOneWidget,
    );
  });

  testWidgets('un tratamiento sin nombre entre varios avisa', (tester) async {
    await _pump(tester);

    await _fillAll(tester);
    await _tap(tester, find.text('Agregar otro tratamiento'));
    await _save(tester);

    expect(
      find.text('Hay tratamientos sin nombre; complételos o elimínelos'),
      findsOneWidget,
    );
    expect(agenda.tratamientoBatches, isEmpty);
  });

  testWidgets('guarda un tratamiento con una sesión y regresa', (tester) async {
    await _pump(tester);

    await _fillAll(tester);
    await _save(tester);

    final t = agenda.tratamientoBatches.single.single;
    expect(t.idExpediente, 'EXP-001');
    expect(t.idClinica, 1);
    expect(t.nombreTratamiento, 'Endodoncia molar');
    expect(t.idObjetivo, isNull);
    expect(agenda.sesionBatches.single, hasLength(1));
    expect(find.text('abrir'), findsOneWidget);
    expect(find.text('Tratamiento creado exitosamente'), findsOneWidget);
  });

  testWidgets('dos tratamientos se guardan en el mismo lote', (tester) async {
    await _pump(tester);

    await _fillAll(tester);
    await _tap(tester, find.text('Agregar otro tratamiento'));
    await _name(tester, 'Limpieza', index: 1);
    await _save(tester);

    expect(agenda.tratamientoBatches, hasLength(1));
    expect(agenda.tratamientoBatches.single.map((t) => t.nombreTratamiento), [
      'Endodoncia molar',
      'Limpieza',
    ]);
    expect(find.text('2 tratamientos creados exitosamente'), findsOneWidget);
  });

  testWidgets('elegir un objetivo prellena el nombre y lo liga', (
    tester,
  ) async {
    await _pump(tester);

    await _pickPatient(tester);
    await _pickClinica(tester);
    await _tap(tester, find.text('Objetivo'));
    await _tap(tester, find.text('Endodoncia').last);
    await _save(tester);

    final t = agenda.tratamientoBatches.single.single;
    expect(t.idObjetivo, 1);
    expect(t.nombreTratamiento, 'Endodoncia');
  });

  testWidgets('agregar y quitar una sesión adicional', (tester) async {
    await _pump(tester);

    await _fillAll(tester);
    await _tap(tester, find.text('Agregar Sesión'));
    expect(find.text('Sesión 2'), findsOneWidget);

    await _tap(tester, find.byIcon(CupertinoIcons.trash));
    expect(find.text('Sesión 2'), findsNothing);

    await _tap(tester, find.text('Agregar Sesión'));
    await _save(tester);
    expect(agenda.sesionBatches.single, hasLength(2));
  });

  testWidgets('cambiar de periodo reinicia la clínica elegida', (tester) async {
    await _pump(
      tester,
      periodos: const [_p1, _p2],
      clinicasIniciales: const [_c1, _c2],
    );

    await _pickClinica(tester);
    expect(find.text('Endodoncia I'), findsOneWidget);

    await _tap(tester, find.text('Periodo'));
    await _tap(tester, find.text('2026-2'));

    expect(find.text('Endodoncia I'), findsNothing);
    expect(find.text('Seleccionar Clínica'), findsOneWidget);
    expect(find.text('Seleccione una clínica primero'), findsOneWidget);
  });

  testWidgets('con paciente y clínica iniciales llegan preseleccionados', (
    tester,
  ) async {
    await _pump(
      tester,
      screen: const AppointmentCreateScreen(
        initialPatientId: 'EXP-001',
        initialClinicId: 1,
      ),
    );

    expect(find.text('Ana López'), findsOneWidget);
    expect(find.text('Endodoncia I'), findsOneWidget);

    await _name(tester, 'Endodoncia molar');
    await _save(tester);
    expect(agenda.tratamientoBatches.single.single.idClinica, 1);
  });

  testWidgets('no deja pasar de 6 tratamientos y avisa el límite', (
    tester,
  ) async {
    await _pump(tester);
    await _pickPatient(tester);
    await _pickClinica(tester);

    for (var i = 0; i < 5; i++) {
      await _tap(tester, find.text('Agregar otro tratamiento'));
    }
    expect(find.text('Tratamiento 6'), findsOneWidget);

    await _tap(tester, find.text('Agregar otro tratamiento'));

    expect(find.text('Límite Alcanzado'), findsOneWidget);
    await _tap(tester, find.text('OK'));
    expect(find.text('Tratamiento 7'), findsNothing);
  });

  testWidgets('no deja pasar de 12 sesiones y avisa el límite', (tester) async {
    await _pump(tester);

    for (var i = 0; i < 11; i++) {
      await _tap(tester, find.text('Agregar Sesión'));
    }
    expect(find.text('Sesión 12'), findsOneWidget);

    await _tap(tester, find.text('Agregar Sesión'));

    expect(find.text('Límite Alcanzado'), findsOneWidget);
    await _tap(tester, find.text('OK'));
    expect(find.text('Sesión 13'), findsNothing);
  });

  testWidgets('volver el objetivo a Ninguno lo quita del tratamiento', (
    tester,
  ) async {
    await _pump(tester);
    await _pickPatient(tester);
    await _pickClinica(tester);
    await _tap(tester, find.text('Objetivo'));
    await _tap(tester, find.text('Endodoncia').last);
    await _tap(tester, find.text('Objetivo'));
    await _tap(tester, find.text('Ninguno (Personalizado)').last);
    await _save(tester);

    expect(agenda.tratamientoBatches.single.single.idObjetivo, isNull);
  });

  testWidgets('con cambios sin guardar, salir pide confirmar', (tester) async {
    await _pump(tester);
    await _pickPatient(tester);
    await _pickClinica(tester);
    await _name(tester, 'Endodoncia molar');

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Hay cambios sin guardar'), findsOneWidget);
  });

  testWidgets('escribir solo el nombre cuenta como cambio sin guardar', (
    tester,
  ) async {
    await _pump(
      tester,
      screen: const AppointmentCreateScreen(
        initialPatientId: 'EXP-001',
        initialClinicId: 1,
      ),
    );

    await _name(tester, 'Endodoncia molar');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Hay cambios sin guardar'), findsOneWidget);
  });

  testWidgets('la sesión adicional empieza una semana después de la inicial', (
    tester,
  ) async {
    await _pump(
      tester,
      screen: AppointmentCreateScreen(initialDate: DateTime(2026, 12, 15, 9)),
    );

    await _tap(tester, find.text('Agregar Sesión'));
    await _tap(tester, find.text('Agregar Sesión'));

    // 15 dic + 7 = 22 dic; la tercera (segunda adicional) parte de la anterior.
    expect(find.text('mar, 22 dic 09:00'), findsOneWidget);
    expect(find.text('mar, 29 dic 09:00'), findsOneWidget);
  });

  testWidgets('un error al guardar avisa y no cierra', (tester) async {
    await _pump(tester);
    await _fillAll(tester);
    agenda.failNext = StateError('boom');

    await _save(tester);

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('abrir'), findsNothing);
    expect(agenda.tratamientoBatches, isEmpty);
  });
}
