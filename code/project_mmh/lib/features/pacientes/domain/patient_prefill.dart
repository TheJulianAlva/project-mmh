import 'package:image_picker/image_picker.dart';

/// Datos con los que se abre el formulario de un paciente nuevo, por ejemplo
/// al convertir un prepaciente. Se siembran una sola vez.
class PatientPrefill {
  const PatientPrefill({
    this.nombre,
    this.telefono,
    this.informacionAdicional,
    this.fotos = const [],
    this.idPrepaciente,
  });

  final String? nombre;
  final String? telefono;
  final String? informacionAdicional;

  /// Fotos que se presentan como recién agregadas; el guardado del paciente
  /// las copia bajo su expediente.
  final List<XFile> fotos;

  /// De qué prepaciente viene: al guardar al paciente se marca como convertido.
  final int? idPrepaciente;
}
