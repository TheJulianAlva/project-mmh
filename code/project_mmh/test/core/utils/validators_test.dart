import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/utils/validators.dart';

void main() {
  test('requiredText rechaza nulo, vacío y solo espacios', () {
    expect(requiredText(null), 'Requerido');
    expect(requiredText(''), 'Requerido');
    expect(requiredText('   '), 'Requerido');
    expect(requiredText(' \t\n'), 'Requerido');
  });

  test('requiredText acepta texto con espacios alrededor', () {
    expect(requiredText(' Ana '), isNull);
  });

  test('requiredText admite un mensaje propio', () {
    expect(requiredText('', message: 'Falta el nombre'), 'Falta el nombre');
  });

  test('requiredValue solo rechaza nulo', () {
    expect(requiredValue(null), 'Requerido');
    expect(requiredValue(0), isNull);
  });

  test('trimmedOrNull recorta y convierte vacío en nulo', () {
    expect(trimmedOrNull('  a b  '), 'a b');
    expect(trimmedOrNull('   '), isNull);
    expect(trimmedOrNull(null), isNull);
  });
}
