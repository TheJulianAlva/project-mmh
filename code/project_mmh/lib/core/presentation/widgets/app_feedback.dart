import 'package:flutter/material.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';

/// Texto que ve el usuario cuando algo falla al [accion] (por ejemplo
/// "guardar"). Un [UserFacingException] muestra su propio mensaje; cualquier
/// otro error se registra en la consola de depuración y se sustituye por un
/// texto genérico, para no enseñar detalles técnicos como los de SQLite.
String friendlyError(
  Object error, {
  required String accion,
  StackTrace? stack,
}) {
  if (error is UserFacingException) return error.message;
  debugPrint('Error al $accion: $error');
  if (stack != null) debugPrintStack(stackTrace: stack);
  return 'No se pudo $accion. Intenta de nuevo.';
}

/// Aviso de éxito. Con [onUndo] ofrece "Deshacer".
/// Único lugar (junto con [showAppError]) donde se crean los `SnackBar`.
void showAppSuccess(
  BuildContext context,
  String message, {
  VoidCallback? onUndo,
}) => showAppSuccessOn(ScaffoldMessenger.of(context), message, onUndo: onUndo);

/// Como [showAppSuccess], con un `ScaffoldMessenger` capturado antes. Sirve
/// cuando el contexto puede dejar de existir (tras un `await` largo o al
/// reiniciar los providers).
void showAppSuccessOn(
  ScaffoldMessengerState messenger,
  String message, {
  VoidCallback? onUndo,
}) {
  _show(
    messenger,
    message,
    duration: Duration(seconds: onUndo == null ? 3 : 6),
    onUndo: onUndo,
  );
}

/// Aviso de error con el texto de [friendlyError].
void showAppError(
  BuildContext context,
  Object error, {
  required String accion,
}) => showAppErrorOn(ScaffoldMessenger.of(context), error, accion: accion);

/// Como [showAppError], con un `ScaffoldMessenger` capturado antes.
void showAppErrorOn(
  ScaffoldMessengerState messenger,
  Object error, {
  required String accion,
}) {
  _show(
    messenger,
    friendlyError(error, accion: accion),
    duration: const Duration(seconds: 5),
  );
}

void _show(
  ScaffoldMessengerState messenger,
  String message, {
  required Duration duration,
  VoidCallback? onUndo,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: duration,
        action:
            onUndo == null
                ? null
                : SnackBarAction(label: 'Deshacer', onPressed: onUndo),
      ),
    );
}
