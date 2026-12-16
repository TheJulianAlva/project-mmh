import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/agenda/domain/estado_tratamiento.dart';
import 'package:project_mmh/features/agenda/domain/tratamiento.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/treatment_edit_dialog.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/objetivos_providers.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_agenda_repository.dart';
import '../../helpers/fake_clinicas_repositories.dart';
import '../../helpers/fake_patient_repository.dart';

const _ana = Patient(
  idExpediente: 'EXP-001',
  nombre: 'Ana',
  primerApellido: 'López',
  edad: 30,
  sexo: 'Femenino',
);
const _clinica = Clinica(
  idClinica: 1,
  idPeriodo: 1,
  nombreClinica: 'Endodoncia',
  color: '#00AA00',
);
const _resina = Objetivo(
  idObjetivo: 7,
  idClinica: 1,
  nombreTratamiento: 'Resina',
  cantidadMeta: 5,
);
const _tratamiento = Tratamiento(
  idTratamiento: 4,
  idClinica: 1,
  idExpediente: 'EXP-001',
  nombreTratamiento: 'Conducto',
  fechaCreacion: '2026-12-01T09:00:00',
  estado: EstadoTratamiento.enProceso,
);

late FakeAgendaRepository agenda;

Future<void> _open(WidgetTester tester) async {
  agenda = FakeAgendaRepository()..allClinicas = [_clinica];
  await tester.pumpWidget(
    await appHarness(
      Consumer(
        builder:
            (context, ref, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed:
                      () => showTreatmentEditSheet(context, ref, _tratamiento),
                  child: const Text('editar'),
                ),
              ),
            ),
      ),
      overrides: [
        patientRepositoryProvider.overrideWithValue(
          FakePatientRepository([_ana]),
        ),
        agendaRepositoryProvider.overrideWithValue(agenda),
        objetivosRepositoryProvider.overrideWithValue(
          FakeObjetivosRepository([_resina]),
        ),
      ],
    ),
  );
  await tester.tap(find.text('editar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la hoja trae los datos actuales del tratamiento', (t) async {
    await _open(t);

    expect(find.text('Editar tratamiento'), findsOneWidget);
    expect(find.text('Ana López'), findsOneWidget);
    expect(find.text('Endodoncia'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Conducto'), findsOneWidget);
  });

  testWidgets('guardar actualiza el tratamiento con el nombre recortado', (
    t,
  ) async {
    await _open(t);
    await t.enterText(find.byType(TextField), '  Conducto 2  ');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    final u = agenda.updatedTratamientos.single;
    expect(u.nombreTratamiento, 'Conducto 2');
    expect(u.idClinica, 1);
    expect(u.idExpediente, 'EXP-001');
    expect(find.text('Tratamiento actualizado'), findsOneWidget);
    expect(find.text('Editar tratamiento'), findsNothing);
  });

  testWidgets('un nombre solo de espacios no guarda', (t) async {
    await _open(t);
    await t.enterText(find.byType(TextField), '   ');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    expect(find.text('Requerido'), findsOneWidget);
    expect(agenda.updatedTratamientos, isEmpty);
    expect(find.text('Editar tratamiento'), findsOneWidget);
  });

  testWidgets('elegir un objetivo pone su nombre y lo guarda', (t) async {
    await _open(t);
    await t.tap(find.text('Objetivo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Resina (Meta: 5)'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Resina'), findsOneWidget);

    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    final u = agenda.updatedTratamientos.single;
    expect(u.idObjetivo, 7);
    expect(u.nombreTratamiento, 'Resina');
  });

  testWidgets('un fallo al guardar deja la hoja abierta con el aviso', (
    t,
  ) async {
    await _open(t);
    agenda.failNext = Exception('boom');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    expect(find.text('Editar tratamiento'), findsOneWidget);
    expect(find.textContaining('No se pudo'), findsOneWidget);
  });
}
