import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';

void main() {
  group('outcomeForCode', () {
    test('sin credenciales ni hardware: no disponible', () {
      for (final code in [
        LocalAuthExceptionCode.noCredentialsSet,
        LocalAuthExceptionCode.noBiometricHardware,
        LocalAuthExceptionCode.noBiometricsEnrolled,
      ]) {
        expect(outcomeForCode(code), AuthOutcome.notAvailable, reason: '$code');
      }
    });

    test('demasiados intentos: bloqueado', () {
      expect(
        outcomeForCode(LocalAuthExceptionCode.temporaryLockout),
        AuthOutcome.lockedOut,
      );
      expect(
        outcomeForCode(LocalAuthExceptionCode.biometricLockout),
        AuthOutcome.lockedOut,
      );
    });

    test('cancelaciones del usuario o del sistema: cancelado', () {
      for (final code in [
        LocalAuthExceptionCode.userCanceled,
        LocalAuthExceptionCode.systemCanceled,
        LocalAuthExceptionCode.userRequestedFallback,
        LocalAuthExceptionCode.timeout,
      ]) {
        expect(outcomeForCode(code), AuthOutcome.cancelled, reason: '$code');
      }
    });

    test('cualquier otro código: fallo', () {
      expect(
        outcomeForCode(LocalAuthExceptionCode.deviceError),
        AuthOutcome.failed,
      );
    });
  });

  group('AuthOutcome', () {
    test('solo success y notAvailable dejan pasar', () {
      expect(AuthOutcome.success.passes, isTrue);
      expect(AuthOutcome.notAvailable.passes, isTrue);
      expect(AuthOutcome.cancelled.passes, isFalse);
      expect(AuthOutcome.failed.passes, isFalse);
      expect(AuthOutcome.lockedOut.passes, isFalse);
    });

    test('los que no pasan tienen mensaje para el usuario', () {
      expect(AuthOutcome.cancelled.message, 'Autenticación cancelada.');
      expect(AuthOutcome.failed.message, 'No se pudo verificar tu identidad.');
      expect(
        AuthOutcome.lockedOut.message,
        'Demasiados intentos. Intenta de nuevo en unos minutos.',
      );
    });
  });
}
