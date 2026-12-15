import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/features/agenda/domain/estado_asistencia.dart';
import 'package:project_mmh/features/agenda/domain/estado_tratamiento.dart';
import 'package:project_mmh/features/agenda/domain/sesion.dart';
import 'package:project_mmh/features/agenda/domain/tratamiento.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';

/// Un tratamiento a registrar: su objetivo (opcional) y el nombre escrito.
class TreatmentEntry {
  const TreatmentEntry({this.objetivo, required this.nombre});

  final Objetivo? objetivo;
  final String nombre;
}

/// Una sesión con su horario.
class SessionSlot {
  const SessionSlot({required this.inicio, required this.fin});

  final DateTime inicio;
  final DateTime fin;
}

/// Lo que el formulario de nueva cita pide registrar, sin interfaz: valida y
/// arma los `Tratamiento` y la plantilla de `Sesion` que se guardan en lote.
/// Todos los tratamientos comparten paciente, clínica y sesiones.
class AppointmentPlan {
  const AppointmentPlan({
    required this.patientId,
    required this.clinicaId,
    required this.inicio,
    this.fin,
    required this.treatments,
    this.extraSessions = const [],
  });

  final String? patientId;
  final int? clinicaId;

  /// Inicio de la sesión inicial.
  final DateTime inicio;

  /// Fin de la sesión inicial; si es nulo se usa la duración por defecto.
  final DateTime? fin;
  final List<TreatmentEntry> treatments;
  final List<SessionSlot> extraSessions;

  DateTime get _fin => fin ?? inicio.add(kDuracionSesionDefault);

  /// Primer problema que impide guardar, o `null` si todo está bien. El orden
  /// es el de los campos en pantalla.
  String? validate() {
    if (patientId == null) return 'Seleccione un paciente';
    if (clinicaId == null) return 'Seleccione una clínica';
    final names = [for (final t in treatments) t.nombre.trim()];
    if (names.every((n) => n.isEmpty)) {
      return 'Ingrese al menos un tratamiento con nombre';
    }
    if (names.any((n) => n.isEmpty)) {
      return 'Hay tratamientos sin nombre; complételos o elimínelos';
    }
    if (!_fin.isAfter(inicio)) {
      return 'La sesión inicial debe terminar después de empezar';
    }
    for (final s in extraSessions) {
      if (!s.fin.isAfter(s.inicio)) {
        return 'Cada sesión debe terminar después de empezar';
      }
    }
    return null;
  }

  /// Los tratamientos a crear (estado pendiente). Requiere un plan válido.
  List<Tratamiento> buildTratamientos(String fechaCreacion) => [
    for (final t in treatments)
      Tratamiento(
        idClinica: clinicaId!,
        idExpediente: patientId!,
        idObjetivo: t.objetivo?.idObjetivo,
        nombreTratamiento: t.nombre.trim(),
        fechaCreacion: fechaCreacion,
        estado: EstadoTratamiento.pendiente,
      ),
  ];

  /// Plantilla de sesiones compartida por todos los tratamientos. El
  /// `idTratamiento` es un marcador (0); el repositorio lo sustituye por el
  /// id real de cada tratamiento.
  List<Sesion> buildSesiones() => [
    Sesion(
      idTratamiento: 0,
      fechaInicio: inicio.toIso8601String(),
      fechaFin: _fin.toIso8601String(),
      estadoAsistencia: EstadoAsistencia.programada,
    ),
    for (final s in extraSessions)
      Sesion(
        idTratamiento: 0,
        fechaInicio: s.inicio.toIso8601String(),
        fechaFin: s.fin.toIso8601String(),
        estadoAsistencia: EstadoAsistencia.programada,
      ),
  ];

  static String successMessage(int count) =>
      count == 1
          ? 'Tratamiento creado exitosamente'
          : '$count tratamientos creados exitosamente';
}
