import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';

void main() {
  test('display tiene 8 grupos de 4 caracteres base32', () {
    final key = RecoveryKey.generate();
    expect(key.display, matches(RegExp(r'^([A-Z2-7]{4}-){7}[A-Z2-7]{4}$')));
  });

  test('lastGroup es el último grupo de display', () {
    final key = RecoveryKey.generate();
    expect(key.lastGroup, key.display.split('-').last);
    expect(key.lastGroup, hasLength(4));
  });

  test('tryParse ida y vuelta conserva la misma clave pública', () async {
    final key = RecoveryKey.generate();
    final parsed = RecoveryKey.tryParse(key.display)!;
    expect(
      (await parsed.publicKey()).bytes,
      orderedEquals((await key.publicKey()).bytes),
    );
  });

  test('tryParse tolera minúsculas, espacios y falta de guiones', () async {
    final key = RecoveryKey.generate();
    final messy = key.display.toLowerCase().replaceAll('-', ' ');
    final parsed = RecoveryKey.tryParse(messy);
    expect(parsed, isNotNull);
    expect(parsed!.display, key.display);
  });

  test(
    'tryParse rechaza longitud incorrecta y caracteres fuera del alfabeto',
    () {
      expect(RecoveryKey.tryParse('ABCD-EFGH'), isNull);
      // '1', '0', '8' y '9' no pertenecen al alfabeto base32.
      expect(RecoveryKey.tryParse('1' * 32), isNull);
      expect(RecoveryKey.tryParse('A' * 33), isNull);
      expect(RecoveryKey.tryParse(''), isNull);
    },
  );

  test('la clave pública mide 32 bytes y es determinista', () async {
    final key = RecoveryKey.generate(random: Random(1));
    final again = RecoveryKey.generate(random: Random(1));
    final a = (await key.publicKey()).bytes;
    final b = (await again.publicKey()).bytes;
    expect(a, hasLength(32));
    expect(a, orderedEquals(b));
  });

  test('claves distintas dan claves públicas distintas', () async {
    final a = await RecoveryKey.generate(random: Random(1)).publicKey();
    final b = await RecoveryKey.generate(random: Random(2)).publicKey();
    expect(a.bytes, isNot(orderedEquals(b.bytes)));
  });
}
