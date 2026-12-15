# Bloqueo de la app Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un bloqueo opcional que pide huella, rostro o el código del teléfono al abrir la app desde cero.

**Architecture:** Un `AppAuthenticator` (envoltura de `local_auth`, sustituible en tests) devuelve un `AuthOutcome`. Un `AppLockSession` creado en `main()` recuerda que ya se desbloqueó y sobrevive al reinicio del `ProviderContainer`. `AppLockGate`, dentro de `MaterialApp.router(builder:)`, muestra `LockScreen` en lugar del contenido mientras `appLockedProvider` sea `true`. Un interruptor en Ajustes activa y desactiva el bloqueo tras autenticar.

**Tech Stack:** Flutter 3.44.8, `local_auth` 3.0.3, Riverpod 2.6, `shared_preferences`.

**Spec:** `docs/superpowers/specs/2026-12-14-bloqueo-de-la-app-design.md`

## Global Constraints

- Línea base: `flutter analyze` sin issues y `flutter test --no-pub` con 202 tests en verde (`main` tras el respaldo).
- Commits en español, prefijo en minúscula, en una rama distinta de `main` (`feat/bloqueo-de-la-app`). **Sin** `Co-Authored-By` ni `Claude-Session` (memoria `commit-coauthoria`).
- No ejecutar `dart format` sobre todo `lib/`; formatear solo los archivos nuevos.
- No agregar `.agents/` ni `docs/release-notes-1.2.1.md` al índice.
- Guardarraíl de diseño (`test/design_system_guardrail_test.dart`): sin `TextStyle(fontSize:)`, sin literales de color ni `Colors.*`, sin `showModalBottomSheet(` directo, sin `AppBar(`. Usar `AppButton`, `AppListTile`, `AppSwitch`, tokens `AppSpacing` y `AppOpacity`.
- Clave de preferencia: `app_lock_enabled` (bool). No es portable: no debe entrar en `BackupPrefs.exportPortable()`.
- Bloquea **solo en arranque en frío**. No hay bloqueo por volver de segundo plano.
- Teléfono sin bloqueo (`AuthOutcome.notAvailable`): se permite activar y el arranque desbloquea solo.
- Textos al usuario en español.
- Verificación por tarea: `flutter test --no-pub <archivo>` y `flutter analyze --no-fatal-infos`.
- Compilar Android con heap reducido (la máquina tiene 6,5 GB y `gradle.properties` pide `-Xmx8G`): `cd android && ./gradlew -Dorg.gradle.jvmargs="-Xmx3g -XX:MaxMetaspaceSize=1g" assembleDebug`. No tocar `gradle.properties`.
- iOS no se puede compilar en esta máquina (Linux): queda sin verificar.
- Marca de extracción: cada archivo nuevo aparece como `**File: \`ruta\`**` seguido de un bloque `dart` con su contenido completo.

## File Structure

| Archivo | Responsabilidad |
|---|---|
| `lib/features/app_lock/domain/auth_outcome.dart` | `AuthOutcome` y su mensaje para el usuario |
| `lib/features/app_lock/data/app_authenticator.dart` | `AppAuthenticator`, `LocalAuthAuthenticator`, `outcomeForCode` |
| `lib/features/app_lock/data/app_lock_session.dart` | `AppLockSession` (sobrevive al reinicio de providers) |
| `lib/features/app_lock/presentation/providers/app_lock_providers.dart` | Providers y `AppLockController` |
| `lib/features/app_lock/presentation/screens/lock_screen.dart` | Pantalla de bloqueo |
| `lib/features/app_lock/presentation/widgets/app_lock_gate.dart` | Muestra la pantalla de bloqueo o el contenido |
| `lib/features/app_lock/presentation/widgets/app_lock_tile.dart` | Fila con interruptor para Ajustes |
| `test/helpers/app_lock_fakes.dart` | Autenticadores falsos |

---

### Task 1: Dependencia y configuración de plataforma

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock` (ya agregada con `flutter pub add local_auth`), `android/app/src/main/kotlin/com/example/project_mmh/MainActivity.kt`, `android/app/src/main/res/values/styles.xml`, `android/app/src/main/res/values-night/styles.xml`, `ios/Runner/Info.plist`, `ios/Runner.xcodeproj/project.pbxproj`

- [ ] **Step 1: Confirmar la dependencia**

Run: `grep -n "local_auth" pubspec.yaml`
Expected: `local_auth: ^3.0.3`. Si falta: `flutter pub add local_auth`.

- [ ] **Step 2: Android — actividad**

Reemplazar todo `MainActivity.kt` por:

```kotlin
package com.example.project_mmh

import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity()
```

- [ ] **Step 3: Android — tema de lanzamiento**

En `values/styles.xml` y en `values-night/styles.xml`, cambiar solo el `parent` de `LaunchTheme`:

```xml
<style name="LaunchTheme" parent="Theme.AppCompat.DayNight.NoActionBar">
```
(los `<item>` del estilo no cambian; `NormalTheme` tampoco). El permiso `USE_BIOMETRIC` lo aporta el manifiesto del plugin.

- [ ] **Step 4: iOS**

En `ios/Runner/Info.plist`, antes del `</dict>` final, agregar:

```xml
	<key>NSFaceIDUsageDescription</key>
	<string>Klinik usa Face ID para desbloquear la app y proteger los datos de tus pacientes.</string>
```
y subir el target:

```bash
grep -n "IPHONEOS_DEPLOYMENT_TARGET\|MinimumOSVersion\|platform :ios" ios/Runner.xcodeproj/project.pbxproj ios/Flutter/AppFrameworkInfo.plist ios/Podfile
sed -i 's/IPHONEOS_DEPLOYMENT_TARGET = 12.0;/IPHONEOS_DEPLOYMENT_TARGET = 13.0;/' ios/Runner.xcodeproj/project.pbxproj
```
Si `AppFrameworkInfo.plist` tiene `MinimumOSVersion` 12.0 o el `Podfile` declara `platform :ios, '12.0'`, subirlos también a 13.0.

- [ ] **Step 5: Compilar Android**

Run: `cd android && ./gradlew --stop; ./gradlew -Dorg.gradle.jvmargs="-Xmx3g -XX:MaxMetaspaceSize=1g" assembleDebug 2>&1 | tail -8`
Expected: `BUILD SUCCESSFUL`. Si falla por resolución de `Theme.AppCompat`, agregar `implementation("androidx.appcompat:appcompat:1.7.0")` a `android/app/build.gradle.kts` y repetir.

- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock android ios
git commit -m "feat: agrega local_auth y la configuración de Android e iOS para el bloqueo"
```

---

### Task 2: Autenticador y resultados

**Files:**
- Create: `lib/features/app_lock/domain/auth_outcome.dart`, `lib/features/app_lock/data/app_authenticator.dart`, `lib/features/app_lock/data/app_lock_session.dart`, `test/helpers/app_lock_fakes.dart`
- Test: `test/features/app_lock/app_authenticator_test.dart`

**Interfaces:**
- Produces:
  - `enum AuthOutcome { success, cancelled, failed, lockedOut, notAvailable }` con `bool get passes` (`success` o `notAvailable`) y `String get message`.
  - `abstract class AppAuthenticator { Future<AuthOutcome> authenticate(String reason); }`
  - `LocalAuthAuthenticator([LocalAuthentication? auth])`, `AuthOutcome outcomeForCode(LocalAuthExceptionCode code)`
  - `class AppLockSession { bool unlocked = false; }`
  - Fakes: `FakeAppAuthenticator([Iterable<AuthOutcome>])` con `List<String> reasons`; `PendingAuthenticator` con `complete(AuthOutcome)`.

- [ ] **Step 1: Escribir el test**

**File: `test/features/app_lock/app_authenticator_test.dart`**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';

void main() {
  group('outcomeForCode', () {
    test('sin credenciales ni hardware: no disponible', () {
      for (final code in [
        LocalAuthExceptionCode.noCredentialsSet,
        LocalAuthExceptionCode.noBiometricHardware,
        LocalAuthExceptionCode.noBiometricsEnrolled,
      ]) {
        expect(outcomeForCode(code), AuthOutcome.notAvailable, reason: '$code');
      }
    });

    test('demasiados intentos: bloqueado', () {
      expect(
        outcomeForCode(LocalAuthExceptionCode.temporaryLockout),
        AuthOutcome.lockedOut,
      );
      expect(
        outcomeForCode(LocalAuthExceptionCode.biometricLockout),
        AuthOutcome.lockedOut,
      );
    });

    test('cancelaciones del usuario o del sistema: cancelado', () {
      for (final code in [
        LocalAuthExceptionCode.userCanceled,
        LocalAuthExceptionCode.systemCanceled,
        LocalAuthExceptionCode.userRequestedFallback,
        LocalAuthExceptionCode.timeout,
      ]) {
        expect(outcomeForCode(code), AuthOutcome.cancelled, reason: '$code');
      }
    });

    test('cualquier otro código: fallo', () {
      expect(
        outcomeForCode(LocalAuthExceptionCode.deviceError),
        AuthOutcome.failed,
      );
    });
  });

  group('AuthOutcome', () {
    test('solo success y notAvailable dejan pasar', () {
      expect(AuthOutcome.success.passes, isTrue);
      expect(AuthOutcome.notAvailable.passes, isTrue);
      expect(AuthOutcome.cancelled.passes, isFalse);
      expect(AuthOutcome.failed.passes, isFalse);
      expect(AuthOutcome.lockedOut.passes, isFalse);
    });

    test('los que no pasan tienen mensaje para el usuario', () {
      expect(AuthOutcome.cancelled.message, 'Autenticación cancelada.');
      expect(AuthOutcome.failed.message, 'No se pudo verificar tu identidad.');
      expect(
        AuthOutcome.lockedOut.message,
        'Demasiados intentos. Intenta de nuevo en unos minutos.',
      );
    });
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/app_lock/app_authenticator_test.dart`
Expected: FAIL (archivos de producción inexistentes).

- [ ] **Step 3: Implementar**

**File: `lib/features/app_lock/domain/auth_outcome.dart`**

```dart
/// Resultado de pedir autenticación al sistema.
enum AuthOutcome {
  success,
  cancelled,
  failed,
  lockedOut,

  /// El teléfono no tiene con qué autenticar (sin huella, rostro ni código).
  notAvailable;

  /// `true` si se puede continuar: autenticó, o no hay nada que pedir.
  bool get passes => this == success || this == notAvailable;

  /// Mensaje para mostrar cuando no pasa.
  String get message => switch (this) {
    cancelled => 'Autenticación cancelada.',
    lockedOut => 'Demasiados intentos. Intenta de nuevo en unos minutos.',
    failed => 'No se pudo verificar tu identidad.',
    success || notAvailable => '',
  };
}
```

**File: `lib/features/app_lock/data/app_authenticator.dart`**

```dart
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:local_auth/local_auth.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';

/// Pide autenticación al sistema. Interfaz mínima para sustituirla en tests.
abstract class AppAuthenticator {
  Future<AuthOutcome> authenticate(String reason);
}

/// Traduce el código de error de `local_auth` a un [AuthOutcome].
AuthOutcome outcomeForCode(LocalAuthExceptionCode code) => switch (code) {
  LocalAuthExceptionCode.noCredentialsSet ||
  LocalAuthExceptionCode.noBiometricHardware ||
  LocalAuthExceptionCode.noBiometricsEnrolled => AuthOutcome.notAvailable,
  LocalAuthExceptionCode.temporaryLockout ||
  LocalAuthExceptionCode.biometricLockout => AuthOutcome.lockedOut,
  LocalAuthExceptionCode.userCanceled ||
  LocalAuthExceptionCode.systemCanceled ||
  LocalAuthExceptionCode.userRequestedFallback ||
  LocalAuthExceptionCode.timeout => AuthOutcome.cancelled,
  _ => AuthOutcome.failed,
};

/// Implementación real: biometría con respaldo en el código del teléfono.
class LocalAuthAuthenticator implements AppAuthenticator {
  LocalAuthAuthenticator([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    try {
      if (!await _auth.isDeviceSupported()) return AuthOutcome.notAvailable;
      final ok = await _auth.authenticate(localizedReason: reason);
      return ok ? AuthOutcome.success : AuthOutcome.failed;
    } on LocalAuthException catch (e) {
      return outcomeForCode(e.code);
    } on MissingPluginException {
      // Plataforma sin el plugin (p. ej. escritorio): no dejar al usuario fuera.
      return AuthOutcome.notAvailable;
    }
  }
}
```

**File: `lib/features/app_lock/data/app_lock_session.dart`**

```dart
/// Recuerda que el usuario ya se autenticó en esta ejecución del proceso.
/// Se crea una sola vez en `main()` y se entrega a cada `ProviderContainer`,
/// de modo que reiniciar los providers (p. ej. al restaurar un respaldo) no
/// vuelva a bloquear la app.
class AppLockSession {
  bool unlocked = false;
}
```

**File: `test/helpers/app_lock_fakes.dart`**

```dart
import 'dart:async';
import 'dart:collection';

import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';

/// Devuelve los resultados indicados en orden; cuando se acaban, `success`.
class FakeAppAuthenticator implements AppAuthenticator {
  FakeAppAuthenticator([Iterable<AuthOutcome> outcomes = const []])
    : _outcomes = Queue.of(outcomes);

  final Queue<AuthOutcome> _outcomes;
  final List<String> reasons = [];

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    reasons.add(reason);
    return _outcomes.isEmpty ? AuthOutcome.success : _outcomes.removeFirst();
  }
}

/// No responde hasta que el test llame a [complete].
class PendingAuthenticator implements AppAuthenticator {
  final _completer = Completer<AuthOutcome>();

  void complete(AuthOutcome outcome) => _completer.complete(outcome);

  @override
  Future<AuthOutcome> authenticate(String reason) => _completer.future;
}
```

- [ ] **Step 4: Verificar**

Run: `flutter test --no-pub test/features/app_lock/app_authenticator_test.dart && flutter analyze --no-fatal-infos`
Expected: PASS (6 tests) y sin issues. Si `LocalAuthException` o `LocalAuthExceptionCode` no los exporta `package:local_auth/local_auth.dart`, importar `package:local_auth_platform_interface/local_auth_platform_interface.dart` (y declararlo en `pubspec.yaml`).

- [ ] **Step 5: Commit**

```bash
dart format lib/features/app_lock test/features/app_lock test/helpers/app_lock_fakes.dart
git add lib/features/app_lock test/features/app_lock test/helpers/app_lock_fakes.dart
git commit -m "feat: agrega el autenticador del bloqueo y la sesión de desbloqueo"
```

---

### Task 3: Providers y controlador

**Files:**
- Create: `lib/features/app_lock/presentation/providers/app_lock_providers.dart`
- Test: `test/features/app_lock/app_lock_providers_test.dart`
- Modify: `test/features/backup/backup_prefs_test.dart`

**Interfaces:**
- Consumes: `AppAuthenticator`, `AuthOutcome`, `AppLockSession`, `sharedPreferencesProvider`.
- Produces:
  - `appAuthenticatorProvider` (`Provider<AppAuthenticator>`), `appLockSessionProvider` (`Provider<AppLockSession>`, requiere override)
  - `appLockEnabledProvider` (`StateNotifierProvider<AppLockEnabledNotifier, bool>`, clave `AppLockEnabledNotifier.key = 'app_lock_enabled'`)
  - `appLockedProvider` (`StateNotifierProvider<AppLockNotifier, bool>`) con `unlock()`
  - `appLockControllerProvider` (`Provider<AppLockController>`) con `Future<AuthOutcome> setEnabled(bool)`

- [ ] **Step 1: Escribir los tests**

**File: `test/features/app_lock/app_lock_providers_test.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_lock_fakes.dart';

void main() {
  late SharedPreferences prefs;
  late AppLockSession session;
  late FakeAppAuthenticator auth;

  Future<void> init({bool enabled = false, List<AuthOutcome> outcomes = const []}) async {
    SharedPreferences.setMockInitialValues({
      if (enabled) AppLockEnabledNotifier.key: true,
    });
    prefs = await SharedPreferences.getInstance();
    session = AppLockSession();
    auth = FakeAppAuthenticator(outcomes);
  }

  /// Un contenedor nuevo con el mismo teléfono (prefs y sesión), como tras restaurar.
  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appLockSessionProvider.overrideWithValue(session),
        appAuthenticatorProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('appLockedProvider', () {
    test('con el bloqueo desactivado no bloquea', () async {
      await init();
      expect(container().read(appLockedProvider), isFalse);
    });

    test('con el bloqueo activado arranca bloqueado', () async {
      await init(enabled: true);
      expect(container().read(appLockedProvider), isTrue);
    });

    test('unlock desbloquea y marca la sesión', () async {
      await init(enabled: true);
      final c = container();
      c.read(appLockedProvider.notifier).unlock();
      expect(c.read(appLockedProvider), isFalse);
      expect(session.unlocked, isTrue);
    });

    test('un contenedor nuevo con la misma sesión no vuelve a bloquear (restaurar)', () async {
      await init(enabled: true);
      container().read(appLockedProvider.notifier).unlock();

      expect(container().read(appLockedProvider), isFalse);
    });

    test('sin desbloquear, un contenedor nuevo sigue bloqueado', () async {
      await init(enabled: true);
      container().read(appLockedProvider);
      expect(container().read(appLockedProvider), isTrue);
    });
  });

  group('AppLockController.setEnabled', () {
    test('activar con éxito guarda la preferencia y marca la sesión', () async {
      await init();
      final c = container();

      final outcome = await c.read(appLockControllerProvider).setEnabled(true);

      expect(outcome, AuthOutcome.success);
      expect(c.read(appLockEnabledProvider), isTrue);
      expect(prefs.getBool('app_lock_enabled'), isTrue);
      expect(session.unlocked, isTrue);
    });

    test('activar a mitad de sesión y reiniciar providers no bloquea', () async {
      await init();
      await container().read(appLockControllerProvider).setEnabled(true);

      expect(container().read(appLockedProvider), isFalse);
    });

    test('si se cancela, no cambia nada', () async {
      await init(outcomes: [AuthOutcome.cancelled]);
      final c = container();

      final outcome = await c.read(appLockControllerProvider).setEnabled(true);

      expect(outcome, AuthOutcome.cancelled);
      expect(c.read(appLockEnabledProvider), isFalse);
      expect(prefs.containsKey('app_lock_enabled'), isFalse);
      expect(session.unlocked, isFalse);
    });

    test('si falla o hay bloqueo por intentos, no cambia nada', () async {
      await init(outcomes: [AuthOutcome.failed, AuthOutcome.lockedOut]);
      final c = container();
      final controller = c.read(appLockControllerProvider);

      await controller.setEnabled(true);
      await controller.setEnabled(true);

      expect(c.read(appLockEnabledProvider), isFalse);
    });

    test('sin bloqueo en el teléfono se permite activar igual', () async {
      await init(outcomes: [AuthOutcome.notAvailable]);
      final c = container();

      final outcome = await c.read(appLockControllerProvider).setEnabled(true);

      expect(outcome, AuthOutcome.notAvailable);
      expect(c.read(appLockEnabledProvider), isTrue);
    });

    test('desactivar también exige autenticar', () async {
      await init(enabled: true, outcomes: [AuthOutcome.failed, AuthOutcome.success]);
      final c = container();
      final controller = c.read(appLockControllerProvider);

      await controller.setEnabled(false);
      expect(c.read(appLockEnabledProvider), isTrue);

      await controller.setEnabled(false);
      expect(c.read(appLockEnabledProvider), isFalse);
      expect(prefs.getBool('app_lock_enabled'), isFalse);
      expect(auth.reasons, hasLength(2));
    });
  });
}
```

Agregar al final de `main()` en `test/features/backup/backup_prefs_test.dart`:

```dart
  test('el estado del bloqueo de la app no viaja en el respaldo', () async {
    await prefs.setBool('app_lock_enabled', true);
    await prefs.setString('theme_mode', 'dark');

    expect(store.exportPortable(), {'theme_mode': 'dark'});

    await store.importPortable({'app_lock_enabled': false});
    expect(prefs.getBool('app_lock_enabled'), isTrue);
  });
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/app_lock/app_lock_providers_test.dart`
Expected: FAIL (provider inexistente).

- [ ] **Step 3: Implementar**

**File: `lib/features/app_lock/presentation/providers/app_lock_providers.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final appAuthenticatorProvider = Provider<AppAuthenticator>(
  (ref) => LocalAuthAuthenticator(),
);

/// Se sobrescribe en `main.dart` con una sesión única por proceso.
final appLockSessionProvider = Provider<AppLockSession>(
  (ref) =>
      throw UnimplementedError('appLockSessionProvider requiere un override'),
);

/// ¿Está activado el bloqueo? (preferencia de este teléfono, no portable).
class AppLockEnabledNotifier extends StateNotifier<bool> {
  AppLockEnabledNotifier(this._prefs) : super(_prefs.getBool(key) ?? false);

  static const key = 'app_lock_enabled';
  final SharedPreferences _prefs;

  Future<void> set(bool enabled) async {
    state = enabled;
    await _prefs.setBool(key, enabled);
  }
}

final appLockEnabledProvider =
    StateNotifierProvider<AppLockEnabledNotifier, bool>(
      (ref) => AppLockEnabledNotifier(ref.watch(sharedPreferencesProvider)),
    );

/// ¿Está la app bloqueada ahora? Solo se evalúa al crear el contenedor:
/// activar o desactivar el bloqueo en Ajustes no bloquea a mitad de sesión.
class AppLockNotifier extends StateNotifier<bool> {
  AppLockNotifier(this._session, {required bool enabled})
    : super(enabled && !_session.unlocked);

  final AppLockSession _session;

  void unlock() {
    _session.unlocked = true;
    state = false;
  }
}

final appLockedProvider = StateNotifierProvider<AppLockNotifier, bool>(
  (ref) => AppLockNotifier(
    ref.watch(appLockSessionProvider),
    enabled: ref.read(appLockEnabledProvider),
  ),
);

/// Activa o desactiva el bloqueo tras autenticar al usuario.
class AppLockController {
  AppLockController(this._ref);

  final Ref _ref;

  /// Devuelve el resultado de la autenticación. El cambio se aplica solo si
  /// `outcome.passes`. Marca la sesión como desbloqueada: el usuario acaba de
  /// autenticarse y reiniciar los providers no debe bloquearlo.
  Future<AuthOutcome> setEnabled(bool enabled) async {
    final outcome = await _ref
        .read(appAuthenticatorProvider)
        .authenticate('Confirma tu identidad para cambiar el bloqueo de Klinik');
    if (!outcome.passes) return outcome;
    await _ref.read(appLockEnabledProvider.notifier).set(enabled);
    _ref.read(appLockSessionProvider).unlocked = true;
    return outcome;
  }
}

final appLockControllerProvider = Provider<AppLockController>(
  AppLockController.new,
);
```

- [ ] **Step 4: Verificar**

Run: `flutter test --no-pub test/features/app_lock test/features/backup/backup_prefs_test.dart && flutter analyze --no-fatal-infos`
Expected: PASS (6 + 11 + 6 tests) y sin issues.

- [ ] **Step 5: Commit**

```bash
dart format lib/features/app_lock test/features/app_lock
git add lib/features/app_lock test/features/app_lock test/features/backup/backup_prefs_test.dart
git commit -m "feat: agrega el estado del bloqueo y el controlador para activarlo"
```

---

### Task 4: Pantalla de bloqueo, compuerta y cableado en `main`

**Files:**
- Create: `lib/features/app_lock/presentation/screens/lock_screen.dart`, `lib/features/app_lock/presentation/widgets/app_lock_gate.dart`
- Modify: `lib/main.dart`
- Test: `test/features/app_lock/app_lock_gate_test.dart`

**Interfaces:**
- Consumes: `appLockedProvider`, `appAuthenticatorProvider`, `AuthOutcome`.
- Produces: `LockScreen`, `AppLockGate({required Widget child})`.

- [ ] **Step 1: Escribir el test**

**File: `test/features/app_lock/app_lock_gate_test.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/widgets/app_lock_gate.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_lock_fakes.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  required bool enabled,
  required AppAuthenticator auth,
  AppLockSession? session,
}) async {
  SharedPreferences.setMockInitialValues({
    if (enabled) 'app_lock_enabled': true,
  });
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appLockSessionProvider.overrideWithValue(session ?? AppLockSession()),
        appAuthenticatorProvider.overrideWithValue(auth),
      ],
      // Igual que en main.dart: la compuerta envuelve al router.
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => AppLockGate(child: child!),
        home: const Scaffold(body: Text('contenido')),
      ),
    ),
  );
}

void main() {
  testWidgets('con el bloqueo desactivado muestra el contenido sin autenticar', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator();
    await pumpApp(tester, enabled: false, auth: auth);
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
    expect(auth.reasons, isEmpty);
  });

  testWidgets('bloqueada: no construye el contenido hasta autenticar', (
    tester,
  ) async {
    final auth = PendingAuthenticator();
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pump();
    await tester.pump();

    expect(find.text('Klinik está bloqueada'), findsOneWidget);
    expect(find.text('contenido'), findsNothing);

    auth.complete(AuthOutcome.success);
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
    expect(find.text('Klinik está bloqueada'), findsNothing);
  });

  testWidgets('pide autenticación sola al aparecer', (tester) async {
    final auth = FakeAppAuthenticator();
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(auth.reasons, ['Desbloquea Klinik para ver tus datos']);
  });

  testWidgets('si se cancela, muestra el mensaje y permite reintentar', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator([AuthOutcome.cancelled]);
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(find.text('Autenticación cancelada.'), findsOneWidget);
    expect(find.text('contenido'), findsNothing);

    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
    expect(auth.reasons, hasLength(2));
  });

  testWidgets('si el sistema bloquea por intentos, lo dice', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.lockedOut]);
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(
      find.text('Demasiados intentos. Intenta de nuevo en unos minutos.'),
      findsOneWidget,
    );
  });

  testWidgets('sin bloqueo en el teléfono se desbloquea sola', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.notAvailable]);
    await pumpApp(tester, enabled: true, auth: auth);
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
  });

  testWidgets('con la sesión ya desbloqueada no vuelve a pedir', (tester) async {
    final auth = FakeAppAuthenticator();
    await pumpApp(
      tester,
      enabled: true,
      auth: auth,
      session: AppLockSession()..unlocked = true,
    );
    await tester.pumpAndSettle();

    expect(find.text('contenido'), findsOneWidget);
    expect(auth.reasons, isEmpty);
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/app_lock/app_lock_gate_test.dart`
Expected: FAIL (archivos inexistentes).

- [ ] **Step 3: Implementar**

**File: `lib/features/app_lock/presentation/widgets/app_lock_gate.dart`**

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/screens/lock_screen.dart';

/// Muestra [LockScreen] en lugar de [child] mientras la app esté bloqueada.
/// Mientras tanto el contenido no se construye, así que no consulta datos.
/// Uso: `MaterialApp.router(builder: (_, child) => AppLockGate(child: child!))`.
class AppLockGate extends ConsumerWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(appLockedProvider) ? const LockScreen() : child;
  }
}
```

**File: `lib/features/app_lock/presentation/screens/lock_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';

/// Pantalla de bloqueo. Pide la autenticación al aparecer y, si no se logra,
/// deja un botón para reintentar. No ofrece otra salida.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  Future<void> _authenticate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final outcome = await ref
        .read(appAuthenticatorProvider)
        .authenticate('Desbloquea Klinik para ver tus datos');
    if (!mounted) return;
    if (outcome.passes) {
      // El gate retira esta pantalla; no se llama a setState después.
      ref.read(appLockedProvider.notifier).unlock();
      return;
    }
    setState(() {
      _busy = false;
      _message = outcome.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: AppOpacity.subtle),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline,
                    size: 40,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Klinik está bloqueada',
                  style: textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                if (_message != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _message!,
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                AppButton.primary(
                  label: 'Desbloquear',
                  icon: Icons.lock_open,
                  loading: _busy,
                  onPressed: _busy ? null : _authenticate,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Verificar el test**

Run: `flutter test --no-pub test/features/app_lock/app_lock_gate_test.dart`
Expected: PASS (7 tests). Si `AppOpacity.subtle` o la ruta de `app_opacity.dart` no existen, usar los que importa `settings_screen.dart` (mismo patrón del círculo con icono).

- [ ] **Step 5: Cablear en `main.dart`**

En `lib/main.dart`:

1. Imports:

```dart
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/widgets/app_lock_gate.dart';
```
2. Antes de `runApp(`, crear la sesión:

```dart
  // Una sola vez por proceso: sobrevive al reinicio de providers.
  final lockSession = AppLockSession();
```
3. En `create:` cambiar los overrides a:

```dart
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appLockSessionProvider.overrideWithValue(lockSession),
            ],
```
4. En `MaterialApp.router(`, junto a `routerConfig: appRouter,` agregar:

```dart
      builder: (context, child) => AppLockGate(child: child!),
```

- [ ] **Step 6: Verificar**

Run: `flutter analyze --no-fatal-infos && flutter test --no-pub`
Expected: sin issues y toda la suite en verde (incluido el guardarraíl de diseño).

- [ ] **Step 7: Commit**

```bash
dart format lib/features/app_lock test/features/app_lock
git add lib/features/app_lock lib/main.dart test/features/app_lock
git commit -m "feat: agrega la pantalla de bloqueo y la compuerta que oculta el contenido"
```

---

### Task 5: Interruptor en Ajustes

**Files:**
- Create: `lib/features/app_lock/presentation/widgets/app_lock_tile.dart`
- Modify: `lib/features/settings/presentation/screens/settings_screen.dart`
- Test: `test/features/app_lock/app_lock_tile_test.dart`

**Interfaces:**
- Consumes: `appLockEnabledProvider`, `appLockControllerProvider`, `AuthOutcome`.
- Produces: `AppLockTile`.

- [ ] **Step 1: Escribir el test**

**File: `test/features/app_lock/app_lock_tile_test.dart`**

```dart
import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/widgets/app_lock_tile.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_lock_fakes.dart';

Future<SharedPreferences> pumpTile(
  WidgetTester tester, {
  required FakeAppAuthenticator auth,
  bool enabled = false,
}) async {
  SharedPreferences.setMockInitialValues({
    if (enabled) 'app_lock_enabled': true,
  });
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appLockSessionProvider.overrideWithValue(AppLockSession()),
        appAuthenticatorProvider.overrideWithValue(auth),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: AppLockTile()),
      ),
    ),
  );
  return prefs;
}

bool switchValue(WidgetTester tester) =>
    tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch)).value;

void main() {
  testWidgets('muestra el texto de ayuda y el interruptor apagado', (
    tester,
  ) async {
    await pumpTile(tester, auth: FakeAppAuthenticator());

    expect(find.text('Bloquear al abrir'), findsOneWidget);
    expect(find.textContaining('no protege nada'), findsOneWidget);
    expect(switchValue(tester), isFalse);
  });

  testWidgets('activar con éxito enciende el interruptor y guarda', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator();
    final prefs = await pumpTile(tester, auth: auth);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isTrue);
    expect(prefs.getBool('app_lock_enabled'), isTrue);
    expect(auth.reasons, hasLength(1));
  });

  testWidgets('si se cancela, no cambia y avisa', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.cancelled]);
    final prefs = await pumpTile(tester, auth: auth);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isFalse);
    expect(prefs.containsKey('app_lock_enabled'), isFalse);
    expect(find.text('Autenticación cancelada.'), findsOneWidget);
  });

  testWidgets('sin bloqueo en el teléfono se activa igual', (tester) async {
    final auth = FakeAppAuthenticator([AuthOutcome.notAvailable]);
    await pumpTile(tester, auth: auth);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isTrue);
  });

  testWidgets('desactivar exige autenticar; si falla, sigue activado', (
    tester,
  ) async {
    final auth = FakeAppAuthenticator([AuthOutcome.failed]);
    await pumpTile(tester, auth: auth, enabled: true);
    expect(switchValue(tester), isTrue);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isTrue);
    expect(find.text('No se pudo verificar tu identidad.'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test --no-pub test/features/app_lock/app_lock_tile_test.dart`
Expected: FAIL (`app_lock_tile.dart` inexistente).

- [ ] **Step 3: Implementar**

**File: `lib/features/app_lock/presentation/widgets/app_lock_tile.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_list_tile.dart';
import 'package:project_mmh/core/presentation/widgets/app_switch.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';

/// Fila de Ajustes para activar o desactivar el bloqueo al abrir la app.
class AppLockTile extends ConsumerWidget {
  const AppLockTile({super.key});

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await ref
        .read(appLockControllerProvider)
        .setEnabled(enabled);
    if (!outcome.passes) {
      messenger.showSnackBar(SnackBar(content: Text(outcome.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(appLockEnabledProvider);
    return AppListTile(
      icon: Icons.lock_outline,
      title: 'Bloquear al abrir',
      subtitle:
          'Pide tu huella, rostro o el código del teléfono al abrir la app. '
          'Si tu teléfono no tiene bloqueo de pantalla, no protege nada.',
      trailing: AppSwitch(
        value: enabled,
        onChanged: (value) => _toggle(context, ref, value),
      ),
    );
  }
}
```

- [ ] **Step 4: Insertar la fila en Ajustes**

En `lib/features/settings/presentation/screens/settings_screen.dart` agregar el import
`import 'package:project_mmh/features/app_lock/presentation/widgets/app_lock_tile.dart';`
y, dentro del grupo `General`, **antes** del `AppListTile` de "Datos y respaldo":

```dart
                    const AppLockTile(),
```

- [ ] **Step 5: Verificar**

Run: `flutter test --no-pub test/features/app_lock && flutter analyze --no-fatal-infos`
Expected: PASS (6 + 11 + 7 + 5 tests) y sin issues.

- [ ] **Step 6: Commit**

```bash
dart format lib/features/app_lock test/features/app_lock
git add lib/features/app_lock lib/features/settings test/features/app_lock
git commit -m "feat: agrega el interruptor del bloqueo en Ajustes"
```

---

### Task 6: Verificación final

- [ ] **Step 1:** `flutter analyze --no-fatal-infos && flutter test --no-pub` → sin issues y toda la suite en verde (202 previos + los nuevos).
- [ ] **Step 2:** Compilar Android con heap reducido (ver Global Constraints) → `BUILD SUCCESSFUL`.
- [ ] **Step 3:** `git status --short && git log --oneline main..HEAD` → solo `.agents/` y `docs/release-notes-1.2.1.md` sin versionar; commits en español sin `Co-Authored-By`.
- [ ] **Step 4:** Anotar sin afirmarlo como probado: el comportamiento real de la huella, el rostro y el código en un teléfono (Android 8 y menos incluidos, por el cambio de tema), la actividad `FlutterFragmentActivity` con otros plugins (notificaciones), y todo iOS (target 13.0 y Face ID).

---

## Self-Review

**Cobertura del spec**
- §1 estado (`app_lock_enabled` no portable, `AppLockSession` fuera del contenedor, `appLockedProvider`): Tareas 2–3, con la prueba de que no viaja en el respaldo.
- §2 autenticador y traducción de errores: Tarea 2.
- §3 arranque, pantalla, compuerta y `notAvailable` que desbloquea: Tarea 4. La notificación que abre en frío no necesita código: `appRouter.go('/agenda')` actúa sin depender del widget.
- §4 Ajustes (autenticar para activar y desactivar, `notAvailable` permitido): Tarea 5.
- §5 plataformas (Android actividad y tema, iOS Face ID y target): Tarea 1.
- §6 pruebas: cubiertas en las Tareas 2–5.
- Desviación del spec: el "logo" de la pantalla es un icono de candado, porque `klinik-icon.png` no está declarado como asset de la app.

**Consistencia de tipos:** `AuthOutcome.passes`/`message`, `AppLockSession.unlocked`, `AppLockEnabledNotifier.key`, `appLockedProvider.notifier.unlock()` y `AppLockController.setEnabled` se definen en las Tareas 2–3 y se usan igual en 4–5 y en los tests.

**Riesgos al ejecutar**
- `Theme.AppCompat` puede no resolverse sin la dependencia `appcompat`: el paso 5 de la Tarea 1 indica la alternativa.
- Tras `flutter pub add`, `pub` regenera los registrantes de plugins de macOS y Windows; incluirlos en el commit de la Tarea 1.
