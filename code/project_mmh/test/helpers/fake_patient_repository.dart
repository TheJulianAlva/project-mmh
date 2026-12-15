import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';
import 'package:project_mmh/features/pacientes/data/repositories/patient_repository.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';

/// Repositorio de pacientes en memoria para pruebas de pantalla.
/// `failNext` hace fallar la siguiente escritura una sola vez.
class FakePatientRepository extends Fake implements PatientRepository {
  FakePatientRepository([List<Patient> initial = const []])
    : stored = List.of(initial);

  final List<Patient> stored;
  int insertCount = 0;
  int updateCount = 0;
  final List<(String, String)> updateIdCalls = [];
  final List<String> deleted = [];
  Object? failNext;

  void _maybeFail() {
    final e = failNext;
    if (e != null) {
      failNext = null;
      throw e;
    }
  }

  @override
  Future<List<Patient>> getAllPatients() async => List.of(stored);

  @override
  Future<Patient?> getPatientById(String idExpediente) async {
    for (final p in stored) {
      if (p.idExpediente == idExpediente) return p;
    }
    return null;
  }

  @override
  Future<int> insertPatient(Patient patient) async {
    _maybeFail();
    if (stored.any((p) => p.idExpediente == patient.idExpediente)) {
      throw AppException('El expediente ${patient.idExpediente} ya existe.');
    }
    insertCount++;
    stored.add(patient);
    return 1;
  }

  @override
  Future<int> updatePatient(Patient patient) async {
    _maybeFail();
    updateCount++;
    final i = stored.indexWhere((p) => p.idExpediente == patient.idExpediente);
    if (i >= 0) stored[i] = patient;
    return 1;
  }

  @override
  Future<void> updatePatientId(String oldId, Patient newPatientData) async {
    _maybeFail();
    updateIdCalls.add((oldId, newPatientData.idExpediente));
    final i = stored.indexWhere((p) => p.idExpediente == oldId);
    if (i >= 0) stored[i] = newPatientData;
  }

  @override
  Future<void> deletePatient(String idExpediente) async {
    _maybeFail();
    deleted.add(idExpediente);
    stored.removeWhere((p) => p.idExpediente == idExpediente);
  }
}
