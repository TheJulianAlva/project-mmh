// test/feedback_guardrail_test.dart
//
// Los avisos de la app se crean en un solo lugar (`app_feedback.dart`). Este
// test impide que vuelvan a aparecer `SnackBar` escritos a mano: los archivos
// de la lista de legado todavía los tienen y deben migrarse poco a poco.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Único archivo que puede crear un `SnackBar`.
const _helper = 'lib/core/presentation/widgets/app_feedback.dart';

/// Archivos que aún tienen `SnackBar` a mano. Solo puede encogerse: al migrar
/// uno, bórralo de aquí (el test lo exige).
const _legacy = <String>{
  'lib/features/agenda/presentation/screens/appointment_create_screen.dart',
  'lib/features/agenda/presentation/screens/treatment_detail_screen.dart',
  'lib/features/agenda/presentation/widgets/session_action_dialog.dart',
  'lib/features/agenda/presentation/widgets/session_edit_dialog.dart',
  'lib/features/agenda/presentation/widgets/treatment_edit_dialog.dart',
  'lib/features/clinicas_metas/presentation/screens/clinicas_metas_screen.dart',
  'lib/features/diagnosis/presentation/screens/diagnosis_result_screen.dart',
  'lib/features/odontograma/presentation/screens/odontograma_screen.dart',
  'lib/features/pacientes/presentation/screens/add_patient_screen.dart',
  'lib/features/pacientes/presentation/screens/edit_patient_screen.dart',
  'lib/features/pacientes/presentation/screens/patient_detail_screen.dart',
  'lib/features/settings/presentation/screens/reminders_settings_screen.dart',
};

final _pattern = RegExp(r'SnackBar\(|showSnackBar\(');

/// Números de línea con un `SnackBar` creado a mano (sin contar comentarios).
List<int> snackBarLines(String content) {
  final lines = content.split('\n');
  return [
    for (var i = 0; i < lines.length; i++)
      if (!lines[i].trimLeft().startsWith('//') && _pattern.hasMatch(lines[i]))
        i + 1,
  ];
}

Map<String, List<int>> _scanLib() {
  final result = <String, List<int>>{};
  for (final file in Directory('lib').listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    final lines = snackBarLines(file.readAsStringSync());
    if (lines.isNotEmpty) result[file.path] = lines;
  }
  return result;
}

void main() {
  test('el escáner marca SnackBar( y showSnackBar( y no los comentarios', () {
    final bad =
        File(
          'test/fixtures/feedback_guardrail/bad_example.dart.txt',
        ).readAsStringSync();

    // Una sola línea del ejemplo tiene ambos patrones; el comentario no cuenta.
    expect(snackBarLines(bad), [3]);
  });

  test('no hay SnackBar a mano fuera del helper y de la lista de legado', () {
    final offenders = <String>[
      for (final entry in _scanLib().entries)
        if (entry.key != _helper && !_legacy.contains(entry.key))
          '${entry.key}:${entry.value.join(',')}',
    ];

    expect(
      offenders,
      isEmpty,
      reason:
          'Usa showAppSuccess/showAppError (app_feedback.dart) en lugar de '
          'SnackBar a mano:\n${offenders.join('\n')}',
    );
  });

  test('la lista de legado solo contiene archivos que aún tienen SnackBar', () {
    final found = _scanLib().keys.toSet();
    final stale = _legacy.where((path) => !found.contains(path)).toList();

    expect(
      stale,
      isEmpty,
      reason: 'Ya migrados; bórralos de _legacy:\n${stale.join('\n')}',
    );
  });
}
