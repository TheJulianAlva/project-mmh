import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/clinicas_metas/data/repositories/clinicas_repository.dart';
import 'package:project_mmh/features/clinicas_metas/data/repositories/objetivos_repository.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';

/// Periodos y clínicas en memoria para pruebas de pantalla. `failNext` hace
/// fallar la siguiente escritura una sola vez.
class FakeClinicasRepository extends Fake implements ClinicasRepository {
  FakeClinicasRepository({
    List<Periodo> periodos = const [],
    List<Clinica> clinicas = const [],
  }) : periodos = List.of(periodos),
       clinicas = List.of(clinicas);

  final List<Periodo> periodos;
  final List<Clinica> clinicas;
  Object? failNext;
  int _nextId = 100;

  void _maybeFail() {
    final e = failNext;
    if (e != null) {
      failNext = null;
      throw e;
    }
  }

  @override
  Future<List<Periodo>> getAllPeriodos() async => List.of(periodos);

  @override
  Future<int> insertPeriodo(Periodo periodo) async {
    _maybeFail();
    final id = _nextId++;
    periodos.add(periodo.copyWith(idPeriodo: id));
    return id;
  }

  @override
  Future<int> updatePeriodo(Periodo periodo) async {
    _maybeFail();
    final i = periodos.indexWhere((p) => p.idPeriodo == periodo.idPeriodo);
    if (i >= 0) periodos[i] = periodo;
    return 1;
  }

  @override
  Future<int> deletePeriodo(int idPeriodo) async {
    _maybeFail();
    periodos.removeWhere((p) => p.idPeriodo == idPeriodo);
    clinicas.removeWhere((c) => c.idPeriodo == idPeriodo);
    return 1;
  }

  @override
  Future<List<Clinica>> getClinicasByPeriodo(int idPeriodo) async =>
      clinicas.where((c) => c.idPeriodo == idPeriodo).toList();

  @override
  Future<Clinica?> getClinicaById(int idClinica) async {
    for (final c in clinicas) {
      if (c.idClinica == idClinica) return c;
    }
    return null;
  }

  @override
  Future<int> insertClinica(Clinica clinica) async {
    _maybeFail();
    final id = _nextId++;
    clinicas.add(clinica.copyWith(idClinica: id));
    return id;
  }

  @override
  Future<int> updateClinica(Clinica clinica) async {
    _maybeFail();
    final i = clinicas.indexWhere((c) => c.idClinica == clinica.idClinica);
    if (i >= 0) clinicas[i] = clinica;
    return 1;
  }

  @override
  Future<int> deleteClinica(int idClinica) async {
    _maybeFail();
    clinicas.removeWhere((c) => c.idClinica == idClinica);
    return 1;
  }
}

/// Objetivos (metas) en memoria para pruebas de pantalla.
class FakeObjetivosRepository extends Fake implements ObjetivosRepository {
  FakeObjetivosRepository([List<Objetivo> initial = const []])
    : objetivos = List.of(initial);

  final List<Objetivo> objetivos;
  Object? failNext;
  int _nextId = 100;

  void _maybeFail() {
    final e = failNext;
    if (e != null) {
      failNext = null;
      throw e;
    }
  }

  @override
  Future<List<Objetivo>> getObjetivosByClinica(int idClinica) async =>
      objetivos.where((o) => o.idClinica == idClinica).toList();

  @override
  Future<int> insertObjetivo(Objetivo objetivo) async {
    _maybeFail();
    final id = _nextId++;
    objetivos.add(objetivo.copyWith(idObjetivo: id));
    return id;
  }

  @override
  Future<int> updateObjetivo(Objetivo objetivo) async {
    _maybeFail();
    final i = objetivos.indexWhere((o) => o.idObjetivo == objetivo.idObjetivo);
    if (i >= 0) objetivos[i] = objetivo;
    return 1;
  }

  @override
  Future<int> deleteObjetivo(int idObjetivo) async {
    _maybeFail();
    objetivos.removeWhere((o) => o.idObjetivo == idObjetivo);
    return 1;
  }
}
