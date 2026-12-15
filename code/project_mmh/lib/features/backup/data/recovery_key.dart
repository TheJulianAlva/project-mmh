import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Clave de recuperación: semilla aleatoria de 160 bits que el usuario ve en
/// base32 (8 grupos de 4 caracteres). De ella se deriva un par X25519: la app
/// guarda solo la clave pública, la semilla no se almacena nunca.
class RecoveryKey {
  RecoveryKey._(this._seed);

  /// Longitud de la semilla en bytes (160 bits = 32 caracteres base32).
  static const seedLength = 20;
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  final Uint8List _seed;

  factory RecoveryKey.generate({Random? random}) {
    final r = random ?? Random.secure();
    return RecoveryKey._(
      Uint8List.fromList(List.generate(seedLength, (_) => r.nextInt(256))),
    );
  }

  /// `ABCD-EFGH-…` (8 grupos de 4).
  String get display {
    final raw = _encode(_seed);
    return [
      for (var i = 0; i < raw.length; i += 4) raw.substring(i, i + 4),
    ].join('-');
  }

  /// Último grupo, para pedir al usuario que confirme que guardó la clave.
  String get lastGroup => display.split('-').last;

  /// Interpreta lo que escribió el usuario; `null` si no es una clave válida.
  static RecoveryKey? tryParse(String input) {
    final cleaned = input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (cleaned.length != 32) return null;
    final bytes = _decode(cleaned);
    if (bytes == null || bytes.length != seedLength) return null;
    return RecoveryKey._(bytes);
  }

  /// Par X25519 derivado de la semilla (HKDF-SHA256).
  Future<SimpleKeyPair> keyPair() async {
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derived = await hkdf.deriveKey(
      secretKey: SecretKey(_seed),
      info: utf8.encode('klinik-recovery-keypair-v1'),
    );
    return X25519().newKeyPairFromSeed(await derived.extractBytes());
  }

  Future<SimplePublicKey> publicKey() async =>
      (await keyPair()).extractPublicKey();

  static String _encode(List<int> bytes) {
    final out = StringBuffer();
    var buffer = 0;
    var bits = 0;
    for (final b in bytes) {
      buffer = (buffer << 8) | b;
      bits += 8;
      while (bits >= 5) {
        out.write(_alphabet[(buffer >> (bits - 5)) & 31]);
        bits -= 5;
      }
      buffer &= (1 << bits) - 1;
    }
    if (bits > 0) out.write(_alphabet[(buffer << (5 - bits)) & 31]);
    return out.toString();
  }

  static Uint8List? _decode(String text) {
    final out = <int>[];
    var buffer = 0;
    var bits = 0;
    for (final ch in text.split('')) {
      final value = _alphabet.indexOf(ch);
      if (value < 0) return null;
      buffer = (buffer << 5) | value;
      bits += 5;
      if (bits >= 8) {
        out.add((buffer >> (bits - 8)) & 255);
        bits -= 8;
        buffer &= (1 << bits) - 1;
      }
    }
    return Uint8List.fromList(out);
  }
}
