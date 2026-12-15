import 'package:project_mmh/core/database/database_helper.dart';

/// Datos mínimos y coherentes: periodo 1, clínica 1, objetivo 1 (meta 5,
/// actual 0) y paciente `EXP-001`.
Future<void> seedBase(DatabaseHelper helper) async {
  final db = await helper.database;
  await db.insert('periodos', {'id_periodo': 1, 'nombre_periodo': '2026-1'});
  await db.insert('clinicas', {
    'id_clinica': 1,
    'id_periodo': 1,
    'nombre_clinica': 'Endodoncia I',
    'color': '#fc4391',
  });
  await db.insert('objetivos', {
    'id_objetivo': 1,
    'id_clinica': 1,
    'nombre_tratamiento': 'Endodoncia',
    'cantidad_meta': 5,
    'cantidad_actual': 0,
  });
  await db.insert('pacientes', {
    'id_expediente': 'EXP-001',
    'nombre': 'Ana',
    'primer_apellido': 'López',
    'edad': 30,
    'sexo': 'F',
  });
}
