import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/screens/comparador_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/nota_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/prepaciente_screen.dart';
import 'package:project_mmh/features/pacientes/domain/patient_prefill.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import '../../helpers/fake_notas_repository.dart';
import '../../helpers/fakes.dart';

/// La app real navega con go_router: el aviso al salir y el cierre de la
/// pantalla deben funcionar ahí, no solo con un `Navigator` simple.
Future<GoRouter> _pump(WidgetTester tester, FakeNotasRepository repo) async {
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
                  onPressed: () => context.push('/notas/nueva'),
                  child: const Text('abrir'),
                ),
              ),
            ),
      ),
      GoRoute(
        path: '/notas/nueva',
        builder: (context, _) => const NotaScreen(),
      ),
      GoRoute(
        path: '/notas/materiales/:id/comparar',
        builder:
            (context, state) => ComparadorScreen(
              listaId: int.parse(state.pathParameters['id']!),
            ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        notasRepositoryProvider.overrideWithValue(repo),
        imageServiceProvider.overrideWithValue(FakeImageService()),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('con go_router: escribir y volver atrás guarda y regresa', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await _pump(tester, repo);

    await tester.enterText(find.byType(TextField), 'desde go_router');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(repo.stored.single.contenido, 'desde go_router');
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('con go_router: un fallo pregunta y Salir regresa', (
    tester,
  ) async {
    final repo = FakeNotasRepository()..failNext = StateError('boom');
    await _pump(tester, repo);

    await tester.enterText(find.byType(TextField), 'sin guardar');
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Hay cambios sin guardar'), findsOneWidget);

    await tester.tap(find.text('Salir'));
    await tester.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('con go_router: borrar regresa a la pantalla anterior', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await _pump(tester, repo);

    await tester.enterText(find.byType(TextField), 'borrable');
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(repo.stored, isEmpty);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('Comparar abre la ruta del comparador y vuelve', (tester) async {
    final repo = FakeNotasRepository([
      const Nota(
        idNota: 1,
        tipo: NotaTipo.listaMateriales,
        fecha: '2026-12-01T09:00:00',
        contenido: 'Compra',
      ),
    ]);
    final router = await _pump(tester, repo);

    router.push('/notas/materiales/1/comparar');
    await tester.pumpAndSettle();
    expect(
      find.text('Necesitas al menos 2 cotizaciones para comparar.'),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ComparadorScreen), findsNothing);
  });

  group('prepaciente → paciente', () {
    Future<void> pumpPrepaciente(
      WidgetTester tester,
      FakeNotasRepository repo,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final router = GoRouter(
        routes: [
          // Como la app real: «Pacientes» vive en una rama del shell y el
          // prepaciente es una ruta raíz encima.
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => shell,
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    builder:
                        (context, _) => Scaffold(
                          body: Center(
                            child: ElevatedButton(
                              onPressed:
                                  () => context.push('/notas/prepacientes/3'),
                              child: const Text('abrir'),
                            ),
                          ),
                        ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/pacientes',
                    builder:
                        (context, _) => const Scaffold(body: Text('lista')),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder:
                            (context, s) => Scaffold(
                              body: Text('detalle ${s.pathParameters['id']}'),
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/notas/prepacientes/:id',
            builder:
                (context, s) => PrepacienteScreen(
                  notaId: int.parse(s.pathParameters['id']!),
                ),
          ),
          GoRoute(
            path: '/patient-create',
            builder: (context, s) {
              final p = s.extra as PatientPrefill;
              return Scaffold(
                body: Text(
                  'prefill:${p.nombre}|${p.telefono}|${p.informacionAdicional}'
                  '|${p.idPrepaciente}',
                ),
              );
            },
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            notasRepositoryProvider.overrideWithValue(repo),
            imageServiceProvider.overrideWithValue(FakeImageService()),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    Nota prepaciente({bool convertido = false, String? paciente}) => Nota(
      idNota: 3,
      tipo: NotaTipo.prepaciente,
      fecha: '2026-12-01T09:00:00',
      nombreContacto: 'Ana López',
      telefono: '5512345678',
      tratamientoProbable: 'Endodoncia',
      contenido: 'Tardes',
      convertido: convertido,
      idPacienteConvertido: paciente,
    );

    testWidgets('Convertir en paciente lleva los datos al formulario', (
      tester,
    ) async {
      await pumpPrepaciente(tester, FakeNotasRepository([prepaciente()]));

      await tester.ensureVisible(find.text('Convertir en paciente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Convertir en paciente'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'prefill:Ana López|5512345678|'
          'Tratamiento probable: Endodoncia\n\nTardes|3',
        ),
        findsOneWidget,
      );
    });

    testWidgets('un convertido ofrece Ver paciente y no Convertir', (
      tester,
    ) async {
      await pumpPrepaciente(
        tester,
        FakeNotasRepository([prepaciente(convertido: true, paciente: 'EXP-1')]),
      );

      expect(find.text('Convertido'), findsOneWidget);
      expect(find.text('Convertir en paciente'), findsNothing);
      await tester.ensureVisible(find.text('Ver paciente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver paciente'));
      await tester.pumpAndSettle();
      expect(find.text('detalle EXP-1'), findsOneWidget);
    });

    testWidgets('un convertido es de solo lectura y uno normal no', (
      tester,
    ) async {
      await pumpPrepaciente(
        tester,
        FakeNotasRepository([prepaciente(convertido: true, paciente: 'EXP-1')]),
      );
      expect(
        tester
            .widget<AbsorbPointer>(
              find.byKey(const ValueKey('prepaciente-campos')),
            )
            .absorbing,
        isTrue,
      );
    });

    testWidgets('un prepaciente sin convertir se puede editar', (tester) async {
      await pumpPrepaciente(tester, FakeNotasRepository([prepaciente()]));
      expect(
        tester
            .widget<AbsorbPointer>(
              find.byKey(const ValueKey('prepaciente-campos')),
            )
            .absorbing,
        isFalse,
      );
    });

    testWidgets('si el paciente ya no existe solo queda la etiqueta', (
      tester,
    ) async {
      await pumpPrepaciente(
        tester,
        FakeNotasRepository([prepaciente(convertido: true)]),
      );

      expect(find.text('Convertido'), findsOneWidget);
      expect(find.text('Ver paciente'), findsNothing);
      expect(find.text('Convertir en paciente'), findsNothing);
    });
  });
}
