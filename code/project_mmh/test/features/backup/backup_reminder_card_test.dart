import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/backup/presentation/widgets/backup_reminder_card.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePatients extends PatientsNotifier {
  _FakePatients(this._list);
  final List<Patient> _list;

  @override
  Future<List<Patient>> build() async => _list;
}

const _ana = Patient(
  idExpediente: 'EXP-001',
  nombre: 'Ana',
  primerApellido: 'López',
  edad: 30,
  sexo: 'F',
);

Future<void> pump(
  WidgetTester tester, {
  required Map<String, Object> prefs,
  required List<Patient> patients,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        patientsProvider.overrideWith(() => _FakePatients(patients)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: BackupReminderCard()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('con pacientes y sin respaldo muestra el aviso', (tester) async {
    await pump(tester, prefs: {}, patients: [_ana]);
    expect(find.textContaining('respaldo'), findsWidgets);
    expect(find.text('Respaldar'), findsOneWidget);
  });

  testWidgets('sin pacientes no muestra nada', (tester) async {
    await pump(tester, prefs: {}, patients: []);
    expect(find.text('Respaldar'), findsNothing);
  });

  testWidgets('con respaldo reciente no muestra nada', (tester) async {
    await pump(
      tester,
      prefs: {'backup_last_at': DateTime.now().toIso8601String()},
      patients: [_ana],
    );
    expect(find.text('Respaldar'), findsNothing);
  });

  testWidgets('Descartar oculta el aviso', (tester) async {
    await pump(tester, prefs: {}, patients: [_ana]);
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.text('Respaldar'), findsNothing);
  });
}
