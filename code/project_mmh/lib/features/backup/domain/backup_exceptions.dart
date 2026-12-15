import 'package:project_mmh/core/errors/app_exceptions.dart';

/// Error de respaldo/restauración con un mensaje apto para el usuario.
sealed class BackupException implements UserFacingException {
  const BackupException(this.message);

  @override
  final String message;

  @override
  String toString() => message;
}

/// Contraseña o clave de recuperación incorrectas.
class WrongCredentialsException extends BackupException {
  const WrongCredentialsException()
    : super('La contraseña o la clave de recuperación no es correcta.');
}

/// El archivo está dañado, incompleto o no es un respaldo de Klinik.
class CorruptBackupException extends BackupException {
  const CorruptBackupException([
    super.message = 'El archivo de respaldo está dañado o incompleto.',
  ]);
}

/// El respaldo viene de un formato o de una versión de la base más nuevos.
class UnsupportedBackupException extends BackupException {
  const UnsupportedBackupException(super.message);
}

/// La restauración falló y se devolvió todo a como estaba.
class BackupRestoreFailedException extends BackupException {
  const BackupRestoreFailedException(super.message);
}
