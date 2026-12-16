import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/objetivos_providers.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_agenda_repository.dart';
import '../../helpers/fake_clinicas_repositories.dart';
import '../../helpers/fake_patient_repository.dart';

// Caracterización del dashboard: lo que muestra y hace HOY, antes de partir la
// pantalla en widgets con nombre y de sustituir su selector y su aviso por las
// piezas compartidas.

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
  idPeriodo: 1,
  nombreClinica: 'Operatoria',
  color: '#007AFF',
);
const _c3 = Clinica(
  idClinica: 3,
  idPeriodo: 2,
  nombreClinica: 'Ortodoncia I',
  color: '#34C759',
);
const _o1 = Objetivo(
  idObjetivo: 1,
  idClinica: 1,
  nombreTratamiento: 'Endodoncia molar',
  cantidadMeta: 4,
  cantidadActual: 1,
);
const _o2 = Objetivo(
  idObjetivo: 2,
  idClinica: 1,
  nombreTratamiento: 'Limpieza',
  cantidadMeta: 2,
  cantidadActual: 2,
);
const _o3 = Objetivo(
  idObjetivo: 3,
  idClinica: 2,
  nombreTratamiento: 'Resina',
  cantidadMeta: 6,
  cantidadActual: 3,
);

late ProviderContainer container;
String? lastRoute;

Future<void> _pump(
  WidgetTester tester, {
  List<Periodo> periodos = const [],
  List<Clinica> clinicas = const [],
  List<Objetivo> objetivos = const [],
  int? lastPeriod,
}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    if (lastPeriod != null) 'last_viewed_period_id': lastPeriod,
  });
  final prefs = await SharedPreferences.getInstance();
  lastRoute = null;
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => const DashboardScreen()),
      GoRoute(
        path: '/:any(.*)',
        builder: (_, state) {
          lastRoute = state.uri.toString();
          return Scaffold(body: Text('ruta ${state.uri}'));
        },
      ),
    ],
  );
  container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      patientRepositoryProvider.overrideWithValue(FakePatientRepository()),
      agendaRepositoryProvider.overrideWithValue(
        FakeAgendaRepository()..allClinicas = clinicas,
      ),
      clinicasRepositoryProvider.overrideWithValue(
        FakeClinicasRepository(periodos: periodos, clinicas: clinicas),
      ),
      objetivosRepositoryProvider.overrideWithValue(
        FakeObjetivosRepository(objetivos),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin periodos muestra el estado vacío y lleva a configurar', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('No hay periodos configurados.'), findsOneWidget);
    await tester.tap(find.text('Configurar Clínicas'));
    await tester.pumpAndSettle();
    expect(lastRoute, '/settings/clinicas-metas');
  });

  testWidgets('con periodo y clínicas muestra periodo, clínicas y metas', (
    tester,
  ) async {
    await _pump(
      tester,
      periodos: const [_p1, _p2],
      clinicas: const [_c1, _c2, _c3],
      objetivos: const [_o1, _o2, _o3],
      lastPeriod: 1,
    );

    expect(find.text('Periodo Actual'), findsOneWidget);
    expect(find.text('2026-1'), findsOneWidget);
    expect(find.text('Endodoncia I'), findsOneWidget);
    expect(find.text('Operatoria'), findsOneWidget);
    expect(find.text('Ortodoncia I'), findsNothing);
    // La primera clínica queda activa y se ven sus metas.
    expect(container.read(activeClinicIdProvider), 1);
    expect(find.text('Progreso de Metas'), findsOneWidget);
    expect(find.text('Endodoncia molar'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget); // meta cumplida
    expect(find.text('Resina'), findsNothing);
  });

  testWidgets('tocar una clínica la marca activa y cambia las metas', (
    tester,
  ) async {
    await _pump(
      tester,
      periodos: const [_p1],
      clinicas: const [_c1, _c2],
      objetivos: const [_o1, _o2, _o3],
      lastPeriod: 1,
    );

    await tester.tap(find.text('Operatoria'));
    await tester.pumpAndSettle();

    expect(container.read(activeClinicIdProvider), 2);
    expect(find.text('Resina'), findsOneWidget);
    expect(find.text('3 / 6'), findsOneWidget);
    expect(find.text('Endodoncia molar'), findsNothing);
  });

  testWidgets(
    'cambiar de periodo actualiza las clínicas y reinicia la activa',
    (tester) async {
      await _pump(
        tester,
        periodos: const [_p1, _p2],
        clinicas: const [_c1, _c2, _c3],
        objetivos: const [_o1],
        lastPeriod: 1,
      );

      await tester.tap(find.text('2026-1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2026-2'));
      await tester.pumpAndSettle();

      expect(container.read(lastViewedPeriodIdProvider), 2);
      expect(find.text('Ortodoncia I'), findsOneWidget);
      expect(find.text('Endodoncia I'), findsNothing);
      expect(container.read(activeClinicIdProvider), 3);
    },
  );

  testWidgets('al cambiar a un periodo sin clínicas no queda ninguna activa', (
    tester,
  ) async {
    await _pump(
      tester,
      periodos: const [_p1, _p2],
      clinicas: const [_c1],
      objetivos: const [_o1],
      lastPeriod: 1,
    );
    expect(container.read(activeClinicIdProvider), 1);

    await tester.tap(find.text('2026-1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026-2'));
    await tester.pumpAndSettle();

    expect(container.read(activeClinicIdProvider), isNull);
    expect(
      find.text('Selecciona una clínica para ver el progreso.'),
      findsOneWidget,
    );
  });

  testWidgets('un periodo sin clínicas ofrece agregar una', (tester) async {
    await _pump(tester, periodos: const [_p1], lastPeriod: 1);

    expect(find.text('No hay clínicas en este periodo'), findsOneWidget);
    await tester.tap(find.text('Agregar Clínica'));
    await tester.pumpAndSettle();
    expect(lastRoute, '/settings/clinicas-metas');
  });

  testWidgets('sin periodo guardado se queda con el primero', (tester) async {
    await _pump(tester, periodos: const [_p1, _p2], clinicas: const [_c1]);

    expect(container.read(lastViewedPeriodIdProvider), 1);
    expect(find.text('2026-1'), findsOneWidget);
  });

  testWidgets('una clínica sin metas lo dice', (tester) async {
    await _pump(
      tester,
      periodos: const [_p1],
      clinicas: const [_c1],
      lastPeriod: 1,
    );

    expect(
      find.text('No hay metas definidas para esta clínica.'),
      findsOneWidget,
    );
  });

  group('accesos directos', () {
    testWidgets('cada acceso lleva a su ruta', (tester) async {
      await _pump(
        tester,
        periodos: const [_p1],
        clinicas: const [_c1],
        lastPeriod: 1,
      );

      for (final (label, route) in [
        ('Nuevo Paciente', '/patient-create'),
        ('Diagnóstico Pulpar', '/diagnosis'),
        ('Nota Rápida', '/notas/nueva'),
        ('Notas y Listas', '/notas'),
        ('Agregar Tratamiento', '/treatment-create'),
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        // «Agregar Tratamiento» espera a que carguen las clínicas.
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        expect(lastRoute, route, reason: label);
        container.read(activeClinicIdProvider); // sigue vivo
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('con la lista de clínicas vacía avisa y no navega', (
      tester,
    ) async {
      await _pump(tester, periodos: const [_p1], lastPeriod: 1);
      // Sin que otra pantalla mantenga viva la lista de clínicas: el toque
      // espera a que cargue y recién entonces decide.
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Agregar Tratamiento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar Tratamiento'));
      await tester.pumpAndSettle();

      expect(find.text('Sin Clínicas'), findsOneWidget);
      expect(lastRoute, isNull);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Sin Clínicas'), findsNothing);
    });
  });
}
