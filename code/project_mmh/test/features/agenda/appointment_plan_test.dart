import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/agenda/application/appointment_plan.dart';
import 'package:project_mmh/features/agenda/domain/estado_asistencia.dart';
import 'package:project_mmh/features/agenda/domain/estado_tratamiento.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';

final _inicio = DateTime(2026, 12, 15, 9);

AppointmentPlan _plan({
  String? patientId = 'EXP-001',
  int? clinicaId = 1,
  DateTime? inicio,
  DateTime? fin,
  List<TreatmentEntry> treatments = const [
    TreatmentEntry(nombre: 'Endodoncia'),
  ],
  List<SessionSlot> extra = const [],
}) => AppointmentPlan(
  patientId: patientId,
  clinicaId: clinicaId,
  inicio: inicio ?? _inicio,
  fin: fin,
  treatments: treatments,
  extraSessions: extra,
);

void main() {
  group('validate', () {
    test('un plan completo es válido', () {
      expect(_plan().validate(), isNull);
    });

    test('sin paciente pide seleccionarlo', () {
      expect(_plan(patientId: null).validate(), 'Seleccione un paciente');
    });

    test('sin clínica pide seleccionarla', () {
      expect(_plan(clinicaId: null).validate(), 'Seleccione una clínica');
    });

    test('con ningún tratamiento con nombre lo pide', () {
      expect(
        _plan(treatments: const [TreatmentEntry(nombre: '  ')]).validate(),
        'Ingrese al menos un tratamiento con nombre',
      );
    });

    test('un tratamiento sin nombre entre varios avisa', () {
      expect(
        _plan(
          treatments: const [
            TreatmentEntry(nombre: 'Endodoncia'),
            TreatmentEntry(nombre: ''),
          ],
        ).validate(),
        'Hay tratamientos sin nombre; complételos o elimínelos',
      );
    });

    test('la sesión inicial debe terminar después de empezar', () {
      expect(
        _plan(fin: _inicio).validate(),
        'La sesión inicial debe terminar después de empezar',
      );
      expect(
        _plan(fin: _inicio.subtract(const Duration(hours: 1))).validate(),
        'La sesión inicial debe terminar después de empezar',
      );
    });

    test('sin fin se usa la duración por defecto y es válido', () {
      expect(_plan().validate(), isNull);
    });

    test('cada sesión adicional debe terminar después de empezar', () {
      final ok = SessionSlot(
        inicio: _inicio.add(const Duration(days: 7)),
        fin: _inicio.add(const Duration(days: 7, hours: 1)),
      );
      final bad = SessionSlot(
        inicio: _inicio.add(const Duration(days: 14)),
        fin: _inicio.add(const Duration(days: 14)),
      );
      expect(_plan(extra: [ok]).validate(), isNull);
      expect(
        _plan(extra: [ok, bad]).validate(),
        'Cada sesión debe terminar después de empezar',
      );
    });

    test(
      'el paciente se revisa antes que la clínica y que los tratamientos',
      () {
        expect(
          _plan(
            patientId: null,
            clinicaId: null,
            treatments: const [TreatmentEntry(nombre: '')],
          ).validate(),
          'Seleccione un paciente',
        );
        expect(
          _plan(
            clinicaId: null,
            treatments: const [TreatmentEntry(nombre: '')],
          ).validate(),
          'Seleccione una clínica',
        );
      },
    );
  });

  group('buildTratamientos', () {
    test('copia clínica, expediente, objetivo, nombre recortado y estado', () {
      const objetivo = Objetivo(
        idObjetivo: 7,
        idClinica: 1,
        nombreTratamiento: 'Endodoncia',
        cantidadMeta: 5,
      );
      final plan = _plan(
        treatments: const [
          TreatmentEntry(objetivo: objetivo, nombre: '  Endodoncia molar '),
          TreatmentEntry(nombre: 'Limpieza'),
        ],
      );

      final t = plan.buildTratamientos('2026-12-15T09:00:00');

      expect(t, hasLength(2));
      expect(t[0].idClinica, 1);
      expect(t[0].idExpediente, 'EXP-001');
      expect(t[0].idObjetivo, 7);
      expect(t[0].nombreTratamiento, 'Endodoncia molar');
      expect(t[0].fechaCreacion, '2026-12-15T09:00:00');
      expect(t[0].estado, EstadoTratamiento.pendiente);
      expect(t[1].idObjetivo, isNull);
      expect(t[1].nombreTratamiento, 'Limpieza');
    });
  });

  group('buildSesiones', () {
    test('la inicial usa la duración por defecto si no hay fin', () {
      final s = _plan().buildSesiones();

      expect(s, hasLength(1));
      expect(s.single.idTratamiento, 0);
      expect(s.single.fechaInicio, _inicio.toIso8601String());
      expect(
        s.single.fechaFin,
        _inicio.add(const Duration(hours: 1)).toIso8601String(),
      );
      expect(s.single.estadoAsistencia, EstadoAsistencia.programada);
    });

    test('con fin y adicionales produce 1 + N en orden', () {
      final extra = SessionSlot(
        inicio: _inicio.add(const Duration(days: 7)),
        fin: _inicio.add(const Duration(days: 7, hours: 2)),
      );
      final s =
          _plan(
            fin: _inicio.add(const Duration(minutes: 30)),
            extra: [extra],
          ).buildSesiones();

      expect(s, hasLength(2));
      expect(
        s[0].fechaFin,
        _inicio.add(const Duration(minutes: 30)).toIso8601String(),
      );
      expect(s[1].fechaInicio, extra.inicio.toIso8601String());
      expect(s[1].fechaFin, extra.fin.toIso8601String());
    });
  });

  group('successMessage', () {
    test('singular y plural', () {
      expect(
        AppointmentPlan.successMessage(1),
        'Tratamiento creado exitosamente',
      );
      expect(
        AppointmentPlan.successMessage(3),
        '3 tratamientos creados exitosamente',
      );
    });
  });
}
