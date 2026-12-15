/// Excepción cuyo [message] está escrito para el usuario y puede mostrarse
/// tal cual. Cualquier otro error se considera interno y se muestra con un
/// texto genérico (ver `friendlyError`).
abstract interface class UserFacingException implements Exception {
  String get message;
}

/// Error de la app con un mensaje apto para el usuario.
class AppException implements UserFacingException {
  const AppException(this.message);

  @override
  final String message;

  @override
  String toString() => message;
}
