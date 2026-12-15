// test/form_guardrail_test.dart
//
// Los formularios y avisos de la app usan piezas compartidas
// (`AppSelectorField`, `showAppFormSheet`, `showAppConfirm`, `showAppNotice`).
// Este test impide que vuelvan a aparecer, fuera de `lib/core/`, los
// desplegables y diálogos escritos a mano: los archivos de la lista de legado
// todavía los tienen y deben migrarse poco a poco.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Archivos (fuera de `lib/core/`) que aún tienen un desplegable o un diálogo
/// a mano. Solo puede encogerse: al migrar uno, bórralo de aquí (el test lo
/// exige).
const _legacy = <String>{
  'lib/features/agenda/presentation/screens/agenda_screen.dart',
  'lib/features/agenda/presentation/screens/treatment_detail_screen.dart',
  'lib/features/agenda/presentation/screens/treatments_screen.dart',
  'lib/features/agenda/presentation/widgets/treatment_edit_dialog.dart',
  'lib/features/pacientes/presentation/screens/patient_detail_screen.dart',
};

final _pattern = RegExp(
  r'FormBuilderDropdown\s*[<(]|AlertDialog\s*\(|showDialog\s*[<(]|showCupertinoDialog\s*[<(]',
);

/// Números de línea con un desplegable o diálogo a mano (sin contar
/// comentarios).
List<int> handmadeFormLines(String content) {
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
    if (file.path.startsWith('lib/core/')) continue;
    final lines = handmadeFormLines(file.readAsStringSync());
    if (lines.isNotEmpty) result[file.path] = lines;
  }
  return result;
}

void main() {
  test('el escáner marca desplegables y diálogos y no los comentarios', () {
    final bad =
        File(
          'test/fixtures/form_guardrail/bad_example.dart.txt',
        ).readAsStringSync();

    expect(handmadeFormLines(bad), [3, 4, 5, 6]);
  });

  test(
    'no hay desplegables ni diálogos a mano fuera de la lista de legado',
    () {
      final offenders = <String>[
        for (final entry in _scanLib().entries)
          if (!_legacy.contains(entry.key))
            '${entry.key}:${entry.value.join(',')}',
      ];

      expect(
        offenders,
        isEmpty,
        reason:
            'Usa AppSelectorField, showAppFormSheet, showAppConfirm o '
            'showAppNotice en lugar de FormBuilderDropdown/AlertDialog/'
            'showDialog a mano:\n${offenders.join('\n')}',
      );
    },
  );

  test('la lista de legado solo contiene archivos que aún los tienen', () {
    final found = _scanLib().keys.toSet();
    final stale = _legacy.where((path) => !found.contains(path)).toList();

    expect(
      stale,
      isEmpty,
      reason: 'Ya migrados; bórralos de _legacy:\n${stale.join('\n')}',
    );
  });
}
