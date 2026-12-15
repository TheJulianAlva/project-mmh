import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/widgets/app_lock_gate.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_lock_fakes.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  required bool enabled,
  required AppAuthenticator auth,
  AppLockSession? session,
}) async {
  SharedPreferences.setMockInitialValues({
    if (enabled) 'app_lock_enabled': true,
  });
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appLockSessionProvider.overrideWithValue(session ?? AppLockSession()),
        appAuthenticatorProvider.overrideWithValue(auth),
      ],
      // Igual que en main.dart: la compuerta envuelve al router.
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => AppLockGate(child: child!),
        home: const Scaffold(body: Text('contenido')),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'con el bloqueo desactivado muestra el contenido sin autenticar',
    (tester) async {
      final auth = FakeAppAuthenticator();
      await pumpApp(tester, enabled: false, auth: auth);
      await tester.pumpAndSettle();

      expect(find.text('contenido'), findsOneWidget);
      expect(auth.reasons, isEmpty);
    },
  );

  testWidgets('bloqueada: no construye el contenido hasta autenticar', (
    tester,
  ) async {
    final auth = PendingAuthenticator();
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pump();
    await tester.pump();

    expect(find.text('Klinik está bloqueada'), findsOneWidget);
    expect(find.text('contenido'), findsNothing);

    auth.complete(AuthOutcome.success);
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
    expect(find.text('Klinik está bloqueada'), findsNothing);
  });

  testWidgets('pide autenticación sola al aparecer', (tester) async {
    final auth = FakeAppAuthenticator();
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(auth.reasons, ['Desbloquea Klinik para ver tus datos']);
  });

  testWidgets('si se cancela, muestra el mensaje y permite reintentar', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator([AuthOutcome.cancelled]);
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(find.text('Autenticación cancelada.'), findsOneWidget);
    expect(find.text('contenido'), findsNothing);

    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
    expect(auth.reasons, hasLength(2));
  });

  testWidgets('si el sistema bloquea por intentos, lo dice', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.lockedOut]);
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(
      find.text('Demasiados intentos. Intenta de nuevo en unos minutos.'),
      findsOneWidget,
    );
  });

  testWidgets('sin bloqueo en el teléfono se desbloquea sola', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.notAvailable]);
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
  });

  testWidgets('con la sesión ya desbloqueada no vuelve a pedir', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator();
    await pumpApp(
      tester,
      enabled: true,
      auth: auth,
      session: AppLockSession()..unlocked = true,
    );
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
    expect(auth.reasons, isEmpty);
  });
}
