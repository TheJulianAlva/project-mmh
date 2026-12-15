/// Recuerda que el usuario ya se autenticó en esta ejecución del proceso.
/// Se crea una sola vez en `main()` y se entrega a cada `ProviderContainer`,
/// de modo que reiniciar los providers (p. ej. al restaurar un respaldo) no
/// vuelva a bloquear la app.
class AppLockSession {
  bool unlocked = false;
}
