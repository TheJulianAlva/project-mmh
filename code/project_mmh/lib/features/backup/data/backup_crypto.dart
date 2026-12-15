import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

/// Parámetros de Argon2id. `memoryKiB` va en bloques de 1 KiB.
class KdfParams {
  const KdfParams({
    required this.memoryKiB,
    required this.iterations,
    this.parallelism = 1,
  });

  final int memoryKiB;
  final int iterations;
  final int parallelism;

  /// Referencia OWASP (~19 MiB, 2 iteraciones). Medir en un teléfono real.
  static const production = KdfParams(memoryKiB: 19456, iterations: 2);

  /// Solo para tests: rápido y sin valor de seguridad.
  static const fast = KdfParams(memoryKiB: 16, iterations: 1);
}

/// Formato `.klk`:
///
/// ```
/// "KLNK" | versión (1) | longitud de cabecera (u32 BE) | cabecera JSON |
/// bloque* donde bloque = longitud (u32 BE, bit alto = último) | texto | mac
/// ```
///
/// La cabecera completa y la marca de "último bloque" se autentican como AAD
/// de cada bloque, así que cualquier alteración o truncado se detecta.
class BackupCrypto {
  BackupCrypto._();

  static const _magic = [0x4B, 0x4C, 0x4E, 0x4B]; // "KLNK"
  static const formatVersion = 1;
  static const defaultChunkSize = 1 << 20;
  static const _lastFlag = 0x80000000;
  static const _macLength = 16;
  static const _nonceLength = 12;
  static const _maxHeaderLength = 64 * 1024;
  static const _maxChunkSize = 64 * 1024 * 1024;

  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final _x25519 = X25519();

  static final _pwAad = utf8.encode('klinik-pw-wrap-v1');
  static final _recAad = utf8.encode('klinik-rec-wrap-v1');

  /// Cifra [inputPath] en [outputPath]. La clave de datos se guarda envuelta
  /// con [password] (Argon2id) y con [recoveryPublicKey] (X25519).
  static Future<void> encryptFile({
    required String inputPath,
    required String outputPath,
    required String password,
    required List<int> recoveryPublicKey,
    KdfParams kdf = KdfParams.production,
    int chunkBytes = defaultChunkSize,
  }) async {
    final random = Random.secure();
    List<int> randomBytes(int n) =>
        List<int>.generate(n, (_) => random.nextInt(256));

    final dekBytes = randomBytes(32);
    final dek = SecretKey(dekBytes);

    final salt = randomBytes(16);
    final pwKey = await _passwordKey(password, salt, kdf);
    final pwWrap = await _wrap(dekBytes, pwKey, _pwAad);

    final ephemeral = await _x25519.newKeyPair();
    final ephemeralPub = (await ephemeral.extractPublicKey()).bytes;
    final recipient = SimplePublicKey(
      recoveryPublicKey,
      type: KeyPairType.x25519,
    );
    final shared = await _x25519.sharedSecretKey(
      keyPair: ephemeral,
      remotePublicKey: recipient,
    );
    final recKey = await _recoveryKey(shared, ephemeralPub, recoveryPublicKey);
    final recWrap = await _wrap(dekBytes, recKey, _recAad);

    final noncePrefix = randomBytes(8);
    final headerBytes = utf8.encode(
      jsonEncode({
        'kdf': {
          'alg': 'argon2id',
          'm': kdf.memoryKiB,
          't': kdf.iterations,
          'p': kdf.parallelism,
          'salt': base64Encode(salt),
        },
        'pwWrap': base64Encode(pwWrap),
        'recEph': base64Encode(ephemeralPub),
        'recWrap': base64Encode(recWrap),
        'recPub': base64Encode(recoveryPublicKey),
        'noncePrefix': base64Encode(noncePrefix),
        'chunk': chunkBytes,
      }),
    );

    final prefix =
        BytesBuilder()
          ..add(_magic)
          ..addByte(formatVersion)
          ..add(_u32(headerBytes.length))
          ..add(headerBytes);
    final aadBase = prefix.toBytes();

    final input = await File(inputPath).open();
    final output = await File(outputPath).open(mode: FileMode.write);
    try {
      await output.writeFrom(aadBase);
      final length = await input.length();
      var consumed = 0;
      var counter = 0;
      bool last;
      do {
        final n = min(chunkBytes, length - consumed);
        final data = n == 0 ? Uint8List(0) : await input.read(n);
        consumed += n;
        last = consumed >= length;
        final box = await _aes.encrypt(
          data,
          secretKey: dek,
          nonce: _chunkNonce(noncePrefix, counter),
          aad: _chunkAad(aadBase, last),
        );
        final word =
            (box.cipherText.length + _macLength) | (last ? _lastFlag : 0);
        await output.writeFrom(_u32(word));
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
        counter++;
      } while (!last);
    } finally {
      await input.close();
      await output.close();
    }
  }

  /// Descifra [inputPath] en [outputPath] con [password] **o** [recoveryKey].
  /// Devuelve la clave pública de recuperación guardada en la cabecera. Si
  /// falla, borra el archivo de salida.
  static Future<List<int>> decryptFile({
    required String inputPath,
    required String outputPath,
    String? password,
    RecoveryKey? recoveryKey,
  }) async {
    assert(
      (password == null) != (recoveryKey == null),
      'Indica la contraseña o la clave de recuperación, no ambas',
    );
    final input = await File(inputPath).open();
    RandomAccessFile? output;
    try {
      final head = await _readExact(input, 9);
      for (var i = 0; i < 4; i++) {
        if (head[i] != _magic[i]) throw const CorruptBackupException();
      }
      if (head[4] > formatVersion) {
        throw const UnsupportedBackupException(
          'Este respaldo usa un formato más nuevo. Actualiza Klinik para restaurarlo.',
        );
      }
      if (head[4] != formatVersion) throw const CorruptBackupException();
      final headerLength = _readU32(head, 5);
      if (headerLength == 0 || headerLength > _maxHeaderLength) {
        throw const CorruptBackupException();
      }
      final headerBytes = await _readExact(input, headerLength);
      final aadBase = Uint8List.fromList([...head, ...headerBytes]);

      final Map<String, dynamic> header;
      try {
        header = jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>;
      } on Object {
        throw const CorruptBackupException();
      }

      final noncePrefix = _b64(header, 'noncePrefix');
      final chunkBytes = header['chunk'];
      if (noncePrefix.length != 8 ||
          chunkBytes is! int ||
          chunkBytes <= 0 ||
          chunkBytes > _maxChunkSize) {
        throw const CorruptBackupException();
      }
      final recPub = _b64(header, 'recPub');

      final dekBytes = await _unwrapDek(
        header,
        password: password,
        recoveryKey: recoveryKey,
      );
      final dek = SecretKey(dekBytes);

      output = await File(outputPath).open(mode: FileMode.write);
      var counter = 0;
      while (true) {
        final lenBytes = await input.read(4);
        if (lenBytes.length < 4) throw const CorruptBackupException();
        final word = _readU32(lenBytes, 0);
        final last = (word & _lastFlag) != 0;
        final length = word & 0x7FFFFFFF;
        if (length < _macLength || length > chunkBytes + _macLength) {
          throw const CorruptBackupException();
        }
        final body = await _readExact(input, length);
        final box = SecretBox(
          body.sublist(0, length - _macLength),
          nonce: _chunkNonce(noncePrefix, counter),
          mac: Mac(body.sublist(length - _macLength)),
        );
        final List<int> plain;
        try {
          plain = await _aes.decrypt(
            box,
            secretKey: dek,
            aad: _chunkAad(aadBase, last),
          );
        } on SecretBoxAuthenticationError {
          throw const CorruptBackupException();
        }
        await output.writeFrom(plain);
        counter++;
        if (last) {
          final extra = await input.read(1);
          if (extra.isNotEmpty) throw const CorruptBackupException();
          break;
        }
      }
      return recPub;
    } catch (_) {
      await output?.close();
      output = null;
      final partial = File(outputPath);
      if (partial.existsSync()) partial.deleteSync();
      rethrow;
    } finally {
      await input.close();
      await output?.close();
    }
  }

  static Future<List<int>> _unwrapDek(
    Map<String, dynamic> header, {
    String? password,
    RecoveryKey? recoveryKey,
  }) async {
    try {
      final SecretKey kek;
      final List<int> wrap;
      final List<int> aad;
      if (password != null) {
        final kdf = header['kdf'];
        if (kdf is! Map<String, dynamic> || kdf['alg'] != 'argon2id') {
          throw const CorruptBackupException();
        }
        final m = kdf['m'];
        final t = kdf['t'];
        final pr = kdf['p'];
        // Topes para que una cabecera hostil no agote la memoria del teléfono.
        if (m is! int || t is! int || pr is! int) {
          throw const CorruptBackupException();
        }
        if (m < 8 || m > 262144 || t < 1 || t > 10 || pr < 1 || pr > 8) {
          throw const CorruptBackupException();
        }
        kek = await _passwordKey(
          password,
          _b64(kdf, 'salt'),
          KdfParams(memoryKiB: m, iterations: t, parallelism: pr),
        );
        wrap = _b64(header, 'pwWrap');
        aad = _pwAad;
      } else {
        final ephemeralPub = _b64(header, 'recEph');
        final recPub = _b64(header, 'recPub');
        final shared = await _x25519.sharedSecretKey(
          keyPair: await recoveryKey!.keyPair(),
          remotePublicKey: SimplePublicKey(
            ephemeralPub,
            type: KeyPairType.x25519,
          ),
        );
        kek = await _recoveryKey(shared, ephemeralPub, recPub);
        wrap = _b64(header, 'recWrap');
        aad = _recAad;
      }
      final dek = await _aes.decrypt(
        SecretBox.fromConcatenation(
          wrap,
          nonceLength: _nonceLength,
          macLength: _macLength,
        ),
        secretKey: kek,
        aad: aad,
      );
      if (dek.length != 32) throw const CorruptBackupException();
      return dek;
    } on SecretBoxAuthenticationError {
      throw const WrongCredentialsException();
    }
  }

  static Future<SecretKey> _passwordKey(
    String password,
    List<int> salt,
    KdfParams kdf,
  ) {
    return Argon2id(
      memory: kdf.memoryKiB,
      parallelism: kdf.parallelism,
      iterations: kdf.iterations,
      hashLength: 32,
    ).deriveKeyFromPassword(password: password, nonce: salt);
  }

  static Future<SecretKey> _recoveryKey(
    SecretKey shared,
    List<int> ephemeralPub,
    List<int> recipientPub,
  ) {
    return _hkdf.deriveKey(
      secretKey: shared,
      nonce: [...ephemeralPub, ...recipientPub],
      info: utf8.encode('klinik-recovery-wrap-v1'),
    );
  }

  static Future<List<int>> _wrap(
    List<int> dek,
    SecretKey kek,
    List<int> aad,
  ) async {
    final box = await _aes.encrypt(dek, secretKey: kek, aad: aad);
    return box.concatenation();
  }

  static List<int> _chunkNonce(List<int> prefix, int counter) => [
    ...prefix,
    ..._u32(counter),
  ];

  static List<int> _chunkAad(List<int> base, bool last) => [
    ...base,
    last ? 1 : 0,
  ];

  static Uint8List _u32(int value) =>
      Uint8List(4)..buffer.asByteData().setUint32(0, value);

  static int _readU32(List<int> bytes, int offset) =>
      Uint8List.fromList(bytes).buffer.asByteData().getUint32(offset);

  static List<int> _b64(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String) throw const CorruptBackupException();
    try {
      return base64Decode(value);
    } on FormatException {
      throw const CorruptBackupException();
    }
  }

  static Future<Uint8List> _readExact(RandomAccessFile file, int n) async {
    final bytes = await file.read(n);
    if (bytes.length != n) throw const CorruptBackupException();
    return bytes;
  }
}
