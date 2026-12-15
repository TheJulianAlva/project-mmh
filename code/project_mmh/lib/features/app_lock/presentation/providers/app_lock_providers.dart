import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final appAuthenticatorProvider = Provider<AppAuthenticator>(
  (ref) => LocalAuthAuthenticator(),
);

/// Se sobrescribe en `main.dart` con una sesión única por proceso.
final appLockSessionProvider = Provider<AppLockSession>(
  (ref) =>
      throw UnimplementedError('appLockSessionProvider requiere un override'),
);

/// ¿Está activado el bloqueo? (preferencia de este teléfono, no portable).
class AppLockEnabledNotifier extends StateNotifier<bool> {
  AppLockEnabledNotifier(this._prefs) : super(_prefs.getBool(key) ?? false);

  static const key = 'app_lock_enabled';
  final SharedPreferences _prefs;

  Future<void> set(bool enabled) async {
    state = enabled;
    await _prefs.setBool(key, enabled);
  }
}

final appLockEnabledProvider =
    StateNotifierProvider<AppLockEnabledNotifier, bool>(
      (ref) => AppLockEnabledNotifier(ref.watch(sharedPreferencesProvider)),
    );

/// ¿Está la app bloqueada ahora? Solo se evalúa al crear el contenedor:
/// activar o desactivar el bloqueo en Ajustes no bloquea a mitad de sesión.
class AppLockNotifier extends StateNotifier<bool> {
  AppLockNotifier(this._session, {required bool enabled})
    : super(enabled && !_session.unlocked);

  final AppLockSession _session;

  void unlock() {
    _session.unlocked = true;
    state = false;
  }
}

final appLockedProvider = StateNotifierProvider<AppLockNotifier, bool>(
  (ref) => AppLockNotifier(
    ref.watch(appLockSessionProvider),
    enabled: ref.read(appLockEnabledProvider),
  ),
);

/// Activa o desactiva el bloqueo tras autenticar al usuario.
class AppLockController {
  AppLockController(this._ref);

  final Ref _ref;

  /// Devuelve el resultado de la autenticación. El cambio se aplica solo si
  /// `outcome.passes`. Marca la sesión como desbloqueada: el usuario acaba de
  /// autenticarse y reiniciar los providers no debe bloquearlo.
  Future<AuthOutcome> setEnabled(bool enabled) async {
    final outcome = await _ref
        .read(appAuthenticatorProvider)
        .authenticate(
          'Confirma tu identidad para cambiar el bloqueo de Klinik',
        );
    if (!outcome.passes) return outcome;
    await _ref.read(appLockEnabledProvider.notifier).set(enabled);
    _ref.read(appLockSessionProvider).unlocked = true;
    return outcome;
  }
}

final appLockControllerProvider = Provider<AppLockController>(
  AppLockController.new,
);
