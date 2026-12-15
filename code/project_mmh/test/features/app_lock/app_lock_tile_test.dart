import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/widgets/app_lock_tile.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_lock_fakes.dart';

Future<SharedPreferences> pumpTile(
  WidgetTester tester, {
  required FakeAppAuthenticator auth,
  bool enabled = false,
}) async {
  SharedPreferences.setMockInitialValues({
    if (enabled) 'app_lock_enabled': true,
  });
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appLockSessionProvider.overrideWithValue(AppLockSession()),
        appAuthenticatorProvider.overrideWithValue(auth),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: AppLockTile()),
      ),
    ),
  );
  return prefs;
}

bool switchValue(WidgetTester tester) =>
    tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch)).value;

void main() {
  testWidgets('muestra el texto de ayuda y el interruptor apagado', (
    tester,
  ) async {
    await pumpTile(tester, auth: FakeAppAuthenticator());

    expect(find.text('Bloquear al abrir'), findsOneWidget);
    expect(find.textContaining('no protege nada'), findsOneWidget);
    expect(switchValue(tester), isFalse);
  });

  testWidgets('activar con éxito enciende el interruptor y guarda', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator();
    final prefs = await pumpTile(tester, auth: auth);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isTrue);
    expect(prefs.getBool('app_lock_enabled'), isTrue);
    expect(auth.reasons, hasLength(1));
  });

  testWidgets('si se cancela, no cambia y avisa', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.cancelled]);
    final prefs = await pumpTile(tester, auth: auth);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isFalse);
    expect(prefs.containsKey('app_lock_enabled'), isFalse);
    expect(find.text('Autenticación cancelada.'), findsOneWidget);
  });

  testWidgets('sin bloqueo en el teléfono se activa igual', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.notAvailable]);
    await pumpTile(tester, auth: auth);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isTrue);
  });

  testWidgets('desactivar exige autenticar; si falla, sigue activado', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator([AuthOutcome.failed]);
    await pumpTile(tester, auth: auth, enabled: true);
    expect(switchValue(tester), isTrue);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isTrue);
    expect(find.text('No se pudo verificar tu identidad.'), findsOneWidget);
  });
}
