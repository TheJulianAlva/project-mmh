import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/screens/nota_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notas_repository.dart';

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
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        notasRepositoryProvider.overrideWithValue(repo),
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
}
