import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

void main() {
  late Directory dir;
  late RecoveryKey recovery;
  late List<int> recoveryPub;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('klinik_crypto_test_');
    recovery = RecoveryKey.generate();
    recoveryPub = (await recovery.publicKey()).bytes;
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Uint8List randomBytes(int n) {
    final r = Random(7);
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }

  File write(String name, List<int> bytes) =>
      File(p.join(dir.path, name))..writeAsBytesSync(bytes);

  Future<File> encrypt(
    List<int> plain, {
    String password = 'una-contraseña',
    int chunkBytes = 16,
  }) async {
    final input = write('plain.bin', plain);
    final out = File(p.join(dir.path, 'out.klk'));
    await BackupCrypto.encryptFile(
      inputPath: input.path,
      outputPath: out.path,
      password: password,
      recoveryPublicKey: recoveryPub,
      kdf: KdfParams.fast,
      chunkBytes: chunkBytes,
    );
    return out;
  }

  Future<List<int>> decryptWithPassword(File enc, String password) async {
    final out = File(p.join(dir.path, 'dec.bin'));
    await BackupCrypto.decryptFile(
      inputPath: enc.path,
      outputPath: out.path,
      password: password,
    );
    return out.readAsBytesSync();
  }

  test('ida y vuelta con contraseña en varios bloques', () async {
    final plain = randomBytes(100); // 7 bloques de 16 bytes
    final enc = await encrypt(plain);
    expect(await decryptWithPassword(enc, 'una-contraseña'), plain);
  });

  test(
    'ida y vuelta con clave de recuperación y devuelve la pública',
    () async {
      final plain = randomBytes(64); // múltiplo exacto del bloque
      final enc = await encrypt(plain);
      final out = File(p.join(dir.path, 'dec.bin'));

      final pub = await BackupCrypto.decryptFile(
        inputPath: enc.path,
        outputPath: out.path,
        recoveryKey: recovery,
      );

      expect(out.readAsBytesSync(), plain);
      expect(pub, orderedEquals(recoveryPub));
    },
  );

  test('un archivo vacío se cifra y descifra', () async {
    final enc = await encrypt(<int>[]);
    expect(await decryptWithPassword(enc, 'una-contraseña'), isEmpty);
  });

  test('contraseña incorrecta lanza WrongCredentialsException', () async {
    final enc = await encrypt(randomBytes(40));
    await expectLater(
      decryptWithPassword(enc, 'otra-contraseña'),
      throwsA(isA<WrongCredentialsException>()),
    );
  });

  test(
    'clave de recuperación incorrecta lanza WrongCredentialsException',
    () async {
      final enc = await encrypt(randomBytes(40));
      await expectLater(
        BackupCrypto.decryptFile(
          inputPath: enc.path,
          outputPath: p.join(dir.path, 'dec.bin'),
          recoveryKey: RecoveryKey.generate(),
        ),
        throwsA(isA<WrongCredentialsException>()),
      );
    },
  );

  test('un archivo truncado en el último bloque se detecta', () async {
    final enc = await encrypt(randomBytes(100));
    final bytes = enc.readAsBytesSync();
    enc.writeAsBytesSync(bytes.sublist(0, bytes.length - 10));
    await expectLater(
      decryptWithPassword(enc, 'una-contraseña'),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test(
    'quitar el último bloque completo se detecta (falta la marca final)',
    () async {
      // 16 bytes de texto + 16 de mac + 4 de longitud = 36 bytes por bloque.
      final enc = await encrypt(
        randomBytes(32),
      ); // 2 bloques llenos + 1 final vacío
      final bytes = enc.readAsBytesSync();
      // El bloque final vacío ocupa 4 (longitud) + 16 (mac) = 20 bytes.
      enc.writeAsBytesSync(bytes.sublist(0, bytes.length - 20));
      await expectLater(
        decryptWithPassword(enc, 'una-contraseña'),
        throwsA(isA<CorruptBackupException>()),
      );
    },
  );

  test('alterar un byte del cuerpo se detecta', () async {
    final enc = await encrypt(randomBytes(100));
    final bytes = enc.readAsBytesSync();
    bytes[bytes.length - 30] ^= 0x01;
    enc.writeAsBytesSync(bytes);
    await expectLater(
      decryptWithPassword(enc, 'una-contraseña'),
      throwsA(isA<BackupException>()),
    );
  });

  test('alterar la cabecera se detecta', () async {
    final enc = await encrypt(randomBytes(100));
    final bytes = enc.readAsBytesSync();
    bytes[20] ^= 0x01; // dentro del JSON de la cabecera
    enc.writeAsBytesSync(bytes);
    await expectLater(
      decryptWithPassword(enc, 'una-contraseña'),
      throwsA(isA<BackupException>()),
    );
  });

  test(
    'un archivo que no es un respaldo lanza CorruptBackupException',
    () async {
      final fake = write('fake.klk', randomBytes(200));
      await expectLater(
        decryptWithPassword(fake, 'una-contraseña'),
        throwsA(isA<CorruptBackupException>()),
      );
    },
  );

  test(
    'una versión de formato futura lanza UnsupportedBackupException',
    () async {
      final enc = await encrypt(randomBytes(40));
      final bytes = enc.readAsBytesSync();
      bytes[4] = 99; // versión de formato
      enc.writeAsBytesSync(bytes);
      await expectLater(
        decryptWithPassword(enc, 'una-contraseña'),
        throwsA(isA<UnsupportedBackupException>()),
      );
    },
  );

  test('el archivo cifrado no contiene el texto en claro', () async {
    const secret = 'PACIENTE-SECRETO-ZACARIAS';
    final plain = List<int>.generate(
      secret.length * 4,
      (i) => secret.codeUnitAt(i % secret.length),
    );
    final enc = await encrypt(plain, chunkBytes: 1 << 20);
    final text = String.fromCharCodes(enc.readAsBytesSync());
    expect(text.contains('ZACARIAS'), isFalse);
  });

  test(
    'un fallo de descifrado no deja el archivo de salida a medias',
    () async {
      final enc = await encrypt(randomBytes(100));
      final out = File(p.join(dir.path, 'dec.bin'));
      await expectLater(
        BackupCrypto.decryptFile(
          inputPath: enc.path,
          outputPath: out.path,
          password: 'incorrecta',
        ),
        throwsA(isA<WrongCredentialsException>()),
      );
      expect(out.existsSync(), isFalse);
    },
  );
}
