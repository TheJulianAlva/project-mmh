// test/form_guardrail_test.dart
//
// Los formularios y avisos de la app usan piezas compartidas
// (`AppSelectorField`, `showAppFormSheet`, `showAppConfirm`, `showAppNotice`).
// Este test impide que aparezcan, fuera de `lib/core/`, los desplegables y
// diálogos escritos a mano, y los validadores de «Requerido» que no recortan
// espacios (se usa `requiredText` de `lib/core/utils/validators.dart`).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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

  test('no hay desplegables ni diálogos a mano fuera de lib/core', () {
    final offenders = <String>[
      for (final entry in _scanLib().entries)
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
  });

  test('el texto «Requerido» solo se escribe en el validador compartido', () {
    const shared = 'lib/core/utils/validators.dart';
    final offenders = <String>[
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.path != shared &&
            file.readAsStringSync().contains("'Requerido'"))
          file.path,
    ];

    expect(
      offenders,
      isEmpty,
      reason:
          'Usa requiredText/requiredValue (validators.dart): recortan '
          'espacios.\n${offenders.join('\n')}',
    );
  });
}
