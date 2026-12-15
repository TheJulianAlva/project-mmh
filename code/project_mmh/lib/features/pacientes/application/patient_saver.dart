import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/services/image_service.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

/// Lo que el formulario de paciente entrega para guardar: los valores de los
/// campos y el estado de las imágenes (nuevas, conservadas y quitadas).
class PatientDraft {
  const PatientDraft({
    required this.values,
    this.added = const [],
    this.kept = const [],
    this.removed = const [],
  });

  /// Valores de los campos tal como salen de `FormBuilder` (`edad` es texto).
  final Map<String, dynamic> values;
  final List<XFile> added;
  final List<String> kept;
  final List<String> removed;
}

/// Guarda un paciente con sus imágenes, sin interfaz. Si algo falla, deja el
/// disco como estaba (borra las imágenes nuevas ya copiadas) y relanza.
class PatientSaver {
  PatientSaver({required this.notifier, required this.images});

  final PatientsNotifier notifier;
  final ImageService images;

  /// Texto obligatorio sin espacios sobrantes.
  static String _req(Object? v) => (v as String).trim();

  /// Texto opcional: sin espacios sobrantes y `null` si queda vacío, para que
  /// "sin teléfono" sea siempre `null` y no una cadena vacía.
  static String? _opt(Object? v) {
    final t = (v as String?)?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  /// Crea al paciente; devuelve su expediente.
  Future<String> create(PatientDraft draft) async {
    final id = _req(draft.values['id_expediente']);
    final saved = <String>[];
    try {
      for (final image in draft.added) {
        saved.add(await images.saveImage(image, id));
      }
      final patient = Patient(
        idExpediente: id,
        nombre: _req(draft.values['nombre']),
        primerApellido: _req(draft.values['primer_apellido']),
        segundoApellido: _opt(draft.values['segundo_apellido']),
        edad: int.parse(draft.values['edad']),
        sexo: draft.values['sexo'],
        telefono: _opt(draft.values['telefono']),
        padecimientoRelevante: _opt(draft.values['padecimiento_relevante']),
        informacionAdicional: _opt(draft.values['informacion_adicional']),
        imagenesPaths: [...draft.kept, ...saved],
      );
      await notifier.addPatient(patient);
      return id;
    } catch (_) {
      await _rollback(saved);
      rethrow;
    }
  }

  /// Actualiza a [original]; devuelve su expediente final (puede haber
  /// cambiado).
  ///
  /// Las imágenes quitadas se borran del disco ANTES de actualizar: un cambio
  /// de expediente renombra la carpeta y las rutas viejas dejan de resolver.
  /// Las nuevas se guardan bajo el expediente anterior porque el repositorio
  /// renombra la carpeta y reescribe las rutas al cambiarlo.
  Future<String> update(Patient original, PatientDraft draft) async {
    final oldId = original.idExpediente;
    final newId = _req(draft.values['id_expediente']);
    for (final path in draft.removed) {
      await images.deleteImage(path);
    }
    final saved = <String>[];
    try {
      for (final image in draft.added) {
        saved.add(await images.saveImage(image, oldId));
      }
      final updated = original.copyWith(
        idExpediente: newId,
        nombre: _req(draft.values['nombre']),
        primerApellido: _req(draft.values['primer_apellido']),
        segundoApellido: _opt(draft.values['segundo_apellido']),
        edad: int.parse(draft.values['edad']),
        sexo: draft.values['sexo'],
        telefono: _opt(draft.values['telefono']),
        padecimientoRelevante: _opt(draft.values['padecimiento_relevante']),
        informacionAdicional: _opt(draft.values['informacion_adicional']),
        imagenesPaths: [...draft.kept, ...saved],
      );
      if (newId != oldId) {
        await notifier.updatePatientId(oldId, updated);
      } else {
        await notifier.updatePatient(updated);
      }
      return newId;
    } catch (_) {
      await _rollback(saved);
      rethrow;
    }
  }

  Future<void> _rollback(List<String> saved) async {
    for (final path in saved) {
      await images.deleteImage(path);
    }
  }
}
