# Bloqueo de la app

Fecha: 2026-12-14
Estado: propuesto (pendiente de revisión)
Spec 3 de 5 del plan de calidad y seguridad de datos. Los specs 1 (red de
seguridad) y 2 (respaldo y restauración) ya están en `main`.

## Contexto y objetivos

Klinik guarda datos de pacientes en el teléfono. Hoy cualquiera que desbloquee
el teléfono y abra la app ve todo. El objetivo es un bloqueo opcional que pida
huella, rostro o el código del teléfono **al abrir la app desde cero**.

No se busca proteger contra alguien con el teléfono desbloqueado y la app ya
abierta, ni ocultar la app en recientes o en capturas (ver "Fuera de alcance").

## Decisiones

| Tema | Decisión |
|---|---|
| Método | Biometría o código del teléfono (`local_auth`); la app no guarda ningún PIN propio |
| Cuándo pide | Solo al abrir la app desde cero (arranque en frío) |
| Dónde se activa | Interruptor en Ajustes, grupo General |
| Teléfono sin bloqueo | Se permite activar igual; la app abre sin pedir nada y el texto lo avisa |
| Dónde se coloca | `MaterialApp.router(builder: ...)` muestra la pantalla de bloqueo en lugar del contenido |
| Recientes y capturas | Fuera de este spec |

## Diseño

### 1. Estado

- `app_lock_enabled` (bool) en `SharedPreferences`. Es de este teléfono: no
  viaja en el respaldo (`BackupLayout.isPortablePref` ya lo excluye, porque solo
  admite `theme_mode`, `last_viewed_period_id` y `reminder_*`). Una prueba lo
  fija.
- `AppLockSession`: objeto simple (`bool unlocked`) creado una vez en `main()` y
  entregado a cada `ProviderContainer` con un override. Vive fuera del
  contenedor a propósito: `RestartableProviderScope` recrea el contenedor tras
  restaurar un respaldo, y esa recreación no debe volver a bloquear la app.
- `appLockedProvider` (`StateNotifier<bool>`): arranca en `true` si
  `app_lock_enabled` y la sesión no está desbloqueada; `unlock()` marca la
  sesión y pone `false`.

### 2. Autenticador

Interfaz mínima `AppAuthenticator` para poder sustituirla en tests:

- `Future<AuthOutcome> authenticate(String reason)` con resultado
  `success`, `cancelled`, `failed`, `lockedOut` o `notAvailable`.
- La implementación real usa `LocalAuthentication.authenticate(localizedReason:
  ...)` con la política por defecto (biometría con respaldo en el código del
  teléfono). Traduce `LocalAuthException`: `noCredentialsSet` y falta de soporte
  del dispositivo → `notAvailable`; `temporaryLockout` y `biometricLockout` →
  `lockedOut`; cancelación del usuario → `cancelled`; cualquier otro error →
  `failed`.

### 3. Arranque y pantalla de bloqueo

- `MaterialApp.router(builder: (context, child) => locked ? LockScreen() :
  child)`. Mientras está bloqueada, el contenido (router, pantallas y consultas
  a la base) ni se construye.
- Si una notificación abre la app en frío, `consumePendingLaunch` navega a
  `/agenda` por debajo; al desbloquear, el usuario aterriza ahí. No hay rutas
  que saltarse: la pantalla de bloqueo no es una ruta.
- `LockScreen`: logo, "Klinik está bloqueada", botón **Desbloquear**. Pide la
  autenticación sola al aparecer. Si se cancela o falla, se queda con el botón y
  un mensaje corto; si el sistema bloquea por intentos, lo dice. No ofrece otra
  salida.
- Si el resultado es `notAvailable` al arrancar (el usuario quitó el bloqueo del
  teléfono después de activar el de la app), se desbloquea sola para no dejar al
  usuario fuera.

### 4. Ajustes

- Fila "Bloquear al abrir" con `AppSwitch` en el grupo General, con una línea:
  "Pide tu huella, rostro o el código del teléfono al abrir la app. Si tu
  teléfono no tiene bloqueo de pantalla, no protege nada."
- Activar y desactivar piden autenticación primero. Si el resultado es
  `notAvailable`, se permite el cambio igual (decisión de arriba).
- Si se cancela o falla, el interruptor no cambia.

### 5. Plataformas

- Android: `MainActivity` pasa de `FlutterActivity` a `FlutterFragmentActivity`
  y se agrega el permiso de biometría. El `minSdk` efectivo es 24 y `local_auth`
  pide 24+. Pendiente de verificar al planear: si el tema de la app necesita
  ajuste (la documentación consultada no lo detalla).
- iOS: `NSFaceIDUsageDescription` en `Info.plist`; el proyecto compila con
  `IPHONEOS_DEPLOYMENT_TARGET = 12.0` y `local_auth` pide 13.0+, así que se sube
  a 13.0.

### 6. Estructura y pruebas

Archivos nuevos bajo `lib/features/app_lock/`: `domain/auth_outcome.dart`,
`data/app_authenticator.dart`, `data/app_lock_session.dart`,
`presentation/providers/app_lock_providers.dart`,
`presentation/screens/lock_screen.dart` y una fila en `settings_screen.dart`.
`main.dart` crea la sesión y la inyecta.

Pruebas, con un autenticador falso:

- arranque con bloqueo desactivado: no bloquea;
- arranque con bloqueo activado: muestra la pantalla de bloqueo y no construye el contenido;
- éxito desbloquea; cancelar y fallar no;
- `notAvailable` al arrancar desbloquea;
- activar y desactivar exigen autenticación, salvo `notAvailable`;
- recrear el contenedor tras desbloquear no vuelve a bloquear (caso restaurar);
- `app_lock_enabled` no entra en `exportPortable()`.

## Fuera de alcance

- Miniatura en recientes y bloqueo de capturas: con el bloqueo activo, la vista
  previa de recientes puede mostrar datos de pacientes. Se deja para otro spec.
- Volver a bloquear tras pasar tiempo en segundo plano.
- PIN propio de la app y su recuperación.
- Límite de intentos propio: los pone el sistema.

## Riesgos

- **Falsa sensación de protección** en teléfonos sin bloqueo: mitigada con el
  texto en Ajustes; la decisión de permitirlo fue del usuario.
- **Quedarse fuera**: mitigado desbloqueando cuando la autenticación no está
  disponible y exigiendo autenticarse al activar.
- **Cambio de actividad en Android** (`FlutterFragmentActivity`): puede afectar a
  otros plugins; se comprueba compilando y abriendo la app.
- **Subir el target de iOS a 13.0**: afecta a quien aún use iOS 12.

## Criterios de éxito

- Con el bloqueo activado, abrir la app desde cero pide autenticación y no
  muestra datos antes de lograrla.
- Con el bloqueo desactivado, el arranque no cambia.
- Restaurar un respaldo no vuelve a pedir autenticación en esa ejecución.
- El respaldo no incluye ni restaura el estado del bloqueo.
- `flutter analyze` sin issues y la suite en verde.
