import 'package:flutter/services.dart' show MissingPluginException;
import 'package:local_auth/local_auth.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';

/// Pide autenticación al sistema. Interfaz mínima para sustituirla en tests.
abstract class AppAuthenticator {
  Future<AuthOutcome> authenticate(String reason);
}

/// Traduce el código de error de `local_auth` a un [AuthOutcome].
AuthOutcome outcomeForCode(LocalAuthExceptionCode code) => switch (code) {
  LocalAuthExceptionCode.noCredentialsSet ||
  LocalAuthExceptionCode.noBiometricHardware ||
  LocalAuthExceptionCode.noBiometricsEnrolled => AuthOutcome.notAvailable,
  LocalAuthExceptionCode.temporaryLockout ||
  LocalAuthExceptionCode.biometricLockout => AuthOutcome.lockedOut,
  LocalAuthExceptionCode.userCanceled ||
  LocalAuthExceptionCode.systemCanceled ||
  LocalAuthExceptionCode.userRequestedFallback ||
  LocalAuthExceptionCode.timeout => AuthOutcome.cancelled,
  _ => AuthOutcome.failed,
};

/// Implementación real: biometría con respaldo en el código del teléfono.
class LocalAuthAuthenticator implements AppAuthenticator {
  LocalAuthAuthenticator([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    try {
      if (!await _auth.isDeviceSupported()) return AuthOutcome.notAvailable;
      final ok = await _auth.authenticate(localizedReason: reason);
      return ok ? AuthOutcome.success : AuthOutcome.failed;
    } on LocalAuthException catch (e) {
      return outcomeForCode(e.code);
    } on MissingPluginException {
      // Plataforma sin el plugin (p. ej. escritorio): no dejar al usuario fuera.
      return AuthOutcome.notAvailable;
    }
  }
}
