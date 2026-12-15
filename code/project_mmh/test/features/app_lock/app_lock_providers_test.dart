import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_lock_fakes.dart';

void main() {
  late SharedPreferences prefs;
  late AppLockSession session;
  late FakeAppAuthenticator auth;

  Future<void> init({
    bool enabled = false,
    List<AuthOutcome> outcomes = const [],
  }) async {
    SharedPreferences.setMockInitialValues({
      if (enabled) AppLockEnabledNotifier.key: true,
    });
    prefs = await SharedPreferences.getInstance();
    session = AppLockSession();
    auth = FakeAppAuthenticator(outcomes);
  }

  /// Un contenedor nuevo con el mismo teléfono (prefs y sesión), como tras restaurar.
  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appLockSessionProvider.overrideWithValue(session),
        appAuthenticatorProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('appLockedProvider', () {
    test('con el bloqueo desactivado no bloquea', () async {
      await init();
      expect(container().read(appLockedProvider), isFalse);
    });

    test('con el bloqueo activado arranca bloqueado', () async {
      await init(enabled: true);
      expect(container().read(appLockedProvider), isTrue);
    });

    test('unlock desbloquea y marca la sesión', () async {
      await init(enabled: true);
      final c = container();
      c.read(appLockedProvider.notifier).unlock();
      expect(c.read(appLockedProvider), isFalse);
      expect(session.unlocked, isTrue);
    });

    test(
      'un contenedor nuevo con la misma sesión no vuelve a bloquear (restaurar)',
      () async {
        await init(enabled: true);
        container().read(appLockedProvider.notifier).unlock();

        expect(container().read(appLockedProvider), isFalse);
      },
    );

    test('sin desbloquear, un contenedor nuevo sigue bloqueado', () async {
      await init(enabled: true);
      container().read(appLockedProvider);
      expect(container().read(appLockedProvider), isTrue);
    });
  });

  group('AppLockController.setEnabled', () {
    test('activar con éxito guarda la preferencia y marca la sesión', () async {
      await init();
      final c = container();

      final outcome = await c.read(appLockControllerProvider).setEnabled(true);

      expect(outcome, AuthOutcome.success);
      expect(c.read(appLockEnabledProvider), isTrue);
      expect(prefs.getBool('app_lock_enabled'), isTrue);
      expect(session.unlocked, isTrue);
    });

    test(
      'activar a mitad de sesión y reiniciar providers no bloquea',
      () async {
        await init();
        await container().read(appLockControllerProvider).setEnabled(true);

        expect(container().read(appLockedProvider), isFalse);
      },
    );

    test('si se cancela, no cambia nada', () async {
      await init(outcomes: [AuthOutcome.cancelled]);
      final c = container();

      final outcome = await c.read(appLockControllerProvider).setEnabled(true);

      expect(outcome, AuthOutcome.cancelled);
      expect(c.read(appLockEnabledProvider), isFalse);
      expect(prefs.containsKey('app_lock_enabled'), isFalse);
      expect(session.unlocked, isFalse);
    });

    test('si falla o hay bloqueo por intentos, no cambia nada', () async {
      await init(outcomes: [AuthOutcome.failed, AuthOutcome.lockedOut]);
      final c = container();
      final controller = c.read(appLockControllerProvider);

      await controller.setEnabled(true);
      await controller.setEnabled(true);

      expect(c.read(appLockEnabledProvider), isFalse);
    });

    test('sin bloqueo en el teléfono se permite activar igual', () async {
      await init(outcomes: [AuthOutcome.notAvailable]);
      final c = container();

      final outcome = await c.read(appLockControllerProvider).setEnabled(true);

      expect(outcome, AuthOutcome.notAvailable);
      expect(c.read(appLockEnabledProvider), isTrue);
    });

    test('desactivar también exige autenticar', () async {
      await init(
        enabled: true,
        outcomes: [AuthOutcome.failed, AuthOutcome.success],
      );
      final c = container();
      final controller = c.read(appLockControllerProvider);

      await controller.setEnabled(false);
      expect(c.read(appLockEnabledProvider), isTrue);

      await controller.setEnabled(false);
      expect(c.read(appLockEnabledProvider), isFalse);
      expect(prefs.getBool('app_lock_enabled'), isFalse);
      expect(auth.reasons, hasLength(2));
    });
  });
}
