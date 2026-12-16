import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/agenda/data/repositories/agenda_repository.dart';
import 'package:project_mmh/features/agenda/domain/sesion.dart';
import 'package:project_mmh/features/agenda/domain/tratamiento.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';

/// Agenda en memoria para pruebas de pantalla: solo registra los lotes que se
/// piden crear. `failNext` hace fallar el siguiente una sola vez.
class FakeAgendaRepository extends Fake implements AgendaRepository {
  final List<List<Tratamiento>> tratamientoBatches = [];
  final List<List<Sesion>> sesionBatches = [];
  Object? failNext;
  List<Clinica> allClinicas = [];
  final List<Tratamiento> updatedTratamientos = [];

  @override
  Future<int> updateTratamiento(Tratamiento tratamiento) async {
    final e = failNext;
    if (e != null) {
      failNext = null;
      throw e;
    }
    updatedTratamientos.add(tratamiento);
    return 1;
  }

  @override
  Future<List<Clinica>> getAllClinicas() async => List.of(allClinicas);

  @override
  Future<List<int>> createTratamientosEnLote(
    List<Tratamiento> tratamientos,
    List<Sesion> sesionesPlantilla,
  ) async {
    final e = failNext;
    if (e != null) {
      failNext = null;
      throw e;
    }
    tratamientoBatches.add(tratamientos);
    sesionBatches.add(sesionesPlantilla);
    return [for (var i = 0; i < tratamientos.length; i++) i + 1];
  }
}
