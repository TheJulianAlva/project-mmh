/// Resultado de pedir autenticación al sistema.
enum AuthOutcome {
  success,
  cancelled,
  failed,
  lockedOut,

  /// El teléfono no tiene con qué autenticar (sin huella, rostro ni código).
  notAvailable;

  /// `true` si se puede continuar: autenticó, o no hay nada que pedir.
  bool get passes => this == success || this == notAvailable;

  /// Mensaje para mostrar cuando no pasa.
  String get message => switch (this) {
    cancelled => 'Autenticación cancelada.',
    lockedOut => 'Demasiados intentos. Intenta de nuevo en unos minutos.',
    failed => 'No se pudo verificar tu identidad.',
    success || notAvailable => '',
  };
}
