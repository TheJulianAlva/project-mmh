// Validadores compartidos de formularios. Fuente única: ningún campo
// obligatorio acepta solo espacios.

/// Mensaje de un campo obligatorio vacío.
const String kMensajeRequerido = 'Requerido';

/// Campo de texto obligatorio: no vale vacío ni solo espacios.
String? requiredText(String? value, {String message = kMensajeRequerido}) =>
    (value == null || value.trim().isEmpty) ? message : null;

/// Campo obligatorio de cualquier tipo (p. ej. un selector): no vale nulo.
String? requiredValue(Object? value, {String message = kMensajeRequerido}) =>
    value == null ? message : null;

/// Texto recortado; `null` si queda vacío. Para guardar campos opcionales.
String? trimmedOrNull(String? value) {
  final t = value?.trim();
  return (t == null || t.isEmpty) ? null : t;
}
