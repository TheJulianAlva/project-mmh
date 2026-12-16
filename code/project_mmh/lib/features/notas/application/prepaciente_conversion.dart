import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/services/image_service.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/pacientes/domain/patient_prefill.dart';

String? _blankToNull(String? text) {
  final t = text?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

/// Datos del formulario de paciente a partir de un prepaciente: teléfono,
/// nombre completo en «Nombre(s)» (no se adivina el apellido) y, en
/// «Información detallada», «Tratamiento probable: X» + una línea en blanco +
/// las observaciones. Las fotos de la nota viajan como archivos por agregar.
PatientPrefill prefillFromPrepaciente(Nota nota, List<NotaImagen> fotos) {
  final tratamiento = _blankToNull(nota.tratamientoProbable);
  final observaciones = _blankToNull(nota.contenido);
  final info = [
    if (tratamiento != null) 'Tratamiento probable: $tratamiento',
    if (observaciones != null) observaciones,
  ].join('\n\n');
  return PatientPrefill(
    nombre: _blankToNull(nota.nombreContacto),
    telefono: _blankToNull(nota.telefono),
    informacionAdicional: info.isEmpty ? null : info,
    fotos: [
      for (final f in fotos) XFile(ImageService.resolveFile(f.ruta).path),
    ],
    idPrepaciente: nota.idNota,
  );
}
