// test/feedback_guardrail_test.dart
//
// Los avisos de la app se crean en un solo lugar (`app_feedback.dart`). Este
// test impide que aparezcan `SnackBar` escritos a mano.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Único archivo que puede crear un `SnackBar`.
const _helper = 'lib/core/presentation/widgets/app_feedback.dart';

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
        if (entry.key != _helper) '${entry.key}:${entry.value.join(',')}',
    ];

    expect(
      offenders,
      isEmpty,
      reason:
          'Usa showAppSuccess/showAppError (app_feedback.dart) en lugar de '
          'SnackBar a mano:\n${offenders.join('\n')}',
    );
  });
}
