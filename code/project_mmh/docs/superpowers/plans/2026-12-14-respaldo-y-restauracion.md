# Respaldo y restauración local cifrados Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Crear respaldos cifrados de Klinik (base + imágenes opcionales + preferencias) y restaurarlos reemplazando los datos del teléfono, con contraseña o clave de recuperación.

**Architecture:** Un contenedor propio de entradas (manifest, prefs, base, imágenes) se cifra por bloques con AES-256-GCM. La clave de datos se envuelve con la contraseña (Argon2id) y con una clave pública X25519 de recuperación. `BackupService` crea archivos; `RestoreService` prepara, confirma y aplica la restauración con reversión. La UI es una pantalla "Datos y respaldo" y una tarjeta de aviso en Inicio. Tras restaurar se reinicia el `ProviderContainer`.

**Tech Stack:** Flutter 3.44.8, `cryptography` (Argon2id, AES-GCM, X25519, HKDF; Dart puro), `share_plus`, `file_picker`, `sqflite`, Riverpod, go_router.

**Spec:** `docs/superpowers/specs/2026-12-14-respaldo-y-restauracion-design.md`

## Global Constraints

- Línea base al iniciar: `flutter analyze` sin issues y `flutter test --no-pub` con 126 tests en verde (rama `main`, tras el PR #7).
- Commits en español, prefijo en minúscula (`feat:`, `test:`, `docs:`), en una rama distinta de `main`. **Sin** `Co-Authored-By` ni `Claude-Session` (memoria `commit-coauthoria`).
- No ejecutar `dart format` sobre todo `lib/`; formatear solo archivos nuevos. Archivos preexistentes que se editan (`database_helper.dart`, `main.dart`, etc.) no se reformatean.
- No agregar `.agents/` ni `docs/release-notes-1.2.1.md` al índice.
- Sistema de diseño (guardrail `test/design_system_guardrail_test.dart`): sin `TextStyle(fontSize:)`, sin literales de color ni `Colors.*` (salvo `transparent`), sin `showModalBottomSheet(` directo (usar `showAppSheet`), sin `AppBar(`. Usar `AppButton`, `AppCard`, `AppListTile`, `AppSettingsGroup`, `AppScaffold`, `showAppConfirm`, tokens `AppSpacing`.
- Formato del archivo de respaldo: extensión `.klk`, marca `KLNK`, versión de formato `1`, bloques de 1 MiB, AES-256-GCM, Argon2id (referencia 19456 KiB, 2 iteraciones, paralelismo 1), recuperación con X25519 + HKDF-SHA256.
- Clave de recuperación: semilla de 20 bytes en base32 (`A–Z`, `2–7`), 8 grupos de 4 separados por `-`.
- Contraseña de respaldo: mínimo 8 caracteres.
- Aviso de respaldo: más de 14 días sin respaldo (o ninguno) y que haya al menos un paciente; descartable por 7 días.
- Preferencias que viajan en el respaldo: `theme_mode`, `last_viewed_period_id` y las que empiezan con `reminder_`.
- El respaldo ligero (sin imágenes) restaurado **no** toca `patient_images/`.
- Los tests de datos usan archivos temporales (`TestDb` de `test/helpers/test_database.dart`), nunca el singleton ni rutas de la app.
- Verificación por tarea: `flutter test --no-pub <archivo>` y `flutter analyze --no-fatal-infos` sin issues nuevos.
- Marca de extracción: cada archivo nuevo aparece como `**File: \`ruta\`**` seguido de un bloque de código con su contenido completo.

## File Structure

| Archivo | Responsabilidad |
|---|---|
| `lib/core/database/database_helper.dart` (mod.) | `path`, `schemaVersion` |
| `lib/features/backup/domain/backup_exceptions.dart` | Errores con mensaje para el usuario |
| `lib/features/backup/domain/backup_manifest.dart` | `BackupManifest` y `BackupLayout` (nombres de entradas, preferencias portables) |
| `lib/features/backup/domain/backup_reminder.dart` | `shouldRemindBackup`, `lastBackupLabel` |
| `lib/features/backup/data/recovery_key.dart` | Generar, mostrar y parsear la clave; derivar el par X25519 |
| `lib/features/backup/data/backup_crypto.dart` | Formato `.klk`: cabecera, envolturas y cifrado por bloques |
| `lib/features/backup/data/backup_container.dart` | Empaquetar y desempaquetar entradas |
| `lib/features/backup/data/backup_prefs.dart` | Estado del respaldo y preferencias portables en SharedPreferences |
| `lib/features/backup/data/backup_environment.dart` | Dependencias compartidas (base, prefs, carpetas, versión) |
| `lib/features/backup/data/backup_service.dart` | Crear respaldos y gestionar la clave |
| `lib/features/backup/data/restore_service.dart` | Preparar, aplicar y revertir la restauración |
| `lib/features/backup/data/backup_file_picker.dart` | Adaptador de `file_picker` |
| `lib/core/presentation/widgets/restartable_provider_scope.dart` | Reinicia el `ProviderContainer` |
| `lib/features/backup/presentation/...` | Providers, pantalla, hojas y tarjeta de aviso |
| `test/helpers/backup_env.dart` | Entorno de test (dos "teléfonos") |

---

### Task 0: Rama y ajustes al spec

**Files:**
- Modify: `docs/superpowers/specs/2026-12-14-respaldo-y-restauracion-design.md`
- Add: este plan

- [ ] **Step 1: Crear la rama**

```bash
cd /home/the_julian_alva/Documentos/Projects/project-mmh
git switch -c feat/respaldo-y-restauracion
```
Expected: `Cambiado a nueva rama 'feat/respaldo-y-restauracion'`

- [ ] **Step 2: Ajustar el spec a lo descubierto al planear**

Reemplazar en la sección 1 el viñeta del cuerpo cifrado:

```markdown
- **Cuerpo**: un contenedor propio de entradas (nombre, tamaño, datos; no es
  un `.zip`) cifrado por bloques de 1 MiB (AES-GCM, nonce derivado de un
  contador). El último bloque va marcado para detectar archivos truncados.
  Se arma en un archivo temporal en disco, no en memoria. Se descartó `.zip`
  porque no se pudo verificar la API del paquete `archive` y un contenedor
  propio da control total del flujo.
```

Reemplazar en la sección 2 la línea de "Copia consistente de la base (`VACUUM INTO`, sin cerrar la base)." por:

```markdown
- Copia de la base: se cierra la conexión un instante, se copia el archivo y
  se reabre. No se usa `VACUUM INTO` porque requiere SQLite 3.27 y la app
  soporta Android 5 (minSdk 21), cuyo SQLite del sistema es anterior.
```

Reemplazar en "Flujo de creación" el punto 3 por:

```markdown
3. Se crea el archivo, se muestra el mensaje y se abre la hoja de compartir
   (`share_plus`). El archivo queda en la carpeta temporal y se borra al
   crear el siguiente: no se borra al compartir porque la hoja puede devolver
   el control antes de que el destino termine de leer el archivo.
```

Reemplazar la sección "Pendiente de verificación" por:

```markdown
## Decisiones tomadas al planear

- **"Guardar en…" descartado en este spec.** `FilePicker.saveFile` carga el
  archivo completo en memoria y en Android puede cerrar la app por falta de
  memoria con respaldos grandes. Se mantiene solo la hoja de compartir, que
  trabaja por ruta de archivo.
- **Restaurar** usa `file_picker` (`pickFiles`) con `FileType.any`, porque la
  extensión `.klk` no tiene tipo MIME registrado.
```

- [ ] **Step 3: Commit**

```bash
git add code/project_mmh/docs/superpowers/specs/2026-12-14-respaldo-y-restauracion-design.md code/project_mmh/docs/superpowers/plans/2026-12-14-respaldo-y-restauracion.md
git commit -m "docs: agrega spec y plan del respaldo y restauración cifrados"
```

---

### Task 1: Dependencias y ruta de la base

**Files:**
- Modify: `pubspec.yaml`, `lib/core/database/database_helper.dart`
- Test: `test/core/database/database_helper_test.dart`

**Interfaces:**
- Produces: `Future<String> DatabaseHelper.path`, `static int DatabaseHelper.schemaVersion`.

- [ ] **Step 1: Agregar dependencias**

```bash
cd code/project_mmh
flutter pub add cryptography share_plus file_picker
```
Expected: las tres aparecen en `dependencies`. Anotar las versiones resueltas (`grep -E "^  (cryptography|share_plus|file_picker):" -A6 pubspec.lock | grep version`).

- [ ] **Step 2: Escribir el test que falla**

Agregar al final de `main()` en `test/core/database/database_helper_test.dart`:

```dart
  test('path expone la ruta del archivo y schemaVersion la versión actual', () async {
    expect(await helper.path, testDb.path);
    expect(DatabaseHelper.schemaVersion, 4);
  });
```

- [ ] **Step 3: Verificar que falla**

Run: `flutter test --no-pub test/core/database/database_helper_test.dart`
Expected: FAIL de compilación (`path` y `schemaVersion` no definidos).

- [ ] **Step 4: Implementar**

En `lib/core/database/database_helper.dart`, reemplazar:

```dart
  static const int _databaseVersion = 4;
```
por:

```dart
  static const int _databaseVersion = 4;

  /// Versión actual del esquema (para validar respaldos de versiones futuras).
  static int get schemaVersion => _databaseVersion;

  static const String _databaseName = 'odontologia_student.db';

  /// Ruta del archivo de la base de datos.
  Future<String> get path async =>
      _pathOverride ?? join(await getDatabasesPath(), _databaseName);
```

y reemplazar el bloque de `_initDatabase`:

```dart
    final path =
        _pathOverride ??
        join(await getDatabasesPath(), 'odontologia_student.db');
    return await openDatabase(
```
por:

```dart
    final dbPath = await path;
    return await openDatabase(
      dbPath,
```
(dejar el resto de argumentos de `openDatabase` tal cual; eliminar el `path,` que seguía a `openDatabase(`).

- [ ] **Step 5: Verificar**

Run: `flutter test --no-pub test/core/database && flutter analyze --no-fatal-infos`
Expected: PASS (26 tests en `test/core/database`) y sin issues.

- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock lib/core/database/database_helper.dart test/core/database/database_helper_test.dart
git commit -m "feat: agrega dependencias de respaldo y expone la ruta de la base"
```

---

### Task 2: Clave de recuperación

**Files:**
- Create: `lib/features/backup/data/recovery_key.dart`
- Test: `test/features/backup/recovery_key_test.dart`

**Interfaces:**
- Produces:
  - `RecoveryKey.generate({Random? random})`, `RecoveryKey.tryParse(String)` → `RecoveryKey?`
  - `String get display` (`ABCD-…`, 8 grupos), `String get lastGroup`
  - `Future<SimpleKeyPair> keyPair()`, `Future<SimplePublicKey> publicKey()`

- [ ] **Step 1: Escribir el test**

**File: `test/features/backup/recovery_key_test.dart`**

```dart
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';

void main() {
  test('display tiene 8 grupos de 4 caracteres base32', () {
    final key = RecoveryKey.generate();
    expect(
      key.display,
      matches(RegExp(r'^([A-Z2-7]{4}-){7}[A-Z2-7]{4}$')),
    );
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

  test('tryParse rechaza longitud incorrecta y caracteres fuera del alfabeto', () {
    expect(RecoveryKey.tryParse('ABCD-EFGH'), isNull);
    // '1', '0', '8' y '9' no pertenecen al alfabeto base32.
    expect(RecoveryKey.tryParse('1' * 32), isNull);
    expect(RecoveryKey.tryParse('A' * 33), isNull);
    expect(RecoveryKey.tryParse(''), isNull);
  });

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
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/backup/recovery_key_test.dart`
Expected: FAIL (`recovery_key.dart` no existe).

- [ ] **Step 3: Implementar**

**File: `lib/features/backup/data/recovery_key.dart`**

```dart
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
```

- [ ] **Step 4: Verificar**

Run: `flutter test --no-pub test/features/backup/recovery_key_test.dart`
Expected: PASS (7 tests).

- [ ] **Step 5: Commit**

```bash
dart format lib/features/backup/data/recovery_key.dart test/features/backup/recovery_key_test.dart
git add lib/features/backup/data/recovery_key.dart test/features/backup/recovery_key_test.dart
git commit -m "feat: agrega la clave de recuperación X25519 derivada de una semilla"
```

---

### Task 3: Errores y formato cifrado

**Files:**
- Create: `lib/features/backup/domain/backup_exceptions.dart`, `lib/features/backup/data/backup_crypto.dart`
- Test: `test/features/backup/backup_crypto_test.dart`

**Interfaces:**
- Consumes: `RecoveryKey` (Tarea 2).
- Produces:
  - Excepciones (todas `extends BackupException`, con `message`): `WrongCredentialsException`, `CorruptBackupException`, `UnsupportedBackupException(message)`, `BackupRestoreFailedException(message)`.
  - `KdfParams({memoryKiB, iterations, parallelism = 1})`, `KdfParams.production`, `KdfParams.fast`.
  - `BackupCrypto.encryptFile({inputPath, outputPath, password, recoveryPublicKey, kdf, chunkBytes})` → `Future<void>`.
  - `BackupCrypto.decryptFile({inputPath, outputPath, password, recoveryKey})` → `Future<List<int>>` (clave pública de recuperación guardada en la cabecera).

- [ ] **Step 1: Escribir el test**

**File: `test/features/backup/backup_crypto_test.dart`**

```dart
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

  test('ida y vuelta con clave de recuperación y devuelve la pública', () async {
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
  });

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

  test('clave de recuperación incorrecta lanza WrongCredentialsException', () async {
    final enc = await encrypt(randomBytes(40));
    await expectLater(
      BackupCrypto.decryptFile(
        inputPath: enc.path,
        outputPath: p.join(dir.path, 'dec.bin'),
        recoveryKey: RecoveryKey.generate(),
      ),
      throwsA(isA<WrongCredentialsException>()),
    );
  });

  test('un archivo truncado en el último bloque se detecta', () async {
    final enc = await encrypt(randomBytes(100));
    final bytes = enc.readAsBytesSync();
    enc.writeAsBytesSync(bytes.sublist(0, bytes.length - 10));
    await expectLater(
      decryptWithPassword(enc, 'una-contraseña'),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('quitar el último bloque completo se detecta (falta la marca final)', () async {
    // 16 bytes de texto + 16 de mac + 4 de longitud = 36 bytes por bloque.
    final enc = await encrypt(randomBytes(32)); // 2 bloques llenos + 1 final vacío
    final bytes = enc.readAsBytesSync();
    // El bloque final vacío ocupa 4 (longitud) + 16 (mac) = 20 bytes.
    enc.writeAsBytesSync(bytes.sublist(0, bytes.length - 20));
    await expectLater(
      decryptWithPassword(enc, 'una-contraseña'),
      throwsA(isA<CorruptBackupException>()),
    );
  });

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

  test('un archivo que no es un respaldo lanza CorruptBackupException', () async {
    final fake = write('fake.klk', randomBytes(200));
    await expectLater(
      decryptWithPassword(fake, 'una-contraseña'),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('una versión de formato futura lanza UnsupportedBackupException', () async {
    final enc = await encrypt(randomBytes(40));
    final bytes = enc.readAsBytesSync();
    bytes[4] = 99; // versión de formato
    enc.writeAsBytesSync(bytes);
    await expectLater(
      decryptWithPassword(enc, 'una-contraseña'),
      throwsA(isA<UnsupportedBackupException>()),
    );
  });

  test('el archivo cifrado no contiene el texto en claro', () async {
    const secret = 'PACIENTE-SECRETO-ZACARIAS';
    final plain = List<int>.generate(secret.length * 4, (i) => secret.codeUnitAt(i % secret.length));
    final enc = await encrypt(plain, chunkBytes: 1 << 20);
    final text = String.fromCharCodes(enc.readAsBytesSync());
    expect(text.contains('ZACARIAS'), isFalse);
  });

  test('un fallo de descifrado no deja el archivo de salida a medias', () async {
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
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/backup/backup_crypto_test.dart`
Expected: FAIL (archivos de producción inexistentes).

- [ ] **Step 3: Implementar las excepciones**

**File: `lib/features/backup/domain/backup_exceptions.dart`**

```dart
/// Error de respaldo/restauración con un mensaje apto para el usuario.
sealed class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Contraseña o clave de recuperación incorrectas.
class WrongCredentialsException extends BackupException {
  const WrongCredentialsException()
    : super('La contraseña o la clave de recuperación no es correcta.');
}

/// El archivo está dañado, incompleto o no es un respaldo de Klinik.
class CorruptBackupException extends BackupException {
  const CorruptBackupException([
    super.message = 'El archivo de respaldo está dañado o incompleto.',
  ]);
}

/// El respaldo viene de un formato o de una versión de la base más nuevos.
class UnsupportedBackupException extends BackupException {
  const UnsupportedBackupException(super.message);
}

/// La restauración falló y se devolvió todo a como estaba.
class BackupRestoreFailedException extends BackupException {
  const BackupRestoreFailedException(super.message);
}
```

- [ ] **Step 4: Implementar el formato cifrado**

**File: `lib/features/backup/data/backup_crypto.dart`**

```dart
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
        final word = (box.cipherText.length + _macLength) |
            (last ? _lastFlag : 0);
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

  static List<int> _chunkNonce(List<int> prefix, int counter) =>
      [...prefix, ..._u32(counter)];

  static List<int> _chunkAad(List<int> base, bool last) =>
      [...base, last ? 1 : 0];

  static Uint8List _u32(int value) =>
      Uint8List(4)..buffer.asByteData().setUint32(0, value, Endian.big);

  static int _readU32(List<int> bytes, int offset) =>
      Uint8List.fromList(bytes).buffer.asByteData().getUint32(offset, Endian.big);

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
```

- [ ] **Step 5: Verificar**

Run: `flutter test --no-pub test/features/backup/backup_crypto_test.dart`
Expected: PASS (13 tests).

Si `AesGcm.encrypt` rechaza `data` vacío o falla alguna firma (`aad`, `SecretBox.fromConcatenation`), corregir **la llamada** consultando la firma instalada (`dart doc` no hace falta: el analizador la muestra) y anotar el cambio en el commit; el formato de archivo no se modifica.

- [ ] **Step 6: Commit**

```bash
dart format lib/features/backup test/features/backup/backup_crypto_test.dart
git add lib/features/backup test/features/backup/backup_crypto_test.dart
git commit -m "feat: agrega el formato de respaldo cifrado por bloques con contraseña y clave de recuperación"
```

---

### Task 4: Contenedor y manifest

**Files:**
- Create: `lib/features/backup/data/backup_container.dart`, `lib/features/backup/domain/backup_manifest.dart`
- Test: `test/features/backup/backup_container_test.dart`, `test/features/backup/backup_manifest_test.dart`

**Interfaces:**
- Produces:
  - `ContainerEntry.bytes(String name, List<int> bytes)`, `ContainerEntry.file(String name, String filePath)`
  - `BackupContainer.pack(String outputPath, List<ContainerEntry> entries)` → `Future<void>`
  - `BackupContainer.unpack(String inputPath, String destDir)` → `Future<void>`
  - `BackupManifest({formatVersion, appVersion, dbVersion, createdAt, includesImages, counts})`, `toJson()`, `BackupManifest.fromJson(Map)` (lanza `CorruptBackupException`)
  - `BackupLayout.manifest/prefs/database/imagesPrefix` y `BackupLayout.isPortablePref(String)`

- [ ] **Step 1: Escribir los tests**

**File: `test/features/backup/backup_container_test.dart`**

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('klinik_cont_test_'));
  tearDown(() => dir.deleteSync(recursive: true));

  String path(String name) => p.join(dir.path, name);

  test('ida y vuelta de entradas de bytes y de archivos', () async {
    final source = File(path('foto.jpg'))
      ..writeAsBytesSync(List.generate(100000, (i) => i % 251));
    final container = path('c.bin');

    await BackupContainer.pack(container, [
      ContainerEntry.bytes('manifest.json', [1, 2, 3]),
      ContainerEntry.file('images/EXP-001/foto.jpg', source.path),
      ContainerEntry.bytes('vacio.txt', const []),
      ContainerEntry.bytes('database/ñandú.db', [9]),
    ]);
    await BackupContainer.unpack(container, path('out'));

    expect(File(path('out/manifest.json')).readAsBytesSync(), [1, 2, 3]);
    expect(
      File(path('out/images/EXP-001/foto.jpg')).readAsBytesSync(),
      source.readAsBytesSync(),
    );
    expect(File(path('out/vacio.txt')).readAsBytesSync(), isEmpty);
    expect(File(path('out/database/ñandú.db')).readAsBytesSync(), [9]);
  });

  test('rechaza nombres que escapan del destino', () async {
    final container = path('c.bin');
    await BackupContainer.pack(container, [
      ContainerEntry.bytes('../fuera.txt', [1]),
    ]);
    await expectLater(
      BackupContainer.unpack(container, path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
    expect(File(path('fuera.txt')).existsSync(), isFalse);
  });

  test('rechaza rutas absolutas', () async {
    final container = path('c.bin');
    await BackupContainer.pack(container, [
      ContainerEntry.bytes('/tmp/x.txt', [1]),
    ]);
    await expectLater(
      BackupContainer.unpack(container, path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('un contenedor truncado lanza CorruptBackupException', () async {
    final container = path('c.bin');
    await BackupContainer.pack(container, [
      ContainerEntry.bytes('a.bin', List.filled(1000, 5)),
    ]);
    final bytes = File(container).readAsBytesSync();
    File(container).writeAsBytesSync(bytes.sublist(0, bytes.length - 50));
    await expectLater(
      BackupContainer.unpack(container, path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('un archivo con otra marca lanza CorruptBackupException', () async {
    File(path('c.bin')).writeAsBytesSync(List.filled(64, 7));
    await expectLater(
      BackupContainer.unpack(path('c.bin'), path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
  });
}
```

**File: `test/features/backup/backup_manifest_test.dart`**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';

void main() {
  final manifest = BackupManifest(
    formatVersion: 1,
    appVersion: '1.2.1',
    dbVersion: 4,
    createdAt: DateTime(2026, 12, 14, 10, 30),
    includesImages: true,
    counts: const {'pacientes': 3, 'tratamientos': 5},
  );

  test('toJson y fromJson hacen ida y vuelta', () {
    final back = BackupManifest.fromJson(manifest.toJson());
    expect(back.formatVersion, 1);
    expect(back.appVersion, '1.2.1');
    expect(back.dbVersion, 4);
    expect(back.createdAt, DateTime(2026, 12, 14, 10, 30));
    expect(back.includesImages, isTrue);
    expect(back.counts, {'pacientes': 3, 'tratamientos': 5});
  });

  test('fromJson con campos faltantes lanza CorruptBackupException', () {
    expect(
      () => BackupManifest.fromJson({'formatVersion': 1}),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('isPortablePref solo acepta tema, periodo y recordatorios', () {
    expect(BackupLayout.isPortablePref('theme_mode'), isTrue);
    expect(BackupLayout.isPortablePref('last_viewed_period_id'), isTrue);
    expect(BackupLayout.isPortablePref('reminder_hour'), isTrue);
    expect(BackupLayout.isPortablePref('backup_recovery_pub'), isFalse);
    expect(BackupLayout.isPortablePref('cualquier_otra'), isFalse);
  });
}
```

- [ ] **Step 2: Verificar que fallan**

Run: `flutter test --no-pub test/features/backup/backup_container_test.dart test/features/backup/backup_manifest_test.dart`
Expected: FAIL (archivos de producción inexistentes).

- [ ] **Step 3: Implementar**

**File: `lib/features/backup/domain/backup_manifest.dart`**

```dart
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

/// Nombres de entradas del contenedor y reglas de qué preferencias viajan.
class BackupLayout {
  BackupLayout._();

  static const manifest = 'manifest.json';
  static const prefs = 'prefs.json';
  static const database = 'database/odontologia_student.db';
  static const imagesPrefix = 'images/';

  /// Preferencias que se incluyen en el respaldo: tema, último periodo visto
  /// y ajustes de recordatorios. Las claves de estado del respaldo no.
  static bool isPortablePref(String key) =>
      key == 'theme_mode' ||
      key == 'last_viewed_period_id' ||
      key.startsWith('reminder_');
}

/// Metadatos del respaldo (viajan cifrados dentro del contenedor).
class BackupManifest {
  const BackupManifest({
    required this.formatVersion,
    required this.appVersion,
    required this.dbVersion,
    required this.createdAt,
    required this.includesImages,
    required this.counts,
  });

  final int formatVersion;
  final String appVersion;
  final int dbVersion;
  final DateTime createdAt;
  final bool includesImages;
  final Map<String, int> counts;

  Map<String, Object> toJson() => {
    'formatVersion': formatVersion,
    'appVersion': appVersion,
    'dbVersion': dbVersion,
    'createdAt': createdAt.toIso8601String(),
    'includesImages': includesImages,
    'counts': counts,
  };

  factory BackupManifest.fromJson(Map<String, dynamic> json) {
    try {
      return BackupManifest(
        formatVersion: json['formatVersion'] as int,
        appVersion: json['appVersion'] as String,
        dbVersion: json['dbVersion'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String),
        includesImages: json['includesImages'] as bool,
        counts: (json['counts'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, v as int),
        ),
      );
    } on Object {
      throw const CorruptBackupException();
    }
  }
}
```

**File: `lib/features/backup/data/backup_container.dart`**

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

/// Una entrada del contenedor: contenido en memoria o un archivo en disco.
class ContainerEntry {
  const ContainerEntry.bytes(this.name, List<int> this.bytes) : filePath = null;
  const ContainerEntry.file(this.name, String this.filePath) : bytes = null;

  final String name;
  final List<int>? bytes;
  final String? filePath;
}

/// Contenedor simple de entradas, sin compresión:
/// `"KLC1" | (u16 nombre | nombre | u64 tamaño | datos)* | u16 = 0`.
class BackupContainer {
  BackupContainer._();

  static const _magic = [0x4B, 0x4C, 0x43, 0x31]; // "KLC1"
  static const _copyBuffer = 64 * 1024;

  static Future<void> pack(
    String outputPath,
    List<ContainerEntry> entries,
  ) async {
    final out = await File(outputPath).open(mode: FileMode.write);
    try {
      await out.writeFrom(_magic);
      for (final entry in entries) {
        final name = utf8.encode(entry.name);
        if (name.isEmpty || name.length > 0xFFFF) {
          throw ArgumentError('Nombre de entrada inválido: ${entry.name}');
        }
        final size =
            entry.bytes?.length ?? await File(entry.filePath!).length();
        await out.writeFrom(_u16(name.length));
        await out.writeFrom(name);
        await out.writeFrom(_u64(size));
        if (entry.bytes != null) {
          await out.writeFrom(entry.bytes!);
        } else {
          await for (final chunk in File(entry.filePath!).openRead()) {
            await out.writeFrom(chunk);
          }
        }
      }
      await out.writeFrom(_u16(0));
    } finally {
      await out.close();
    }
  }

  static Future<void> unpack(String inputPath, String destDir) async {
    final input = await File(inputPath).open();
    try {
      final magic = await input.read(4);
      if (magic.length != 4 ||
          magic[0] != _magic[0] ||
          magic[1] != _magic[1] ||
          magic[2] != _magic[2] ||
          magic[3] != _magic[3]) {
        throw const CorruptBackupException();
      }
      final root = p.normalize(p.absolute(destDir));
      await Directory(root).create(recursive: true);
      while (true) {
        final nameLength = _readU16(await _readExact(input, 2));
        if (nameLength == 0) return;
        final name = utf8.decode(
          await _readExact(input, nameLength),
          allowMalformed: false,
        );
        var size = _readU64(await _readExact(input, 8));
        final target = _safeTarget(root, name);
        await Directory(p.dirname(target)).create(recursive: true);
        final out = await File(target).open(mode: FileMode.write);
        try {
          while (size > 0) {
            final n = size < _copyBuffer ? size : _copyBuffer;
            await out.writeFrom(await _readExact(input, n));
            size -= n;
          }
        } finally {
          await out.close();
        }
      }
    } on FormatException {
      throw const CorruptBackupException();
    } finally {
      await input.close();
    }
  }

  /// Resuelve [name] dentro de [root] rechazando rutas absolutas y `..`.
  static String _safeTarget(String root, String name) {
    if (name.contains('\\') || p.isAbsolute(name)) {
      throw const CorruptBackupException();
    }
    final target = p.normalize(p.join(root, name));
    if (!p.isWithin(root, target)) throw const CorruptBackupException();
    return target;
  }

  static Future<Uint8List> _readExact(RandomAccessFile file, int n) async {
    final bytes = await file.read(n);
    if (bytes.length != n) throw const CorruptBackupException();
    return bytes;
  }

  static Uint8List _u16(int v) =>
      Uint8List(2)..buffer.asByteData().setUint16(0, v, Endian.big);

  static Uint8List _u64(int v) =>
      Uint8List(8)..buffer.asByteData().setUint64(0, v, Endian.big);

  static int _readU16(Uint8List b) => b.buffer.asByteData().getUint16(0, Endian.big);

  static int _readU64(Uint8List b) => b.buffer.asByteData().getUint64(0, Endian.big);
}
```

- [ ] **Step 4: Verificar**

Run: `flutter test --no-pub test/features/backup/backup_container_test.dart test/features/backup/backup_manifest_test.dart`
Expected: PASS (5 + 3 tests).

- [ ] **Step 5: Commit**

```bash
dart format lib/features/backup test/features/backup
git add lib/features/backup test/features/backup
git commit -m "feat: agrega el contenedor de entradas y el manifest del respaldo"
```

---

### Task 5: Estado de respaldo, preferencias y aviso

**Files:**
- Create: `lib/features/backup/data/backup_prefs.dart`, `lib/features/backup/domain/backup_reminder.dart`
- Test: `test/features/backup/backup_prefs_test.dart`, `test/features/backup/backup_reminder_test.dart`

**Interfaces:**
- Consumes: `BackupLayout.isPortablePref` (Tarea 4).
- Produces:
  - `BackupPrefs(SharedPreferences)` con `List<int>? recoveryPublicKey`, `bool hasRecoveryKey`, `DateTime? recoveryConfiguredAt`, `DateTime? lastBackupAt`, `DateTime? reminderDismissedAt`, `Future<void> saveRecoveryPublicKey(List<int>, DateTime)`, `Future<void> markBackupCreated(DateTime)`, `Future<void> dismissReminder(DateTime)`, `Map<String, Object> exportPortable()`, `Future<void> importPortable(Map<String, dynamic>)`
  - `shouldRemindBackup({now, lastBackupAt, dismissedAt, hasData, staleAfterDays = 14, snoozeDays = 7})`, `lastBackupLabel(DateTime? last, DateTime now)`

- [ ] **Step 1: Escribir los tests**

**File: `test/features/backup/backup_prefs_test.dart`**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/data/backup_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late BackupPrefs store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = BackupPrefs(prefs);
  });

  test('sin configurar: no hay clave ni fechas', () {
    expect(store.hasRecoveryKey, isFalse);
    expect(store.recoveryPublicKey, isNull);
    expect(store.lastBackupAt, isNull);
    expect(store.recoveryConfiguredAt, isNull);
    expect(store.reminderDismissedAt, isNull);
  });

  test('guarda la clave pública y la fecha de configuración', () async {
    final at = DateTime(2026, 12, 14, 9);
    await store.saveRecoveryPublicKey([1, 2, 3, 4], at);
    expect(store.hasRecoveryKey, isTrue);
    expect(store.recoveryPublicKey, [1, 2, 3, 4]);
    expect(store.recoveryConfiguredAt, at);
  });

  test('markBackupCreated y dismissReminder guardan sus fechas', () async {
    final at = DateTime(2026, 12, 14, 9);
    await store.markBackupCreated(at);
    await store.dismissReminder(at.add(const Duration(hours: 1)));
    expect(store.lastBackupAt, at);
    expect(store.reminderDismissedAt, at.add(const Duration(hours: 1)));
  });

  test('exportPortable incluye solo tema, periodo y recordatorios', () async {
    await prefs.setString('theme_mode', 'dark');
    await prefs.setInt('last_viewed_period_id', 3);
    await prefs.setBool('reminder_enabled', true);
    await prefs.setInt('reminder_hour', 8);
    await prefs.setString('backup_recovery_pub', 'secreto');
    await prefs.setString('otra', 'x');

    expect(store.exportPortable(), {
      'theme_mode': 'dark',
      'last_viewed_period_id': 3,
      'reminder_enabled': true,
      'reminder_hour': 8,
    });
  });

  test('importPortable reemplaza las portables y respeta el resto', () async {
    await prefs.setString('theme_mode', 'light');
    await prefs.setBool('reminder_enabled', true); // no viene en el respaldo
    await prefs.setString('backup_recovery_pub', 'conservar');

    await store.importPortable({
      'theme_mode': 'dark',
      'last_viewed_period_id': 7,
      'backup_recovery_pub': 'intruso', // no es portable: se ignora
      'desconocida': 'x', // no es portable: se ignora
    });

    expect(prefs.getString('theme_mode'), 'dark');
    expect(prefs.getInt('last_viewed_period_id'), 7);
    expect(prefs.containsKey('reminder_enabled'), isFalse);
    expect(prefs.getString('backup_recovery_pub'), 'conservar');
    expect(prefs.containsKey('desconocida'), isFalse);
  });
}
```

**File: `test/features/backup/backup_reminder_test.dart`**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/domain/backup_reminder.dart';

void main() {
  final now = DateTime(2026, 12, 14, 12);

  bool remind({DateTime? last, DateTime? dismissed, bool hasData = true}) =>
      shouldRemindBackup(
        now: now,
        lastBackupAt: last,
        dismissedAt: dismissed,
        hasData: hasData,
      );

  test('nunca respaldó y hay datos: avisa', () => expect(remind(), isTrue));

  test('sin datos no avisa', () => expect(remind(hasData: false), isFalse));

  test('respaldo reciente (14 días o menos) no avisa', () {
    expect(remind(last: now.subtract(const Duration(days: 14))), isFalse);
    expect(remind(last: now.subtract(const Duration(days: 2))), isFalse);
  });

  test('respaldo de hace más de 14 días avisa', () {
    expect(remind(last: now.subtract(const Duration(days: 15))), isTrue);
  });

  test('descartado hace menos de 7 días no avisa; hace 7 o más sí', () {
    final old = now.subtract(const Duration(days: 30));
    expect(
      remind(last: old, dismissed: now.subtract(const Duration(days: 3))),
      isFalse,
    );
    expect(
      remind(last: old, dismissed: now.subtract(const Duration(days: 7))),
      isTrue,
    );
  });

  test('lastBackupLabel describe el último respaldo', () {
    expect(lastBackupLabel(null, now), 'Nunca');
    expect(lastBackupLabel(now, now), 'Hoy');
    expect(lastBackupLabel(now.subtract(const Duration(days: 1)), now), 'Ayer');
    expect(
      lastBackupLabel(now.subtract(const Duration(days: 21)), now),
      'Hace 21 días',
    );
  });
}
```

- [ ] **Step 2: Verificar que fallan**

Run: `flutter test --no-pub test/features/backup/backup_prefs_test.dart test/features/backup/backup_reminder_test.dart`
Expected: FAIL (archivos inexistentes).

- [ ] **Step 3: Implementar**

**File: `lib/features/backup/data/backup_prefs.dart`**

```dart
import 'dart:convert';

import 'package:project_mmh/features/backup/domain/backup_manifest.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Estado del respaldo (clave pública de recuperación y fechas) y manejo de las
/// preferencias que viajan dentro del respaldo.
class BackupPrefs {
  BackupPrefs(this._prefs);

  final SharedPreferences _prefs;

  static const _keyRecoveryPub = 'backup_recovery_pub';
  static const _keyRecoveryAt = 'backup_recovery_at';
  static const _keyLastAt = 'backup_last_at';
  static const _keyDismissedAt = 'backup_reminder_dismissed_at';

  List<int>? get recoveryPublicKey {
    final raw = _prefs.getString(_keyRecoveryPub);
    return raw == null ? null : base64Decode(raw);
  }

  bool get hasRecoveryKey => _prefs.getString(_keyRecoveryPub) != null;

  DateTime? get recoveryConfiguredAt => _readDate(_keyRecoveryAt);
  DateTime? get lastBackupAt => _readDate(_keyLastAt);
  DateTime? get reminderDismissedAt => _readDate(_keyDismissedAt);

  Future<void> saveRecoveryPublicKey(List<int> publicKey, DateTime at) async {
    await _prefs.setString(_keyRecoveryPub, base64Encode(publicKey));
    await _prefs.setString(_keyRecoveryAt, at.toIso8601String());
  }

  Future<void> markBackupCreated(DateTime at) =>
      _prefs.setString(_keyLastAt, at.toIso8601String());

  Future<void> dismissReminder(DateTime at) =>
      _prefs.setString(_keyDismissedAt, at.toIso8601String());

  /// Preferencias que viajan en el respaldo (ver [BackupLayout.isPortablePref]).
  Map<String, Object> exportPortable() {
    final out = <String, Object>{};
    for (final key in _prefs.getKeys()) {
      if (!BackupLayout.isPortablePref(key)) continue;
      final value = _prefs.get(key);
      if (value != null) out[key] = value;
    }
    return out;
  }

  /// Reemplaza las preferencias portables por las del respaldo. Ignora
  /// cualquier clave que no sea portable.
  Future<void> importPortable(Map<String, dynamic> values) async {
    for (final key in _prefs.getKeys().toList()) {
      if (BackupLayout.isPortablePref(key)) await _prefs.remove(key);
    }
    for (final entry in values.entries) {
      if (!BackupLayout.isPortablePref(entry.key)) continue;
      final value = entry.value;
      switch (value) {
        case bool():
          await _prefs.setBool(entry.key, value);
        case int():
          await _prefs.setInt(entry.key, value);
        case double():
          await _prefs.setDouble(entry.key, value);
        case String():
          await _prefs.setString(entry.key, value);
        default:
          break;
      }
    }
  }

  DateTime? _readDate(String key) {
    final raw = _prefs.getString(key);
    return raw == null ? null : DateTime.tryParse(raw);
  }
}
```

**File: `lib/features/backup/domain/backup_reminder.dart`**

```dart
/// ¿Debe la app recordar que hay que respaldar?
///
/// Avisa si hay datos y pasaron más de [staleAfterDays] días desde el último
/// respaldo (o nunca se hizo uno). Si el usuario descartó el aviso, se calla
/// durante [snoozeDays] días.
bool shouldRemindBackup({
  required DateTime now,
  required DateTime? lastBackupAt,
  required DateTime? dismissedAt,
  required bool hasData,
  int staleAfterDays = 14,
  int snoozeDays = 7,
}) {
  if (!hasData) return false;
  if (dismissedAt != null &&
      now.difference(dismissedAt) < Duration(days: snoozeDays)) {
    return false;
  }
  if (lastBackupAt == null) return true;
  return now.difference(lastBackupAt) > Duration(days: staleAfterDays);
}

/// Texto corto del último respaldo: `Nunca`, `Hoy`, `Ayer` o `Hace N días`.
String lastBackupLabel(DateTime? last, DateTime now) {
  if (last == null) return 'Nunca';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(last.year, last.month, last.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Hoy';
  if (days == 1) return 'Ayer';
  return 'Hace $days días';
}
```

- [ ] **Step 4: Verificar**

Run: `flutter test --no-pub test/features/backup/backup_prefs_test.dart test/features/backup/backup_reminder_test.dart`
Expected: PASS (5 + 6 tests).

- [ ] **Step 5: Commit**

```bash
dart format lib/features/backup test/features/backup
git add lib/features/backup test/features/backup
git commit -m "feat: agrega el estado del respaldo, las preferencias portables y la regla del aviso"
```

---

### Task 6: Crear respaldos (`BackupService`)

**Files:**
- Create: `lib/features/backup/data/backup_environment.dart`, `lib/features/backup/data/backup_service.dart`, `test/helpers/backup_env.dart`
- Test: `test/features/backup/backup_service_test.dart`

**Interfaces:**
- Consumes: `BackupCrypto`, `KdfParams`, `BackupContainer`, `ContainerEntry`, `BackupManifest`, `BackupLayout`, `BackupPrefs`, `RecoveryKey`, `DatabaseHelper.path/schemaVersion/close`.
- Produces:
  - `BackupEnvironment({dbHelper, prefs, documentsDir, tempDir, appVersion, kdf = KdfParams.production, clock})` con `BackupPrefs backupPrefs`, `DateTime now()`, `Directory imagesDir`, y `static const imagesFolder = 'patient_images'`.
  - `BackupService(BackupEnvironment)` con `bool hasRecoveryKey`, `Future<void> saveRecoveryKey(RecoveryKey)`, `Future<File> createBackup({required String password, required bool includeImages})`.
  - Helper de test `TestBackupEnv` (en `test/helpers/backup_env.dart`).

- [ ] **Step 1: Helper de test (un "teléfono")**

**File: `test/helpers/backup_env.dart`**

```dart
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_database.dart';

/// Un "teléfono" de prueba: base, preferencias, carpeta de documentos y
/// carpeta temporal propias, para probar respaldar en uno y restaurar en otro.
class TestBackupEnv {
  TestBackupEnv._(
    this.db,
    this.helper,
    this.prefs,
    this.documentsDir,
    this.tempDir,
    this.environment,
  );

  final TestDb db;
  final DatabaseHelper helper;
  final SharedPreferences prefs;
  final Directory documentsDir;
  final Directory tempDir;
  final BackupEnvironment environment;

  /// Crea un entorno vacío. [initialPrefs] siembra las preferencias.
  static Future<TestBackupEnv> create({
    Map<String, Object> initialPrefs = const {},
    DateTime Function()? clock,
    String appVersion = '1.2.1',
  }) async {
    SharedPreferences.setMockInitialValues(Map.of(initialPrefs));
    final prefs = await SharedPreferences.getInstance();
    final db = TestDb.create();
    final helper = db.helper();
    final docs = Directory.systemTemp.createTempSync('klinik_docs_');
    final tmp = Directory.systemTemp.createTempSync('klinik_tmp_');
    return TestBackupEnv._(
      db,
      helper,
      prefs,
      docs,
      tmp,
      BackupEnvironment(
        dbHelper: helper,
        prefs: prefs,
        documentsDir: docs,
        tempDir: tmp,
        appVersion: appVersion,
        kdf: KdfParams.fast,
        clock: clock,
      ),
    );
  }

  /// Inserta un paciente con un nombre reconocible.
  Future<void> addPatient(String id, {String nombre = 'Ana'}) async {
    final database = await helper.database;
    await database.insert('pacientes', {
      'id_expediente': id,
      'nombre': nombre,
      'primer_apellido': 'López',
      'edad': 30,
      'sexo': 'F',
    });
  }

  /// Escribe una imagen de paciente en `patient_images/<id>/<name>`.
  File addImage(String id, String name, List<int> bytes) {
    final file = File(p.join(documentsDir.path, 'patient_images', id, name));
    file.parent.createSync(recursive: true);
    return file..writeAsBytesSync(bytes);
  }

  Future<List<String>> patientIds() async {
    final database = await helper.database;
    final rows = await database.query('pacientes', orderBy: 'id_expediente');
    return rows.map((r) => r['id_expediente'] as String).toList();
  }

  Future<void> dispose() async {
    await helper.close();
    db.dispose();
    for (final d in [documentsDir, tempDir]) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  }
}
```

- [ ] **Step 2: Escribir el test**

**File: `test/features/backup/backup_service_test.dart`**

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_service.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';

import '../../helpers/backup_env.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestBackupEnv env;
  late BackupService service;
  late RecoveryKey recovery;

  setUp(() async {
    env = await TestBackupEnv.create(
      initialPrefs: {
        'theme_mode': 'dark',
        'reminder_hour': 9,
        'backup_recovery_pub': 'no-debe-viajar',
        'otra_pref': 'no-debe-viajar',
      },
      clock: () => DateTime(2026, 12, 14, 10, 30),
    );
    service = BackupService(env.environment);
    recovery = RecoveryKey.generate();
    await env.addPatient('EXP-001', nombre: 'Zacarías');
    env.addImage('EXP-001', 'a.jpg', [1, 2, 3, 4]);
  });

  tearDown(() => env.dispose());

  /// Descifra y desempaqueta un respaldo para inspeccionar su contenido.
  Future<Directory> open(File backup, {String password = 'una-contraseña'}) async {
    final container = p.join(env.tempDir.path, 'inspect.bin');
    await BackupCrypto.decryptFile(
      inputPath: backup.path,
      outputPath: container,
      password: password,
    );
    final out = Directory(p.join(env.tempDir.path, 'inspect'));
    await BackupContainer.unpack(container, out.path);
    return out;
  }

  test('sin clave de recuperación no se puede crear un respaldo', () async {
    expect(service.hasRecoveryKey, isFalse);
    await expectLater(
      service.createBackup(password: 'una-contraseña', includeImages: false),
      throwsStateError,
    );
  });

  test('saveRecoveryKey guarda la clave pública y la fecha', () async {
    await service.saveRecoveryKey(recovery);
    expect(service.hasRecoveryKey, isTrue);
    expect(env.environment.backupPrefs.recoveryPublicKey, hasLength(32));
    expect(
      env.environment.backupPrefs.recoveryConfiguredAt,
      DateTime(2026, 12, 14, 10, 30),
    );
  });

  group('createBackup', () {
    setUp(() => service.saveRecoveryKey(recovery));

    test('ligero: manifest, base y preferencias, sin imágenes', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      final out = await open(file);

      expect(p.basename(file.path), 'Klinik-respaldo-2026-12-14.klk');
      final manifest = BackupManifest.fromJson(
        _readJson(File(p.join(out.path, BackupLayout.manifest))),
      );
      expect(manifest.includesImages, isFalse);
      expect(manifest.appVersion, '1.2.1');
      expect(manifest.dbVersion, 4);
      expect(manifest.counts['pacientes'], 1);
      expect(File(p.join(out.path, BackupLayout.database)).existsSync(), isTrue);
      expect(Directory(p.join(out.path, 'images')).existsSync(), isFalse);
    });

    test('completo: incluye las imágenes con su ruta relativa', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: true,
      );
      final out = await open(file);

      final manifest = BackupManifest.fromJson(
        _readJson(File(p.join(out.path, BackupLayout.manifest))),
      );
      expect(manifest.includesImages, isTrue);
      expect(
        File(p.join(out.path, 'images', 'EXP-001', 'a.jpg')).readAsBytesSync(),
        [1, 2, 3, 4],
      );
    });

    test('las preferencias que viajan son solo las portables', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      final out = await open(file);

      final prefs = _readJson(File(p.join(out.path, BackupLayout.prefs)));
      expect(prefs, {'theme_mode': 'dark', 'reminder_hour': 9});
    });

    test('la base respaldada contiene los datos y se abre con la clave de recuperación', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      final container = p.join(env.tempDir.path, 'rec.bin');
      await BackupCrypto.decryptFile(
        inputPath: file.path,
        outputPath: container,
        recoveryKey: recovery,
      );
      final out = p.join(env.tempDir.path, 'rec');
      await BackupContainer.unpack(container, out);
      expect(File(p.join(out, BackupLayout.database)).lengthSync(), greaterThan(0));
    });

    test('el archivo no contiene datos en claro', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: true,
      );
      final text = String.fromCharCodes(file.readAsBytesSync());
      expect(text.contains('Zacar'), isFalse);
      expect(text.contains('EXP-001'), isFalse);
    });

    test('registra la fecha del último respaldo y no deja basura temporal', () async {
      await service.createBackup(password: 'una-contraseña', includeImages: false);

      expect(
        env.environment.backupPrefs.lastBackupAt,
        DateTime(2026, 12, 14, 10, 30),
      );
      final leftovers = env.tempDir
          .listSync()
          .where((e) => p.basename(e.path).startsWith('klinik_backup_'));
      expect(leftovers, isEmpty);
    });

    test('la base sigue funcionando después de respaldar', () async {
      await service.createBackup(password: 'una-contraseña', includeImages: false);
      expect(await env.patientIds(), ['EXP-001']);
    });

    test('al crear otro respaldo se borran los .klk anteriores', () async {
      final stale = File(p.join(env.tempDir.path, 'Klinik-respaldo-2026-01-01.klk'))
        ..writeAsStringSync('viejo');
      await service.createBackup(password: 'una-contraseña', includeImages: false);
      expect(stale.existsSync(), isFalse);
    });
  });
}

Map<String, dynamic> _readJson(File file) {
  return (jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>();
}
```
Agregar `import 'dart:convert';` al inicio del archivo de test.

- [ ] **Step 3: Verificar que falla**

Run: `flutter test --no-pub test/features/backup/backup_service_test.dart`
Expected: FAIL (archivos de producción inexistentes).

- [ ] **Step 4: Implementar**

**File: `lib/features/backup/data/backup_environment.dart`**

```dart
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dependencias compartidas por el respaldo y la restauración. Agruparlas
/// permite probar contra una base y carpetas temporales.
class BackupEnvironment {
  BackupEnvironment({
    required this.dbHelper,
    required SharedPreferences prefs,
    required this.documentsDir,
    required this.tempDir,
    required this.appVersion,
    this.kdf = KdfParams.production,
    DateTime Function()? clock,
  }) : backupPrefs = BackupPrefs(prefs),
       prefs = prefs,
       _clock = clock ?? DateTime.now;

  /// Carpeta de imágenes de pacientes dentro de documentos (la misma que usa
  /// `ImageService`).
  static const imagesFolder = 'patient_images';

  final DatabaseHelper dbHelper;
  final SharedPreferences prefs;
  final BackupPrefs backupPrefs;
  final Directory documentsDir;
  final Directory tempDir;
  final String appVersion;
  final KdfParams kdf;
  final DateTime Function() _clock;

  DateTime now() => _clock();

  Directory get imagesDir =>
      Directory(p.join(documentsDir.path, imagesFolder));
}
```

**File: `lib/features/backup/data/backup_service.dart`**

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;

/// Crea respaldos cifrados y administra la clave de recuperación.
class BackupService {
  BackupService(this._env);

  final BackupEnvironment _env;

  bool get hasRecoveryKey => _env.backupPrefs.hasRecoveryKey;

  /// Registra la clave pública de [key]. Llamar solo cuando el usuario ya
  /// confirmó que guardó la clave: la semilla no se almacena.
  Future<void> saveRecoveryKey(RecoveryKey key) async {
    final publicKey = await key.publicKey();
    await _env.backupPrefs.saveRecoveryPublicKey(publicKey.bytes, _env.now());
  }

  /// Crea el respaldo en la carpeta temporal y devuelve el archivo `.klk`.
  /// El llamador lo comparte; se borra al crear el siguiente.
  Future<File> createBackup({
    required String password,
    required bool includeImages,
  }) async {
    final recoveryPub = _env.backupPrefs.recoveryPublicKey;
    if (recoveryPub == null) {
      throw StateError(
        'Configura la clave de recuperación antes de crear un respaldo.',
      );
    }
    final now = _env.now();
    _deleteOldBackups();

    final work = await Directory(
      p.join(_env.tempDir.path, 'klinik_backup_${now.microsecondsSinceEpoch}'),
    ).create(recursive: true);
    try {
      // Copia de la base: se cierra la conexión un instante para que el
      // archivo quede consistente (VACUUM INTO exige SQLite 3.27+).
      final dbCopy = File(p.join(work.path, 'database.db'));
      final dbPath = await _env.dbHelper.path;
      await _env.dbHelper.close();
      await File(dbPath).copy(dbCopy.path);
      final counts = await _countRows(_env.dbHelper);

      final manifest = BackupManifest(
        formatVersion: BackupCrypto.formatVersion,
        appVersion: _env.appVersion,
        dbVersion: DatabaseHelper.schemaVersion,
        createdAt: now,
        includesImages: includeImages,
        counts: counts,
      );
      final entries = <ContainerEntry>[
        ContainerEntry.bytes(
          BackupLayout.manifest,
          utf8.encode(jsonEncode(manifest.toJson())),
        ),
        ContainerEntry.bytes(
          BackupLayout.prefs,
          utf8.encode(jsonEncode(_env.backupPrefs.exportPortable())),
        ),
        ContainerEntry.file(BackupLayout.database, dbCopy.path),
        if (includeImages) ..._imageEntries(),
      ];

      final containerPath = p.join(work.path, 'container.bin');
      final outputPath = p.join(_env.tempDir.path, _fileName(now));
      final kdf = _env.kdf;
      // El zip, el cifrado y Argon2id corren en un isolate para no congelar la
      // interfaz. Solo se capturan valores simples (rutas y bytes).
      await Isolate.run(() async {
        await BackupContainer.pack(containerPath, entries);
        await BackupCrypto.encryptFile(
          inputPath: containerPath,
          outputPath: outputPath,
          password: password,
          recoveryPublicKey: recoveryPub,
          kdf: kdf,
        );
      });

      await _env.backupPrefs.markBackupCreated(now);
      return File(outputPath);
    } finally {
      if (work.existsSync()) work.deleteSync(recursive: true);
    }
  }

  List<ContainerEntry> _imageEntries() {
    final root = _env.imagesDir;
    if (!root.existsSync()) return const [];
    return [
      for (final entity in root.listSync(recursive: true))
        if (entity is File)
          ContainerEntry.file(
            BackupLayout.imagesPrefix +
                p.posix.joinAll(p.split(p.relative(entity.path, from: root.path))),
            entity.path,
          ),
    ];
  }

  void _deleteOldBackups() {
    for (final entity in _env.tempDir.listSync()) {
      final name = p.basename(entity.path);
      if (entity is File &&
          name.startsWith('Klinik-respaldo-') &&
          name.endsWith('.klk')) {
        entity.deleteSync();
      }
    }
  }

  static String _fileName(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Klinik-respaldo-${d.year}-${two(d.month)}-${two(d.day)}.klk';
  }

  static Future<Map<String, int>> _countRows(DatabaseHelper helper) async {
    final db = await helper.database;
    final counts = <String, int>{};
    for (final table in const [
      'pacientes',
      'tratamientos',
      'sesiones',
      'notas',
    ]) {
      counts[table] =
          Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $table')) ??
          0;
    }
    return counts;
  }
}
```

- [ ] **Step 5: Verificar**

Run: `flutter test --no-pub test/features/backup/backup_service_test.dart`
Expected: PASS (10 tests).

Si `Isolate.run` no puede enviar el cierre (error `Illegal argument in isolate message`), mover las variables capturadas a locales simples (`String`, `List<int>`, `List<ContainerEntry>`, `KdfParams`) y verificar que el cierre no referencia `this` ni `_env`; el comportamiento no cambia.

- [ ] **Step 6: Commit**

```bash
dart format lib/features/backup test/features/backup test/helpers/backup_env.dart
git add lib/features/backup test/features/backup test/helpers/backup_env.dart
git commit -m "feat: agrega la creación de respaldos cifrados (ligero y completo)"
```

---

### Task 7: Restaurar (`RestoreService`)

**Files:**
- Create: `lib/features/backup/data/restore_service.dart`
- Test: `test/features/backup/restore_service_test.dart`

**Interfaces:**
- Consumes: `BackupEnvironment`, `BackupCrypto`, `BackupContainer`, `BackupManifest`, `BackupLayout`, `RecoveryKey`, `DatabaseHelper`, `createLegacyDb` y `schemaV1` (de `test/helpers/legacy_schemas.dart`).
- Produces:
  - `PreparedRestore { BackupManifest manifest; String workDir; List<int> recoveryPublicKey; }`
  - `RestoreService(BackupEnvironment, {Future<void> Function()? debugAfterSwap})`
  - `Future<PreparedRestore> prepareRestore({required File backupFile, String? password, RecoveryKey? recoveryKey})`
  - `Future<void> commitRestore(PreparedRestore)` (lanza `BackupRestoreFailedException` si revierte)
  - `Future<void> discardRestore(PreparedRestore)`

- [ ] **Step 1: Escribir el test**

**File: `test/features/backup/restore_service_test.dart`**

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_service.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/data/restore_service.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';

import '../../helpers/backup_env.dart';
import '../../helpers/legacy_schemas.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  const password = 'una-contraseña';

  late TestBackupEnv source; // teléfono viejo
  late TestBackupEnv target; // teléfono nuevo
  late RecoveryKey recovery;

  setUp(() async {
    source = await TestBackupEnv.create(
      initialPrefs: {'theme_mode': 'dark', 'reminder_hour': 9},
      clock: () => DateTime(2026, 12, 14, 10, 30),
    );
    target = await TestBackupEnv.create(
      initialPrefs: {'theme_mode': 'light'},
      clock: () => DateTime(2026, 12, 20, 8),
    );
    recovery = RecoveryKey.generate();
    await source.addPatient('EXP-001', nombre: 'Ana');
    await source.addPatient('EXP-002', nombre: 'Luis');
    source.addImage('EXP-001', 'a.jpg', [1, 2, 3]);

    final sourceService = BackupService(source.environment);
    await sourceService.saveRecoveryKey(recovery);

    await target.addPatient('VIEJO-1', nombre: 'Solo en el teléfono nuevo');
    target.addImage('VIEJO-1', 'local.jpg', [9, 9]);
  });

  tearDown(() async {
    await source.dispose();
    await target.dispose();
  });

  Future<File> backup({required bool includeImages}) =>
      BackupService(source.environment).createBackup(
        password: password,
        includeImages: includeImages,
      );

  RestoreService restorer({Future<void> Function()? afterSwap}) =>
      RestoreService(target.environment, debugAfterSwap: afterSwap);

  Future<void> restore(
    File file, {
    String? pw = password,
    RecoveryKey? key,
    RestoreService? service,
  }) async {
    final s = service ?? restorer();
    final prepared = await s.prepareRestore(
      backupFile: file,
      password: key == null ? pw : null,
      recoveryKey: key,
    );
    await s.commitRestore(prepared);
  }

  test('restaurar un respaldo completo reemplaza datos, imágenes y preferencias', () async {
    final file = await backup(includeImages: true);

    await restore(file);

    expect(await target.patientIds(), ['EXP-001', 'EXP-002']);
    final img = File(p.join(target.documentsDir.path, 'patient_images', 'EXP-001', 'a.jpg'));
    expect(img.readAsBytesSync(), [1, 2, 3]);
    expect(
      File(p.join(target.documentsDir.path, 'patient_images', 'VIEJO-1', 'local.jpg')).existsSync(),
      isFalse,
    );
    expect(target.prefs.getString('theme_mode'), 'dark');
    expect(target.prefs.getInt('reminder_hour'), 9);
  });

  test('restaurar con la clave de recuperación funciona', () async {
    final file = await backup(includeImages: false);
    await restore(file, key: recovery);
    expect(await target.patientIds(), ['EXP-001', 'EXP-002']);
  });

  test('el teléfono nuevo adopta la clave pública y puede respaldar de nuevo', () async {
    final file = await backup(includeImages: false);
    await restore(file);

    expect(target.environment.backupPrefs.hasRecoveryKey, isTrue);
    final again = await BackupService(target.environment).createBackup(
      password: 'otra-contraseña',
      includeImages: false,
    );
    // Se abre con la misma clave de recuperación original.
    final out = p.join(target.tempDir.path, 'dec.bin');
    await BackupCrypto.decryptFile(
      inputPath: again.path,
      outputPath: out,
      recoveryKey: recovery,
    );
    expect(File(out).existsSync(), isTrue);
  });

  test('contraseña incorrecta: error y el teléfono queda intacto', () async {
    final file = await backup(includeImages: true);

    await expectLater(
      restorer().prepareRestore(backupFile: file, password: 'mala'),
      throwsA(isA<WrongCredentialsException>()),
    );

    expect(await target.patientIds(), ['VIEJO-1']);
    expect(target.prefs.getString('theme_mode'), 'light');
  });

  test('un respaldo ligero conserva las imágenes del teléfono', () async {
    final file = await backup(includeImages: false);

    await restore(file);

    expect(await target.patientIds(), ['EXP-001', 'EXP-002']);
    final local = File(p.join(target.documentsDir.path, 'patient_images', 'VIEJO-1', 'local.jpg'));
    expect(local.readAsBytesSync(), [9, 9]);
  });

  test('un respaldo de una base más nueva se rechaza sin tocar nada', () async {
    // Marca la base de origen con una versión futura antes de respaldar.
    final db = await source.helper.database;
    await db.execute('PRAGMA user_version = 99');
    final file = await backup(includeImages: false);

    await expectLater(
      restorer().prepareRestore(backupFile: file, password: password),
      throwsA(isA<UnsupportedBackupException>()),
    );
    expect(await target.patientIds(), ['VIEJO-1']);
  });

  test('prepareRestore devuelve el manifest para mostrar en la confirmación', () async {
    final file = await backup(includeImages: true);

    final prepared = await restorer().prepareRestore(
      backupFile: file,
      password: password,
    );

    expect(prepared.manifest.includesImages, isTrue);
    expect(prepared.manifest.counts['pacientes'], 2);
    expect(prepared.manifest.createdAt, DateTime(2026, 12, 14, 10, 30));
    await restorer().discardRestore(prepared);
    // Descartar no cambia nada.
    expect(await target.patientIds(), ['VIEJO-1']);
  });

  test('discardRestore borra la carpeta de trabajo', () async {
    final file = await backup(includeImages: false);
    final s = restorer();
    final prepared = await s.prepareRestore(backupFile: file, password: password);
    expect(Directory(prepared.workDir).existsSync(), isTrue);

    await s.discardRestore(prepared);

    expect(Directory(prepared.workDir).existsSync(), isFalse);
  });

  test('si algo falla después del reemplazo, se revierte todo', () async {
    final file = await backup(includeImages: true);
    final s = restorer(afterSwap: () async => throw StateError('fallo simulado'));
    final prepared = await s.prepareRestore(backupFile: file, password: password);

    await expectLater(
      s.commitRestore(prepared),
      throwsA(isA<BackupRestoreFailedException>()),
    );

    expect(await target.patientIds(), ['VIEJO-1']);
    final local = File(p.join(target.documentsDir.path, 'patient_images', 'VIEJO-1', 'local.jpg'));
    expect(local.readAsBytesSync(), [9, 9]);
    expect(
      Directory(p.join(target.documentsDir.path, 'patient_images', 'EXP-001')).existsSync(),
      isFalse,
    );
    expect(target.prefs.getString('theme_mode'), 'light');
  });

  test('una restauración correcta deja una copia de lo anterior', () async {
    final file = await backup(includeImages: true);
    await restore(file);

    final safety = Directory(p.join(target.documentsDir.path, 'pre_restore_backup'));
    expect(safety.existsSync(), isTrue);
    expect(
      File(p.join(safety.path, 'patient_images', 'VIEJO-1', 'local.jpg')).readAsBytesSync(),
      [9, 9],
    );
    expect(File(p.join(safety.path, 'odontologia_student.db')).existsSync(), isTrue);
  });

  test('un respaldo de una versión anterior (v1) se migra al restaurar', () async {
    // Arma a mano un respaldo cuya base es del esquema v1.
    final work = Directory.systemTemp.createTempSync('klinik_legacy_');
    addTearDown(() => work.deleteSync(recursive: true));
    final legacyDb = p.join(work.path, 'legacy.db');
    await createLegacyDb(legacyDb, 1, schemaV1);
    final manifest = BackupManifest(
      formatVersion: 1,
      appVersion: '1.0.0',
      dbVersion: 1,
      createdAt: DateTime(2026, 1, 1),
      includesImages: false,
      counts: const {'pacientes': 1},
    );
    final container = p.join(work.path, 'c.bin');
    await BackupContainer.pack(container, [
      ContainerEntry.bytes(BackupLayout.manifest, utf8.encode(jsonEncode(manifest.toJson()))),
      ContainerEntry.bytes(BackupLayout.prefs, utf8.encode('{}')),
      ContainerEntry.file(BackupLayout.database, legacyDb),
    ]);
    final klk = File(p.join(work.path, 'legacy.klk'));
    await BackupCrypto.encryptFile(
      inputPath: container,
      outputPath: klk.path,
      password: password,
      recoveryPublicKey: (await recovery.publicKey()).bytes,
      kdf: KdfParams.fast,
    );

    await restore(klk);

    final db = await target.helper.database;
    expect(await db.getVersion(), 4);
    expect(await target.patientIds(), ['EXP-1']);
    expect(await db.query('notas'), isEmpty); // tabla creada por la migración
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/backup/restore_service_test.dart`
Expected: FAIL (`restore_service.dart` no existe).

- [ ] **Step 3: Implementar**

**File: `lib/features/backup/data/restore_service.dart`**

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/data/backup_crypto.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';
import 'package:sqflite/sqflite.dart' show openReadOnlyDatabase;

/// Un respaldo ya descifrado y validado, listo para aplicarse o descartarse.
class PreparedRestore {
  const PreparedRestore({
    required this.manifest,
    required this.workDir,
    required this.recoveryPublicKey,
  });

  final BackupManifest manifest;
  final String workDir;
  final List<int> recoveryPublicKey;
}

/// Restauración todo o nada: [prepareRestore] descifra y valida (no toca
/// nada), el usuario confirma y [commitRestore] reemplaza los datos con
/// reversión si algo falla.
class RestoreService {
  RestoreService(this._env, {@visibleForTesting this.debugAfterSwap});

  final BackupEnvironment _env;

  /// Solo tests: se ejecuta tras reemplazar los datos, para simular fallos.
  final Future<void> Function()? debugAfterSwap;

  static const _safetyFolder = 'pre_restore_backup';

  Future<PreparedRestore> prepareRestore({
    required File backupFile,
    String? password,
    RecoveryKey? recoveryKey,
  }) async {
    final work = await Directory(
      p.join(
        _env.tempDir.path,
        'klinik_restore_${_env.now().microsecondsSinceEpoch}',
      ),
    ).create(recursive: true);
    try {
      final containerPath = p.join(work.path, 'container.bin');
      final extracted = p.join(work.path, 'extracted');
      final input = backupFile.path;

      final recoveryPub = await Isolate.run(() async {
        final pub = await BackupCrypto.decryptFile(
          inputPath: input,
          outputPath: containerPath,
          password: password,
          recoveryKey: recoveryKey,
        );
        await BackupContainer.unpack(containerPath, extracted);
        return pub;
      });

      final manifest = BackupManifest.fromJson(
        _readJson(File(p.join(extracted, BackupLayout.manifest))),
      );
      final dbFile = File(p.join(extracted, BackupLayout.database));
      if (!dbFile.existsSync()) throw const CorruptBackupException();
      await _validateDatabase(dbFile.path);

      return PreparedRestore(
        manifest: manifest,
        workDir: work.path,
        recoveryPublicKey: recoveryPub,
      );
    } catch (_) {
      if (work.existsSync()) work.deleteSync(recursive: true);
      rethrow;
    }
  }

  Future<void> discardRestore(PreparedRestore prepared) async {
    final dir = Directory(prepared.workDir);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }

  Future<void> commitRestore(PreparedRestore prepared) async {
    final extracted = p.join(prepared.workDir, 'extracted');
    final newDb = File(p.join(extracted, BackupLayout.database));
    final newImages = Directory(p.join(extracted, 'images'));
    final includesImages = prepared.manifest.includesImages;
    final dbPath = await _env.dbHelper.path;
    final imagesDir = _env.imagesDir;

    // Copia de seguridad de lo actual (se conserva solo la más reciente).
    final safety = Directory(p.join(_env.documentsDir.path, _safetyFolder));
    if (safety.existsSync()) safety.deleteSync(recursive: true);
    await safety.create(recursive: true);
    final safetyDb = File(p.join(safety.path, 'odontologia_student.db'));
    final prefsBefore = _env.backupPrefs.exportPortable();
    final pubBefore = _env.backupPrefs.recoveryPublicKey;
    final configuredBefore = _env.backupPrefs.recoveryConfiguredAt;

    await _env.dbHelper.close();
    final hadDb = File(dbPath).existsSync();
    if (hadDb) await File(dbPath).copy(safetyDb.path);
    var movedImages = false;

    try {
      _deleteSidecars(dbPath);
      await newDb.copy(dbPath);

      if (includesImages) {
        if (imagesDir.existsSync()) {
          await _moveDirectory(
            imagesDir,
            Directory(p.join(safety.path, BackupEnvironment.imagesFolder)),
          );
          movedImages = true;
        }
        if (newImages.existsSync()) {
          await _moveDirectory(newImages, imagesDir);
        }
      }

      // Abrir aplica las migraciones si el respaldo es de una versión menor.
      await _env.dbHelper.database;

      final prefsFile = File(p.join(extracted, BackupLayout.prefs));
      if (prefsFile.existsSync()) {
        await _env.backupPrefs.importPortable(_readJson(prefsFile));
      }
      await _env.backupPrefs.saveRecoveryPublicKey(
        prepared.recoveryPublicKey,
        configuredBefore ?? _env.now(),
      );

      await debugAfterSwap?.call();
    } catch (error) {
      await _rollback(
        dbPath: dbPath,
        hadDb: hadDb,
        safetyDb: safetyDb,
        imagesDir: imagesDir,
        safetyImages: Directory(
          p.join(safety.path, BackupEnvironment.imagesFolder),
        ),
        movedImages: movedImages,
        prefsBefore: prefsBefore,
        pubBefore: pubBefore,
        configuredBefore: configuredBefore,
      );
      throw BackupRestoreFailedException(
        'No se pudo restaurar el respaldo. Tus datos no cambiaron. ($error)',
      );
    } finally {
      await discardRestore(prepared);
    }
  }

  Future<void> _rollback({
    required String dbPath,
    required bool hadDb,
    required File safetyDb,
    required Directory imagesDir,
    required Directory safetyImages,
    required bool movedImages,
    required Map<String, Object> prefsBefore,
    required List<int>? pubBefore,
    required DateTime? configuredBefore,
  }) async {
    await _env.dbHelper.close();
    _deleteSidecars(dbPath);
    if (File(dbPath).existsSync()) File(dbPath).deleteSync();
    if (hadDb) await safetyDb.copy(dbPath);
    if (movedImages) {
      if (imagesDir.existsSync()) imagesDir.deleteSync(recursive: true);
      await _moveDirectory(safetyImages, imagesDir);
    }
    await _env.backupPrefs.importPortable(prefsBefore);
    if (pubBefore != null) {
      await _env.backupPrefs.saveRecoveryPublicKey(
        pubBefore,
        configuredBefore ?? _env.now(),
      );
    }
  }

  /// Comprueba que el archivo es una base SQLite íntegra, con la tabla de
  /// pacientes y de una versión que esta app entiende.
  Future<void> _validateDatabase(String path) async {
    try {
      final db = await openReadOnlyDatabase(path);
      try {
        final version = await db.getVersion();
        if (version > DatabaseHelper.schemaVersion) {
          throw const UnsupportedBackupException(
            'Este respaldo es de una versión más nueva de Klinik. '
            'Actualiza la app para restaurarlo.',
          );
        }
        final integrity = await db.rawQuery('PRAGMA integrity_check');
        if (integrity.first.values.first != 'ok') {
          throw const CorruptBackupException();
        }
        final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'pacientes'",
        );
        if (tables.isEmpty) throw const CorruptBackupException();
      } finally {
        await db.close();
      }
    } on BackupException {
      rethrow;
    } on Object {
      throw const CorruptBackupException();
    }
  }

  void _deleteSidecars(String dbPath) {
    for (final suffix in const ['-journal', '-wal', '-shm']) {
      final f = File('$dbPath$suffix');
      if (f.existsSync()) f.deleteSync();
    }
  }

  /// Mueve un directorio; si `rename` falla (otro volumen), copia y borra.
  Future<void> _moveDirectory(Directory from, Directory to) async {
    if (to.existsSync()) to.deleteSync(recursive: true);
    await to.parent.create(recursive: true);
    try {
      await from.rename(to.path);
    } on FileSystemException {
      await _copyDirectory(from, to);
      from.deleteSync(recursive: true);
    }
  }

  Future<void> _copyDirectory(Directory from, Directory to) async {
    await to.create(recursive: true);
    await for (final entity in from.list(recursive: true)) {
      final target = p.join(to.path, p.relative(entity.path, from: from.path));
      if (entity is Directory) {
        await Directory(target).create(recursive: true);
      } else if (entity is File) {
        await Directory(p.dirname(target)).create(recursive: true);
        await entity.copy(target);
      }
    }
  }

  Map<String, dynamic> _readJson(File file) {
    try {
      return (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, dynamic>();
    } on Object {
      throw const CorruptBackupException();
    }
  }
}
```

- [ ] **Step 4: Verificar**

Run: `flutter test --no-pub test/features/backup`
Expected: PASS (todos los tests de `test/features/backup`: 7 + 13 + 5 + 3 + 5 + 6 + 10 + 11).

Notas de diagnóstico si algo falla:
- Si `RecoveryKey` no se puede enviar al isolate, pasar su semilla como `String` (`key.display`) y reconstruirla dentro del cierre con `RecoveryKey.tryParse`.
- Si una `Exception` lanzada dentro de `Isolate.run` llega como `RemoteError`, capturarla dentro del cierre y devolverla como un código simple (`'wrong' | 'corrupt' | 'unsupported'`) y relanzar la excepción tipada fuera del isolate. Los tests de contraseña incorrecta detectan este caso.

- [ ] **Step 5: Commit**

```bash
dart format lib/features/backup test/features/backup
git add lib/features/backup test/features/backup
git commit -m "feat: agrega la restauración todo o nada con copia previa y reversión"
```

---

### Task 8: Reinicio de providers tras restaurar

**Files:**
- Create: `lib/core/presentation/widgets/restartable_provider_scope.dart`
- Modify: `lib/main.dart`
- Test: `test/core/widgets/restartable_provider_scope_test.dart`

**Interfaces:**
- Produces: `RestartableProviderScope({create, child, onContainerReady})`, `static void RestartableProviderScope.restart(BuildContext)`.

- [ ] **Step 1: Escribir el test**

**File: `test/core/widgets/restartable_provider_scope_test.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/restartable_provider_scope.dart';

final _counter = StateProvider<int>((ref) => 0);

class _Probe extends ConsumerWidget {
  const _Probe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Text('valor: ${ref.watch(_counter)}'),
        TextButton(
          onPressed: () => ref.read(_counter.notifier).state++,
          child: const Text('sumar'),
        ),
        TextButton(
          onPressed: () => RestartableProviderScope.restart(context),
          child: const Text('reiniciar'),
        ),
      ],
    );
  }
}

void main() {
  testWidgets('reiniciar crea un contenedor nuevo y avisa que está listo', (
    tester,
  ) async {
    var created = 0;
    var ready = 0;
    await tester.pumpWidget(
      RestartableProviderScope(
        create: () {
          created++;
          return ProviderContainer();
        },
        onContainerReady: (_) => ready++,
        child: const MaterialApp(home: Scaffold(body: _Probe())),
      ),
    );
    await tester.pump();
    expect(created, 1);
    expect(ready, 1);

    await tester.tap(find.text('sumar'));
    await tester.tap(find.text('sumar'));
    await tester.pump();
    expect(find.text('valor: 2'), findsOneWidget);

    await tester.tap(find.text('reiniciar'));
    await tester.pump(); // reconstruye con el contenedor nuevo
    await tester.pump(); // callback posterior al frame

    expect(created, 2);
    expect(ready, 2);
    expect(find.text('valor: 0'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/core/widgets/restartable_provider_scope_test.dart`
Expected: FAIL (archivo inexistente).

- [ ] **Step 3: Implementar**

**File: `lib/core/presentation/widgets/restartable_provider_scope.dart`**

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Raíz de Riverpod que se puede reiniciar: descarta el `ProviderContainer`
/// (con todo su estado en caché) y crea uno nuevo. Se usa tras restaurar un
/// respaldo, para que toda la app relea los datos.
/// Uso: `RestartableProviderScope.restart(context)`.
class RestartableProviderScope extends StatefulWidget {
  const RestartableProviderScope({
    super.key,
    required this.create,
    required this.child,
    this.onContainerReady,
  });

  /// Crea un contenedor nuevo (con sus overrides).
  final ProviderContainer Function() create;
  final Widget child;

  /// Se invoca tras el primer frame y tras cada reinicio, con el contenedor
  /// vigente.
  final void Function(ProviderContainer container)? onContainerReady;

  static void restart(BuildContext context) {
    context.findAncestorStateOfType<_RestartableProviderScopeState>()?._restart();
  }

  @override
  State<RestartableProviderScope> createState() =>
      _RestartableProviderScopeState();
}

class _RestartableProviderScopeState extends State<RestartableProviderScope> {
  late ProviderContainer _container = widget.create();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.onContainerReady?.call(_container),
    );
  }

  void _restart() {
    final old = _container;
    setState(() => _container = widget.create());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old.dispose();
      widget.onContainerReady?.call(_container);
    });
  }

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return UncontrolledProviderScope(container: _container, child: widget.child);
  }
}
```

- [ ] **Step 4: Verificar el widget**

Run: `flutter test --no-pub test/core/widgets/restartable_provider_scope_test.dart`
Expected: PASS.

- [ ] **Step 5: Usarlo en `main.dart`**

Reemplazar en `lib/main.dart` el bloque desde `final container = ProviderContainer(` hasta el cierre del `addPostFrameCallback` por:

```dart
  runApp(
    RestartableProviderScope(
      create:
          () => ProviderContainer(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          ),
      // Fuera del critical path del arranque (y tras cada restauración):
      // reprogramar recordatorios con los datos vigentes.
      onContainerReady:
          (container) =>
              container
                  .read(reminderSettingsProvider.notifier)
                  .refreshNotifications(),
      child: const MainApp(),
    ),
  );

  // Procesar el tap de notificación que abrió la app en frío (una vez montado
  // el router).
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.consumePendingLaunch();
  });
```

y añadir el import:

```dart
import 'package:project_mmh/core/presentation/widgets/restartable_provider_scope.dart';
```

- [ ] **Step 6: Verificar**

Run: `flutter analyze --no-fatal-infos && flutter test --no-pub`
Expected: sin issues y toda la suite en verde. (`UncontrolledProviderScope` ya no se usa en `main.dart`; si el import de `flutter_riverpod` sigue siendo necesario por `ConsumerWidget`, se conserva.)

- [ ] **Step 7: Commit**

```bash
dart format lib/core/presentation/widgets/restartable_provider_scope.dart test/core/widgets/restartable_provider_scope_test.dart
git add lib/core/presentation/widgets/restartable_provider_scope.dart lib/main.dart test/core/widgets/restartable_provider_scope_test.dart
git commit -m "feat: agrega la raíz de providers reiniciable para refrescar la app tras restaurar"
```

---

### Task 9: Pantalla "Datos y respaldo"

**Files:**
- Modify: `lib/core/presentation/widgets/app_text_field.dart`, `lib/core/router/app_router.dart`, `lib/features/settings/presentation/screens/settings_screen.dart`
- Create: `lib/features/backup/data/backup_file_picker.dart`, `lib/features/backup/presentation/providers/backup_providers.dart`, `lib/features/backup/presentation/widgets/create_backup_sheet.dart`, `lib/features/backup/presentation/widgets/recovery_key_sheet.dart`, `lib/features/backup/presentation/widgets/restore_credentials_sheet.dart`, `lib/features/backup/presentation/screens/backup_screen.dart`
- Test: `test/core/widgets/app_fields_test.dart` (agregar), `test/features/backup/backup_sheets_test.dart`, `test/features/backup/backup_screen_test.dart`

**Interfaces:**
- Consumes: `BackupService`, `RestoreService`, `PreparedRestore`, `BackupEnvironment`, `RecoveryKey`, `lastBackupLabel`, `RestartableProviderScope`.
- Produces:
  - `AppTextField.password({name, label, validator})`
  - `BackupState`, `backupStateProvider` (`StateNotifierProvider<BackupStateNotifier, BackupState>` con `refresh()` y `dismissReminder()`), `backupEnvironmentProvider`, `backupServiceProvider`, `restoreServiceProvider` (todos `FutureProvider` salvo el estado), `backupFilePickerProvider`.
  - `showCreateBackupSheet`, `showRecoveryKeySheet`, `showRestoreCredentialsSheet`, `BackupScreen`.

- [ ] **Step 1: Campo de contraseña en el sistema de diseño (test primero)**

Agregar al final de `main()` en `test/core/widgets/app_fields_test.dart` (usar el harness y las importaciones que ya tiene el archivo; si el archivo no importa `flutter_form_builder`, agregarlo):

```dart
  testWidgets('AppTextField.password oculta el texto', (tester) async {
    await tester.pumpWidget(
      pumpApp(
        FormBuilder(
          child: AppTextField.password(name: 'pw', label: 'Contraseña'),
        ),
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.obscureText, isTrue);
  });
```
Run: `flutter test --no-pub test/core/widgets/app_fields_test.dart`
Expected: FAIL (`password` no existe). Si el archivo usa otro nombre para el helper de arranque, usar el que ya define (`_harness.dart`).

- [ ] **Step 2: Implementar `AppTextField.password`**

En `lib/core/presentation/widgets/app_text_field.dart`:

1. `enum _Kind { singleLine, multiline, number, phone, decimal, password }`
2. Agregar después de `AppTextField.phone`:

```dart
  factory AppTextField.password({
    required String name,
    required String label,
    String? Function(String?)? validator,
    String? hintText,
  }) => AppTextField._(
    _Kind.password,
    name: name,
    label: label,
    validator: validator,
    hintText: hintText,
  );
```
3. En `build`, agregar `obscureText: _kind == _Kind.password,` y `enableSuggestions: _kind != _Kind.password,` y `autocorrect: _kind != _Kind.password,` a `FormBuilderTextField`; en el `switch` de `keyboardType` añadir `_Kind.password => TextInputType.visiblePassword,` y en el de `inputFormatters` cambiar `_Kind.phone || _Kind.multiline || _Kind.singleLine => null,` por `_Kind.phone || _Kind.multiline || _Kind.singleLine || _Kind.password => null,`.

Run: `flutter test --no-pub test/core/widgets/app_fields_test.dart`
Expected: PASS.

- [ ] **Step 3: Adaptador del selector de archivos y providers**

**File: `lib/features/backup/data/backup_file_picker.dart`**

```dart
import 'package:file_picker/file_picker.dart';

/// Adaptador del selector de archivos del sistema. Aislado para poder
/// sustituirlo en tests y para concentrar aquí cualquier cambio de API del
/// paquete.
class BackupFilePicker {
  const BackupFilePicker();

  /// Pide al usuario un archivo de respaldo y devuelve su ruta, o `null` si
  /// canceló. Se usa `FileType.any` porque `.klk` no tiene tipo MIME conocido.
  Future<String?> pickBackupFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: false,
    );
    return result?.files.single.path;
  }
}
```

Si la versión instalada de `file_picker` expone la API estática (`FilePicker.pickFiles(...)`) en lugar de `FilePicker.platform.pickFiles(...)`, ajustar **solo esta línea** (el analizador lo indica).

**File: `lib/features/backup/presentation/providers/backup_providers.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/backup/data/backup_environment.dart';
import 'package:project_mmh/features/backup/data/backup_file_picker.dart';
import 'package:project_mmh/features/backup/data/backup_prefs.dart';
import 'package:project_mmh/features/backup/data/backup_service.dart';
import 'package:project_mmh/features/backup/data/restore_service.dart';
import 'package:project_mmh/features/core/presentation/providers/package_info_provider.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';

/// Estado visible del respaldo (fechas y si hay clave de recuperación).
class BackupState {
  const BackupState({
    this.lastBackupAt,
    this.recoveryConfiguredAt,
    this.reminderDismissedAt,
    this.hasRecoveryKey = false,
  });

  final DateTime? lastBackupAt;
  final DateTime? recoveryConfiguredAt;
  final DateTime? reminderDismissedAt;
  final bool hasRecoveryKey;
}

class BackupStateNotifier extends StateNotifier<BackupState> {
  BackupStateNotifier(this._store) : super(_read(_store));

  final BackupPrefs _store;

  static BackupState _read(BackupPrefs s) => BackupState(
    lastBackupAt: s.lastBackupAt,
    recoveryConfiguredAt: s.recoveryConfiguredAt,
    reminderDismissedAt: s.reminderDismissedAt,
    hasRecoveryKey: s.hasRecoveryKey,
  );

  /// Relee las preferencias (tras crear un respaldo o cambiar la clave).
  void refresh() => state = _read(_store);

  Future<void> dismissReminder([DateTime? now]) async {
    await _store.dismissReminder(now ?? DateTime.now());
    refresh();
  }
}

final backupStateProvider =
    StateNotifierProvider<BackupStateNotifier, BackupState>((ref) {
      return BackupStateNotifier(
        BackupPrefs(ref.watch(sharedPreferencesProvider)),
      );
    });

final backupEnvironmentProvider = FutureProvider<BackupEnvironment>((
  ref,
) async {
  final info = await ref.watch(packageInfoProvider.future);
  return BackupEnvironment(
    dbHelper: DatabaseHelper(),
    prefs: ref.watch(sharedPreferencesProvider),
    documentsDir: await getApplicationDocumentsDirectory(),
    tempDir: await getTemporaryDirectory(),
    appVersion: info.version,
  );
});

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  return BackupService(await ref.watch(backupEnvironmentProvider.future));
});

final restoreServiceProvider = FutureProvider<RestoreService>((ref) async {
  return RestoreService(await ref.watch(backupEnvironmentProvider.future));
});

final backupFilePickerProvider = Provider<BackupFilePicker>(
  (ref) => const BackupFilePicker(),
);
```

- [ ] **Step 4: Tests de las hojas (fallan)**

**File: `test/features/backup/backup_sheets_test.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/presentation/widgets/create_backup_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/recovery_key_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/restore_credentials_sheet.dart';

Widget host(Widget Function(BuildContext) onTap) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder:
          (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => onTap(context),
                child: const Text('abrir'),
              ),
            ),
          ),
    ),
  );
}

void main() {
  group('CreateBackupSheet', () {
    testWidgets('valida longitud y coincidencia de la contraseña', (tester) async {
      CreateBackupRequest? result;
      await tester.pumpWidget(
        host((context) {
          showCreateBackupSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'corta');
      await tester.enterText(find.byType(TextField).at(1), 'otra');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      expect(result, isNull);

      await tester.enterText(find.byType(TextField).at(0), 'contraseña-larga');
      await tester.enterText(find.byType(TextField).at(1), 'distinta-larga');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'contraseña-larga');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(result?.password, 'contraseña-larga');
      expect(result?.includeImages, isTrue);
    });

    testWidgets('el interruptor cambia el texto y el resultado', (tester) async {
      CreateBackupRequest? result;
      await tester.pumpWidget(
        host((context) {
          showCreateBackupSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Completo'), findsOneWidget);

      await tester.tap(find.byType(Switch).first, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ligero'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'contraseña-larga');
      await tester.enterText(find.byType(TextField).at(1), 'contraseña-larga');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(result?.includeImages, isFalse);
    });
  });

  group('RecoveryKeySheet', () {
    testWidgets('solo se puede continuar al escribir el último grupo', (tester) async {
      final key = RecoveryKey.generate();
      bool? confirmed;
      await tester.pumpWidget(
        host((context) {
          showRecoveryKeySheet(context, key).then((r) => confirmed = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      expect(find.text(key.display), findsOneWidget);
      final button = find.widgetWithText(FilledButton, 'Ya la guardé');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'ZZZZ');
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tester.enterText(find.byType(TextField), key.lastGroup.toLowerCase());
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
    });
  });

  group('RestoreCredentialsSheet', () {
    testWidgets('devuelve la contraseña', (tester) async {
      RestoreCredentials? result;
      await tester.pumpWidget(
        host((context) {
          showRestoreCredentialsSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'mi-contraseña');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(result?.password, 'mi-contraseña');
      expect(result?.recoveryKey, isNull);
    });

    testWidgets('con clave de recuperación inválida muestra error', (tester) async {
      RestoreCredentials? result;
      await tester.pumpWidget(
        host((context) {
          showRestoreCredentialsSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Usar clave de recuperación'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ABCD-EFGH');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('La clave no es válida'), findsOneWidget);
      expect(result, isNull);

      final key = RecoveryKey.generate();
      await tester.enterText(find.byType(TextField), key.display);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(result?.recoveryKey?.display, key.display);
    });
  });
}
```

Run: `flutter test --no-pub test/features/backup/backup_sheets_test.dart`
Expected: FAIL (archivos de las hojas inexistentes).

- [ ] **Step 5: Implementar las hojas**

**File: `lib/features/backup/presentation/widgets/create_backup_sheet.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_switch.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';

typedef CreateBackupRequest = ({String password, bool includeImages});

/// Pide la contraseña del respaldo y si se incluyen las imágenes.
Future<CreateBackupRequest?> showCreateBackupSheet(BuildContext context) {
  return showAppSheet<CreateBackupRequest>(
    context,
    title: 'Crear respaldo',
    builder: (_) => const _CreateBackupForm(),
  );
}

class _CreateBackupForm extends StatefulWidget {
  const _CreateBackupForm();

  @override
  State<_CreateBackupForm> createState() => _CreateBackupFormState();
}

class _CreateBackupFormState extends State<_CreateBackupForm> {
  final _formKey = GlobalKey<FormBuilderState>();
  bool _includeImages = true;

  void _submit() {
    if (_formKey.currentState?.saveAndValidate() ?? false) {
      final values = _formKey.currentState!.value;
      Navigator.of(context).pop((
        password: values['password'] as String,
        includeImages: _includeImages,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Elige una contraseña para proteger el archivo. '
            'La necesitarás para restaurarlo.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          FormBuilder(
            key: _formKey,
            child: Column(
              children: [
                AppTextField.password(
                  name: 'password',
                  label: 'Contraseña',
                  validator:
                      (v) =>
                          (v == null || v.length < 8)
                              ? 'Mínimo 8 caracteres'
                              : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField.password(
                  name: 'confirm',
                  label: 'Confirmar contraseña',
                  validator:
                      (v) =>
                          v != _formKey.currentState?.fields['password']?.value
                              ? 'Las contraseñas no coinciden'
                              : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Incluir imágenes',
                  style: textTheme.titleSmall,
                ),
              ),
              AppSwitch(
                value: _includeImages,
                onChanged: (v) => setState(() => _includeImages = v),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _includeImages
                ? 'Completo: expedientes, odontogramas y las fotos y '
                    'radiografías. Puede pesar bastante.'
                : 'Ligero: solo los datos, sin fotos ni radiografías. Pesa '
                    'poco y es fácil de enviar por correo o chat.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.primary(label: 'Continuar', onPressed: _submit),
        ],
      ),
    );
  }
}
```

**File: `lib/features/backup/presentation/widgets/recovery_key_sheet.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:share_plus/share_plus.dart';

/// Muestra la clave de recuperación (una sola vez) y pide confirmar que se
/// guardó escribiendo su último grupo. Devuelve `true` solo si se confirmó.
Future<bool> showRecoveryKeySheet(
  BuildContext context,
  RecoveryKey recoveryKey,
) async {
  final result = await showAppSheet<bool>(
    context,
    title: 'Tu clave de recuperación',
    builder: (_) => _RecoveryKeyBody(recoveryKey: recoveryKey),
  );
  return result ?? false;
}

class _RecoveryKeyBody extends StatefulWidget {
  const _RecoveryKeyBody({required this.recoveryKey});

  final RecoveryKey recoveryKey;

  @override
  State<_RecoveryKeyBody> createState() => _RecoveryKeyBodyState();
}

class _RecoveryKeyBodyState extends State<_RecoveryKeyBody> {
  final _controller = TextEditingController();

  bool get _confirmed =>
      _controller.text.trim().toUpperCase() == widget.recoveryKey.lastGroup;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final key = widget.recoveryKey.display;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Con esta clave puedes abrir tus respaldos si olvidas la '
            'contraseña. Se muestra una sola vez: guárdala fuera del teléfono. '
            'Si pierdes la contraseña y esta clave, nadie podrá recuperar el '
            'respaldo.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            tint: Theme.of(context).colorScheme.primary,
            child: Center(
              child: SelectableText(key, style: textTheme.titleMedium),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppButton.secondary(
                  label: 'Copiar',
                  icon: Icons.copy,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: key));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Clave copiada')),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton.secondary(
                  label: 'Compartir',
                  icon: Icons.ios_share,
                  onPressed:
                      () => SharePlus.instance.share(
                        ShareParams(
                          text: 'Clave de recuperación de Klinik: $key',
                        ),
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _controller,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Escribe los últimos 4 caracteres para confirmar',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.primary(
            label: 'Ya la guardé',
            onPressed:
                _confirmed ? () => Navigator.of(context).pop(true) : null,
          ),
        ],
      ),
    );
  }
}
```

**File: `lib/features/backup/presentation/widgets/restore_credentials_sheet.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';

/// Credencial para abrir un respaldo: contraseña **o** clave de recuperación.
class RestoreCredentials {
  RestoreCredentials.password(String this.password) : recoveryKey = null;
  RestoreCredentials.recovery(RecoveryKey this.recoveryKey) : password = null;

  final String? password;
  final RecoveryKey? recoveryKey;
}

Future<RestoreCredentials?> showRestoreCredentialsSheet(BuildContext context) {
  return showAppSheet<RestoreCredentials>(
    context,
    title: 'Abrir respaldo',
    builder: (_) => const _RestoreCredentialsForm(),
  );
}

class _RestoreCredentialsForm extends StatefulWidget {
  const _RestoreCredentialsForm();

  @override
  State<_RestoreCredentialsForm> createState() =>
      _RestoreCredentialsFormState();
}

class _RestoreCredentialsFormState extends State<_RestoreCredentialsForm> {
  final _controller = TextEditingController();
  bool _useRecovery = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (_useRecovery) {
      final key = RecoveryKey.tryParse(text);
      if (key == null) {
        setState(() => _error = 'La clave no es válida');
        return;
      }
      Navigator.of(context).pop(RestoreCredentials.recovery(key));
    } else {
      if (_controller.text.isEmpty) {
        setState(() => _error = 'Escribe la contraseña');
        return;
      }
      Navigator.of(context).pop(RestoreCredentials.password(_controller.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _useRecovery
                ? 'Escribe la clave de recuperación que guardaste.'
                : 'Escribe la contraseña con la que creaste el respaldo.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            obscureText: !_useRecovery,
            textCapitalization:
                _useRecovery
                    ? TextCapitalization.characters
                    : TextCapitalization.none,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: _useRecovery ? 'Clave de recuperación' : 'Contraseña',
              errorText: _error,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton.text(
            label:
                _useRecovery
                    ? 'Usar contraseña'
                    : 'Usar clave de recuperación',
            onPressed:
                () => setState(() {
                  _useRecovery = !_useRecovery;
                  _controller.clear();
                  _error = null;
                }),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton.primary(label: 'Continuar', onPressed: _submit),
        ],
      ),
    );
  }
}
```

Run: `flutter test --no-pub test/features/backup/backup_sheets_test.dart`
Expected: PASS (5 tests). Si el test del `Switch` no encuentra el control porque `AppSwitch` es un `CupertinoSwitch`, cambiar el finder a `find.byType(CupertinoSwitch)` (importar `package:flutter/cupertino.dart` en el test).

- [ ] **Step 6: Test de la pantalla (falla)**

**File: `test/features/backup/backup_screen_test.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/backup/presentation/providers/backup_providers.dart';
import 'package:project_mmh/features/backup/presentation/screens/backup_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';

Future<void> pumpScreen(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
      child: MaterialApp(theme: AppTheme.light(), home: const BackupScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('sin respaldo ni clave: muestra Nunca y Sin configurar', (tester) async {
    await pumpScreen(tester, {});

    expect(find.text('Datos y respaldo'), findsOneWidget);
    expect(find.text('Nunca'), findsOneWidget);
    expect(find.text('Crear respaldo'), findsOneWidget);
    expect(find.text('Restaurar desde archivo'), findsOneWidget);
    expect(find.text('Sin configurar'), findsOneWidget);
    expect(find.text('Generar una nueva'), findsNothing);
  });

  testWidgets('con clave y respaldo: muestra fechas y permite regenerar', (tester) async {
    final now = DateTime.now();
    await pumpScreen(tester, {
      'backup_recovery_pub': 'AAAA',
      'backup_recovery_at': DateTime(2026, 12, 14).toIso8601String(),
      'backup_last_at': now.toIso8601String(),
    });

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.textContaining('Configurada el 14 dic 2026'), findsOneWidget);
    expect(find.text('Generar una nueva'), findsOneWidget);
  });

  testWidgets('advierte que restaurar reemplaza los datos', (tester) async {
    await pumpScreen(tester, {});
    expect(
      find.textContaining('Reemplaza todo lo que hay en este teléfono'),
      findsOneWidget,
    );
  });
}
```

Run: `flutter test --no-pub test/features/backup/backup_screen_test.dart`
Expected: FAIL (`backup_screen.dart` inexistente).

- [ ] **Step 7: Implementar la pantalla**

**File: `lib/features/backup/presentation/screens/backup_screen.dart`**

```dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_list_tile.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';
import 'package:project_mmh/core/presentation/widgets/restartable_provider_scope.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/data/restore_service.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';
import 'package:project_mmh/features/backup/domain/backup_reminder.dart';
import 'package:project_mmh/features/backup/presentation/providers/backup_providers.dart';
import 'package:project_mmh/features/backup/presentation/widgets/create_backup_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/recovery_key_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/restore_credentials_sheet.dart';
import 'package:share_plus/share_plus.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Ejecuta un flujo mostrando los errores de respaldo como mensajes.
  Future<void> _run(Future<void> Function() flow) async {
    try {
      await flow();
    } on BackupException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Ocurrió un error inesperado. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createBackup() => _run(() async {
    final request = await showCreateBackupSheet(context);
    if (request == null || !mounted) return;
    final service = await ref.read(backupServiceProvider.future);
    if (!service.hasRecoveryKey) {
      final key = RecoveryKey.generate();
      final confirmed = await showRecoveryKeySheet(context, key);
      if (!confirmed || !mounted) return;
      await service.saveRecoveryKey(key);
      ref.read(backupStateProvider.notifier).refresh();
    }
    setState(() => _busy = true);
    final file = await service.createBackup(
      password: request.password,
      includeImages: request.includeImages,
    );
    ref.read(backupStateProvider.notifier).refresh();
    if (!mounted) return;
    setState(() => _busy = false);
    final share = await showAppConfirm(
      context,
      title: 'Respaldo creado',
      message:
          'Este respaldo solo te sirve si lo guardas fuera del teléfono. '
          'Envíalo a Drive, a tu correo o a un chat contigo mismo.',
      confirmLabel: 'Compartir',
      cancelLabel: 'Ahora no',
    );
    if (share && mounted) {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: 'Respaldo de Klinik'),
      );
    }
  });

  Future<void> _regenerateKey() => _run(() async {
    final ok = await showAppConfirm(
      context,
      title: 'Generar una clave nueva',
      message:
          'Los respaldos que ya hiciste seguirán necesitando la clave '
          'anterior. La nueva solo aplica a los respaldos futuros.',
      confirmLabel: 'Generar',
    );
    if (!ok || !mounted) return;
    final key = RecoveryKey.generate();
    final confirmed = await showRecoveryKeySheet(context, key);
    if (!confirmed || !mounted) return;
    final service = await ref.read(backupServiceProvider.future);
    await service.saveRecoveryKey(key);
    ref.read(backupStateProvider.notifier).refresh();
    _snack('Clave de recuperación actualizada');
  });

  Future<void> _restore() => _run(() async {
    final path = await ref.read(backupFilePickerProvider).pickBackupFile();
    if (path == null || !mounted) return;
    final credentials = await showRestoreCredentialsSheet(context);
    if (credentials == null || !mounted) return;
    final service = await ref.read(restoreServiceProvider.future);

    setState(() => _busy = true);
    final PreparedRestore prepared = await service.prepareRestore(
      backupFile: File(path),
      password: credentials.password,
      recoveryKey: credentials.recoveryKey,
    );
    if (!mounted) {
      await service.discardRestore(prepared);
      return;
    }
    setState(() => _busy = false);

    final confirmed = await showAppConfirm(
      context,
      title: 'Restaurar respaldo',
      message: _confirmMessage(prepared),
      confirmLabel: 'Restaurar',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      await service.discardRestore(prepared);
      return;
    }

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    await service.commitRestore(prepared);
    if (!mounted) return;
    RestartableProviderScope.restart(context);
    router.go('/dashboard');
    messenger.showSnackBar(
      const SnackBar(content: Text('Respaldo restaurado')),
    );
  });

  String _confirmMessage(PreparedRestore prepared) {
    final manifest = prepared.manifest;
    final date = DateFormat('d MMM y', 'es_ES').format(manifest.createdAt);
    final pacientes = manifest.counts['pacientes'] ?? 0;
    final buffer =
        StringBuffer()
          ..write('Esto reemplaza todos los datos de este teléfono por los ')
          ..write('del respaldo del $date ($pacientes pacientes). ')
          ..write('Se guardará una copia de lo actual por si algo sale mal.');
    if (!manifest.includesImages) {
      buffer.write(
        ' Este respaldo no incluye imágenes: las fotos que ya están en este '
        'teléfono se conservan.',
      );
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(backupStateProvider);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final configured = state.recoveryConfiguredAt;

    return AppScaffold(
      title: 'Datos y respaldo',
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  tint: scheme.primary,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Último respaldo', style: textTheme.bodySmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        lastBackupLabel(state.lastBackupAt, DateTime.now()),
                        style: textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton.primary(
                  label: 'Crear respaldo',
                  icon: Icons.backup_outlined,
                  loading: _busy,
                  onPressed: _busy ? null : _createBackup,
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton.secondary(
                  label: 'Restaurar desde archivo',
                  icon: Icons.restore,
                  onPressed: _busy ? null : _restore,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Reemplaza todo lo que hay en este teléfono.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xl),
                AppSettingsGroup(
                  header: 'Clave de recuperación',
                  children: [
                    AppListTile(
                      icon: Icons.key,
                      title:
                          configured == null
                              ? 'Sin configurar'
                              : 'Configurada el '
                                  '${DateFormat('d MMM y', 'es_ES').format(configured)}',
                      subtitle: 'Abre tus respaldos si olvidas la contraseña',
                    ),
                  ],
                ),
                if (state.hasRecoveryKey) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppButton.text(
                    label: 'Generar una nueva',
                    onPressed: _busy ? null : _regenerateKey,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
```

- [ ] **Step 8: Ruta y fila en Ajustes**

En `lib/core/router/app_router.dart`, junto a los imports agregar:

```dart
import 'package:project_mmh/features/backup/presentation/screens/backup_screen.dart';
```
y dentro de `routes:` de `/settings`, después de la ruta `recordatorios`:

```dart
                GoRoute(
                  path: 'respaldo',
                  builder: (context, state) => const BackupScreen(),
                ),
```

En `lib/features/settings/presentation/screens/settings_screen.dart`, dentro de `AppSettingsGroup(header: 'General', ...)` insertar **antes** del `AppListTile` de "Acerca de":

```dart
                    AppListTile(
                      icon: Icons.backup_outlined,
                      title: 'Datos y respaldo',
                      subtitle: 'Respaldar y restaurar tu información',
                      trailing: chevron,
                      onTap: () => context.go('/settings/respaldo'),
                    ),
```

- [ ] **Step 9: Verificar**

Run: `flutter test --no-pub test/features/backup test/core/widgets && flutter analyze --no-fatal-infos`
Expected: PASS y sin issues (el guardrail de diseño incluido). Si el guardrail marca un patrón prohibido en los archivos nuevos, sustituirlo por el componente del sistema; no usar `design-system-ignore` salvo que el patrón sea inevitable y se justifique en el comentario.

- [ ] **Step 10: Commit**

```bash
dart format lib/features/backup lib/core/presentation/widgets/app_text_field.dart test/features/backup test/core/widgets/app_fields_test.dart
git add lib test pubspec.yaml pubspec.lock
git commit -m "feat: agrega la pantalla Datos y respaldo con crear, restaurar y clave de recuperación"
```

---

### Task 10: Aviso en Inicio y tolerancia a imágenes ausentes

**Files:**
- Create: `lib/features/backup/presentation/widgets/backup_reminder_card.dart`
- Modify: `lib/features/dashboard/presentation/screens/dashboard_screen.dart`, `lib/features/pacientes/presentation/screens/patient_detail_screen.dart`
- Test: `test/features/backup/backup_reminder_card_test.dart`

**Interfaces:**
- Consumes: `backupStateProvider`, `shouldRemindBackup`, `patientsProvider` (`AsyncNotifierProvider<PatientsNotifier, List<Patient>>`).
- Produces: `BackupReminderCard` (`ConsumerWidget`).

- [ ] **Step 1: Escribir el test**

**File: `test/features/backup/backup_reminder_card_test.dart`**

```dart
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
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/backup/backup_reminder_card_test.dart`
Expected: FAIL (widget inexistente).

- [ ] **Step 3: Implementar la tarjeta**

**File: `lib/features/backup/presentation/widgets/backup_reminder_card.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/domain/backup_reminder.dart';
import 'package:project_mmh/features/backup/presentation/providers/backup_providers.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

/// Aviso descartable en Inicio: "hace tiempo que no respaldas".
class BackupReminderCard extends ConsumerWidget {
  const BackupReminderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(backupStateProvider);
    final hasData =
        ref.watch(patientsProvider).valueOrNull?.isNotEmpty ?? false;
    final remind = shouldRemindBackup(
      now: DateTime.now(),
      lastBackupAt: state.lastBackupAt,
      dismissedAt: state.reminderDismissedAt,
      hasData: hasData,
    );
    if (!remind) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final last = lastBackupLabel(state.lastBackupAt, DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        tint: Theme.of(context).colorScheme.primary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Respalda tu información', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(
              state.lastBackupAt == null
                  ? 'Aún no has hecho un respaldo. Si pierdes el teléfono, '
                      'perderías tus expedientes.'
                  : 'Último respaldo: ${last.toLowerCase()}. Te recomendamos '
                      'respaldar de nuevo.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton.text(
                  label: 'Descartar',
                  onPressed:
                      () =>
                          ref
                              .read(backupStateProvider.notifier)
                              .dismissReminder(),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton.primary(
                  label: 'Respaldar',
                  onPressed: () => context.go('/settings/respaldo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

Run: `flutter test --no-pub test/features/backup/backup_reminder_card_test.dart`
Expected: PASS (4 tests). Si `PatientsNotifier` no admite `overrideWith(() => …)` con esa firma, usar `patientsProvider.overrideWith(() => _FakePatients(patients))` tal como lo exige Riverpod 2.x para `AsyncNotifierProvider`; el analizador indica la forma exacta.

- [ ] **Step 4: Colocar el aviso en Inicio**

En `lib/features/dashboard/presentation/screens/dashboard_screen.dart`, agregar el import:

```dart
import 'package:project_mmh/features/backup/presentation/widgets/backup_reminder_card.dart';
```
y reemplazar

```dart
                    const SizedBox(height: AppSpacing.sm),

                    // Period Selector
```
por

```dart
                    const SizedBox(height: AppSpacing.sm),

                    const BackupReminderCard(),

                    // Period Selector
```

- [ ] **Step 5: Tolerar imágenes ausentes en el detalle del paciente**

En `lib/features/pacientes/presentation/screens/patient_detail_screen.dart`:

1. En el avatar (`CircleAvatar(radius: 50, backgroundImage: ...`), agregar después de `backgroundImage:` completo:

```dart
              onBackgroundImageError:
                  patient.imagenesPaths.isNotEmpty ? (_, __) {} : null,
```
2. En el visor a pantalla completa, reemplazar:

```dart
                                        child: Image.file(
                                          ImageService.resolveFile(path),
                                        ),
```
por:

```dart
                                        child: Image.file(
                                          ImageService.resolveFile(path),
                                          errorBuilder:
                                              (_, __, ___) => const Padding(
                                                padding: EdgeInsets.all(
                                                  AppSpacing.xxl,
                                                ),
                                                child: Icon(
                                                  Icons.broken_image_outlined,
                                                  size: 48,
                                                ),
                                              ),
                                        ),
```

(La lista de pacientes y las miniaturas ya manejaban archivos ausentes con `onBackgroundImageError` / `errorBuilder`; no se tocan.)

- [ ] **Step 6: Verificar**

Run: `flutter analyze --no-fatal-infos && flutter test --no-pub`
Expected: sin issues y toda la suite en verde.

- [ ] **Step 7: Commit**

```bash
dart format lib/features/backup test/features/backup
git add lib test
git commit -m "feat: agrega el aviso de respaldo en Inicio y tolera imágenes ausentes en el detalle del paciente"
```

---

### Task 11: Verificación final

- [ ] **Step 1: Suite y análisis completos**

Run: `cd code/project_mmh && flutter analyze --no-fatal-infos && flutter test --no-pub`
Expected: sin issues y todos los tests en verde (126 previos + los nuevos).

- [ ] **Step 2: Compilar**

Run: `flutter build apk --debug`
Expected: `Built build/app/outputs/flutter-apk/app-debug.apk`. Si falla por el toolchain de Android (AGP) o por una dependencia nueva, registrar el error exacto: **no** subir versiones del toolchain en este spec; reportarlo.

- [ ] **Step 3: Revisar el árbol**

Run: `git status --short && git log --oneline main..HEAD`
Expected: solo `.agents/` y `docs/release-notes-1.2.1.md` sin versionar; una serie de commits en español sin `Co-Authored-By`.

- [ ] **Step 4: Anotar lo no verificado**

Dejar en el resumen final, sin afirmarlo como probado: rendimiento de Argon2id y del cifrado en un teléfono real, tamaño real de un respaldo completo, comportamiento de `file_picker` y de la hoja de compartir en Android/iOS, y el reinicio de providers con la app corriendo (los tests cubren la mecánica, no la experiencia).

---

## Self-Review

**Cobertura del spec**
- §1 formato y criptografía (Argon2id, AES-GCM por bloques, X25519 + HKDF, marca de último bloque, cabecera autenticada): Tareas 2–3.
- §2 contenido (manifest, base, prefs, imágenes opcionales), flujo de creación y mensaje final: Tareas 4–6 y 9.
- §3 restauración (descifrar y validar, rechazar versión futura, confirmación, copia previa, reemplazo con reversión, ligero conserva imágenes, adopción de la clave pública, refresco de providers y notificaciones): Tareas 7–9.
- §4 pantalla y aviso (estado, crear, restaurar, clave, regenerar, tarjeta descartable de 14 días): Tareas 5, 9 y 10.
- §5 estructura y pruebas (ida y vuelta con contraseña y clave, credencial incorrecta, truncado, alterado, versión futura, reversión, base v1, ligero, clave nueva): Tareas 3, 6, 7. Falta explícito el caso "generar una clave nueva: el respaldo viejo se abre con la clave anterior": está cubierto por `BackupCrypto` (cada archivo guarda su propia clave pública y envoltura) y por el test del teléfono nuevo; se agrega abajo.
- Riesgo de imágenes ausentes tras un respaldo ligero: Tarea 10 (paso 5).
- "Guardar en…": descartado y documentado en la Tarea 0.

**Test que faltaba (agregar en la Tarea 6, grupo `createBackup`)**

```dart
    test('tras generar una clave nueva, el respaldo viejo se abre con la anterior', () async {
      final file = await service.createBackup(
        password: 'una-contraseña',
        includeImages: false,
      );
      await service.saveRecoveryKey(RecoveryKey.generate()); // clave nueva

      final out = p.join(env.tempDir.path, 'old.bin');
      await BackupCrypto.decryptFile(
        inputPath: file.path,
        outputPath: out,
        recoveryKey: recovery, // la anterior
      );
      expect(File(out).existsSync(), isTrue);
    });
```

**Consistencia de tipos:** `BackupEnvironment` (`dbHelper`, `prefs`, `backupPrefs`, `documentsDir`, `tempDir`, `appVersion`, `kdf`, `now()`, `imagesDir`) se define en la Tarea 6 y se usa igual en la 7, en los helpers y en los providers. `PreparedRestore` (`manifest`, `workDir`, `recoveryPublicKey`) se define en la Tarea 7 y la pantalla usa esos nombres. `RestoreCredentials.password/recovery` y `CreateBackupRequest` (`password`, `includeImages`) coinciden entre hojas, pantalla y tests.

**Riesgos conocidos al ejecutar**
- Envío de objetos al isolate (`RecoveryKey`, excepciones): la Tarea 7 indica la alternativa si falla.
- API de `file_picker` según la versión instalada: confinada a `backup_file_picker.dart`.
- Rendimiento del cifrado en Dart puro: se mide en dispositivo; no bloquea este plan.
