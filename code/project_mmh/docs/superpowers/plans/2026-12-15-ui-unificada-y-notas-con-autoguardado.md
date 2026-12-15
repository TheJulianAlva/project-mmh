# Mensajes unificados, pantalla base y Notas con autoguardado — Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un helper único de mensajes y errores, una pantalla base `AppFormScreen` (manual y autoguardado), ayuda "cómo usar esto" y las cuatro notas con autoguardado.

**Architecture:** Piezas pequeñas y probadas por separado: excepciones y helper de mensajes → `AutosaveController` (lógica pura, sin UI) → `AppFormScreen` (widget que lo usa) → ayuda → migración de las cuatro notas (ocho pantallas pasan a cuatro) → guardarraíl que impide nuevos `SnackBar` a mano.

**Tech Stack:** Flutter 3.44, Riverpod 2.6, go_router, flutter_form_builder, shared_preferences, flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-15-ui-unificada-y-notas-con-autoguardado-design.md`

## Global Constraints

- Sin cambios de esquema: la base sigue en la versión 4.
- Respetar el guardarraíl del sistema de diseño (`test/design_system_guardrail_test.dart`): sin literales de color, sin `TextStyle(fontSize:)`, `AppScaffold`, `showAppSheet`, `AppTextField`, tokens `AppSpacing`/`AppText`.
- Los `dependency_overrides` de `pubspec.yaml` se mantienen.
- Commits en español, prefijo en minúscula, sin coautoría; trabajar en la rama `feat/ui-unificada-y-notas-autoguardado`, nunca en `main`.
- No ejecutar `dart format` sobre todo `lib/`; solo sobre los archivos que se tocan.
- Cada tarea termina con `flutter analyze --no-pub` limpio y la suite completa en verde (`flutter test --no-pub`). Línea base: 237 tests.
- No compilar el APK (el equipo se queda sin memoria); verificar con analyze y test.
- El autoguardado **no puede reiniciar el formulario**: `NotasNotifier.updateNota` invalida `notaByIdProvider`; la pantalla siembra el formulario una sola vez y no pasa a "cargando" por una recarga.
- Ayuda: claves `help_seen_<id>` en `SharedPreferences`; no viajan en el respaldo.
- Autoguardado: espera de 2 s, un guardado a la vez, nunca dos inserciones.

## Review Focus

1. Ráfaga de cambios mientras se crea una nota nueva: debe haber una sola inserción y luego actualizaciones (test en la Tarea 3).
2. Salir antes de que pasen los 2 s: lo escrito debe quedar guardado (Tareas 3, 4 y 6).
3. Falla la base durante un autoguardado: lo escrito se queda en pantalla, el indicador dice "Sin guardar · Reintentar" y no aparece texto técnico (Tareas 3, 4 y 6).
4. Prepaciente con teléfono pero sin nombre: no se guarda y el indicador dice qué falta (Tarea 7).
5. Seguir escribiendo justo después de un guardado: el texto y el cursor no se reinician por la recarga del proveedor (Tareas 4 y 6).

---

### Task 1: Excepciones y helper de mensajes

**Files:**
- Create: `lib/core/errors/app_exceptions.dart`, `lib/core/presentation/widgets/app_feedback.dart`
- Modify: `lib/features/backup/domain/backup_exceptions.dart` (`BackupException implements UserFacingException`), el repositorio de pacientes donde está `throw Exception('El expediente $newId ya existe.')` (pasa a `AppException`)
- Test: `test/core/app_feedback_test.dart`

**Interfaces:**
- Produces:
  - `abstract interface class UserFacingException implements Exception { String get message; }`
  - `class AppException implements UserFacingException { const AppException(this.message); }`
  - `String friendlyError(Object error, {required String accion})`
  - `void showAppSuccess(BuildContext context, String message, {VoidCallback? onUndo})`
  - `void showAppError(BuildContext context, Object error, {required String accion})`

- [ ] **Step 1: Escribir los tests.** `friendlyError(AppException('Ya existe'), accion: 'guardar')` == `'Ya existe'`; `friendlyError(StateError('SqliteException(1): no such table'), accion: 'guardar')` == `'No se pudo guardar. Intenta de nuevo.'` y no contiene `Sqlite`; una `BackupException` devuelve su `message`. Test de widget: `showAppError` muestra el texto amable y nada técnico; `showAppSuccess(..., onUndo: f)` muestra "Deshacer" y al tocarlo llama `f`; mostrar un segundo aviso reemplaza al primero (solo hay un `SnackBar`).
- [ ] **Step 2: Ejecutar y ver que falla** (`flutter test --no-pub test/core/app_feedback_test.dart`): no compila.
- [ ] **Step 3: Implementar** las firmas de Interfaces. `friendlyError` registra el error y la traza con `debugPrint` cuando no es `UserFacingException`. Los avisos usan `ScaffoldMessenger.of(context)`, `hideCurrentSnackBar()` antes de mostrar, `SnackBarBehavior.floating`, sin colores literales; duraciones 3 s éxito, 5 s error, 6 s con "Deshacer". Esta es la única ubicación de `SnackBar(` en `lib/` fuera de la lista de legado de la Tarea 10.
- [ ] **Step 4: Ejecutar tests, analyze y suite completa.** Esperado: todo en verde.
- [ ] **Step 5: Commit** `feat: agrega el helper único de mensajes y errores`.

### Task 2: Respaldo y bloqueo usan el helper

**Files:**
- Modify: `lib/features/backup/presentation/screens/backup_screen.dart`, `lib/features/backup/presentation/widgets/recovery_key_sheet.dart`, `lib/features/app_lock/presentation/widgets/app_lock_tile.dart`
- Test: los tests existentes de esas pantallas; añadir uno por cada reemplazo de mensaje que cambie de texto.

**Interfaces:**
- Consumes: `showAppSuccess`, `showAppError`, `friendlyError` (Tarea 1).

- [ ] **Step 1:** Ejecutar los tests actuales de backup y app_lock como línea base.
- [ ] **Step 2:** Reemplazar cada `SnackBar(` de esos tres archivos por `showAppSuccess`/`showAppError`. El `_snack(String)` de `BackupScreen` se sustituye; los mensajes de `BackupException` se siguen mostrando tal cual (ya son `UserFacingException`); el `catch` genérico usa `showAppError(..., accion: 'completar la operación')`.
- [ ] **Step 3:** Ajustar los tests que buscaban el texto anterior (por ejemplo el genérico "Ocurrió un error inesperado. Intenta de nuevo."). Confirmar con `grep -n "SnackBar(" ` que esos tres archivos ya no lo contienen.
- [ ] **Step 4:** analyze + suite completa en verde.
- [ ] **Step 5: Commit** `refactor: respaldo y bloqueo usan el helper de mensajes`.

### Task 3: `AutosaveController` (lógica pura)

**Files:**
- Create: `lib/core/presentation/forms/autosave_controller.dart`
- Test: `test/core/autosave_controller_test.dart`

**Interfaces:**
- Produces:
  - `enum AutosaveStatus { idle, pending, saving, saved, failed, blocked }`
  - `class AutosaveController extends ChangeNotifier` con constructor `AutosaveController({required Future<void> Function() save, bool Function()? skip, String? Function()? blockedReason, Duration delay = const Duration(seconds: 2)})` y miembros `AutosaveStatus get status`, `String? get blockedMessage`, `bool get hasUnsaved` (verdadero en `pending`, `saving`, `failed` y `blocked`), `void markChanged()`, `Future<void> flush()`, `Future<void> retry()`, `void cancel()`.

- [ ] **Step 1: Escribir los tests** (con tiempo simulado; usar `fakeAsync` si `flutter_test` lo exporta, si no `testWidgets` + `tester.pump(Duration)`):
  - `markChanged` x3 dentro de 2 s produce **una** llamada a `save` pasados 2 s.
  - Tres `markChanged` espaciados 1 s no guardan hasta 2 s después del último.
  - Un `markChanged` mientras `save` está en curso deja exactamente un guardado en cola (total 2 llamadas, nunca solapadas).
  - `skip` devuelve `true` → no llama `save` y `hasUnsaved` es `false`.
  - `blockedReason` devuelve `'falta el nombre'` → no llama `save`, `status == blocked`, `blockedMessage == 'falta el nombre'`, `hasUnsaved == true`; al corregirse y llamar `markChanged`, guarda.
  - `save` lanza → `status == failed`, `hasUnsaved == true`; `retry()` vuelve a llamar y deja `saved`.
  - `flush()` con cambio pendiente guarda de inmediato (sin esperar los 2 s) y completa cuando termina.
  - `cancel()` descarta lo pendiente: pasados 2 s no se llama `save`, y `hasUnsaved == false`.
  - `dispose` cancela el temporizador.
- [ ] **Step 2: Ejecutar y ver que falla** (no compila).
- [ ] **Step 3: Implementar** con un `Timer` y una bandera "guardando"; al terminar un guardado, si llegó otro `markChanged`, ejecutar uno más. `flush()` espera a que no haya guardado en curso ni pendiente.
- [ ] **Step 4:** tests, analyze y suite en verde.
- [ ] **Step 5: Commit** `feat: agrega el controlador de autoguardado`.

### Task 4: `AppAsyncDetail`, ayuda y `AppFormScreen`

**Files:**
- Create: `lib/core/presentation/widgets/app_async_detail.dart`, `lib/core/presentation/widgets/app_help.dart` (`AppHelp`, `AppHelpCard`, proveedor `helpSeenProvider`), `lib/core/presentation/widgets/app_form_screen.dart` (incluye `AppFormScope`)
- Test: `test/core/app_async_detail_test.dart`, `test/core/app_help_test.dart`, `test/core/app_form_screen_test.dart`, `test/features/backup/backup_layout_help_test.dart`

**Interfaces:**
- Consumes: `AutosaveController` (Tarea 3), `showAppError`/`showAppSuccess` (Tarea 1), `AppScaffold`, `AppErrorView`, `showAppConfirm`, `showAppSheet`, `sharedPreferencesProvider`.
- Produces:
  - `AppAsyncDetail<T>({required AsyncValue<T?> value, required String title, required String notFoundMessage, required VoidCallback onRetry, required Widget Function(BuildContext, T) builder})`; usa `skipLoadingOnReload: true` y `skipLoadingOnRefresh: true`.
  - `class AppHelp { const AppHelp({required String id, required String title, required String body}); }`
  - `helpSeenProvider`: `StateNotifierProvider.family<HelpSeenNotifier, bool, String>` (clave `help_seen_<id>`); `HelpSeenNotifier.markSeen()`.
  - `AppFormScreen({required String title, required Widget child, required Future<void> Function(Map<String, dynamic> values) onSave, bool autosave = false, bool Function()? skip, String? Function()? blockedReason, Future<void> Function()? onDelete, String? deleteTitle, String? deleteMessage, AppHelp? help, Widget? attachments, GlobalKey<FormBuilderState>? formKey})` (widget `ConsumerStatefulWidget`).
  - `AppFormScope.of(context).markChanged()` para widgets con estado propio.

- [ ] **Step 1: Tests de `AppAsyncDetail`:** cargando muestra indicador; error muestra `AppErrorView` y el reintento llama `onRetry`; `null` muestra `notFoundMessage`; **una recarga** (`AsyncValue.data(x).copyWithPrevious` en estado de recarga, o con un `FutureProvider` invalidado) **no desmonta el contenido**.
- [ ] **Step 2: Tests de ayuda:** primera vez se ve la tarjeta; "Entendido" la oculta y la preferencia `help_seen_<id>` queda en `true`; con la preferencia ya en `true` no aparece; el icono "?" abre una hoja con el cuerpo. Test en `backup_layout_help_test.dart`: `BackupLayout.isPortablePref('help_seen_nota')` es `false`.
- [ ] **Step 3: Tests de `AppFormScreen`** (con `onSave` falso que cuenta llamadas y puede fallar):
  - autosave: escribir en un campo del `child` guarda una vez tras 2 s; dos escrituras seguidas → una inserción y después actualizaciones; el indicador muestra "Guardando…" y luego "Guardado".
  - `skip: () => true` → nada se guarda.
  - `blockedReason: () => 'falta el nombre'` → no guarda e indicador dice "Sin guardar · falta el nombre".
  - falla `onSave` → indicador "Sin guardar · Reintentar", el texto escrito sigue en el campo, no sale ningún `SnackBar`; tocar el indicador reintenta y guarda.
  - atrás con cambio pendiente (antes de 2 s) → guarda y sale sin preguntar; atrás con fallo → aparece "Hay cambios sin guardar. ¿Salir sin guardar?" con "Seguir editando" y "Salir"; atrás con todo guardado → sale sin preguntar.
  - borrar: confirmación destructiva; confirmar cancela lo pendiente, llama `onDelete` y sale; si `onDelete` falla se muestra el error amable.
  - recarga: tras un guardado exitoso, si el padre reconstruye `AppFormScreen` con otros datos, el texto del campo **no** se reinicia (Review Focus 5).
  - manual: botón "Guardar" valida y llama `onSave`; con cambios sin guardar, atrás pregunta; sin cambios no.
- [ ] **Step 4: Implementar** las firmas. `AppFormScreen` envuelve `AppScaffold`, es dueño del `FormBuilder` (`onChanged` → `markChanged`), pinta tarjeta de ayuda, `attachments` y `child`, pone en `actions` el indicador de autoguardado (texto con `AppText`, tocable si hay fallo), el "?" si hay `help` y el borrado si hay `onDelete`. Usa `PopScope` + `controller.flush()`, y `WidgetsBindingObserver` para guardar al pasar a `AppLifecycleState.paused`. El motivo de bloqueo combina el primer error de validación de los campos del `FormBuilder` con el `blockedReason` externo. Los textos del indicador y de la pregunta son los del spec.
- [ ] **Step 5:** tests, analyze y suite en verde.
- [ ] **Step 6: Commit** `feat: agrega la pantalla base de formulario con autoguardado y la ayuda`.

### Task 5: Utilidades de prueba para Notas

**Files:**
- Create: `test/helpers/fake_notas_repository.dart`
- Test: `test/helpers/fake_notas_repository_test.dart`

**Interfaces:**
- Produces: `class FakeNotasRepository implements NotasRepository` en memoria, con `List<Nota> stored`, `int insertCount`, `int updateCount`, `Object? failNext` (si no es `null`, el siguiente `insert`/`update` lo lanza una vez), y los mismos métodos que `NotasRepository`. Un helper `pumpNotasScreen(WidgetTester, Widget screen, FakeNotasRepository repo)` que monta con `ProviderScope(overrides: [notasRepositoryProvider.overrideWithValue(repo), sharedPreferencesProvider.overrideWithValue(prefs)])` y `MaterialApp` con el tema de la app.

- [ ] **Step 1:** Test: insertar devuelve ids consecutivos, `getNotaById` devuelve lo insertado, `update` reemplaza, `delete` quita, `failNext` falla una sola vez.
- [ ] **Step 2–4:** ver el test fallar, implementar, verlo pasar. **Step 5: Commit** `test: agrega un repositorio de notas en memoria`.

### Task 6: Nota general

**Files:**
- Create: `lib/features/notas/presentation/screens/nota_screen.dart` (`NotaScreen({int? notaId})`)
- Delete: `nota_create_screen.dart`, `nota_detail_screen.dart`
- Modify: `lib/core/router/app_router.dart` (`/notas/nueva` → `NotaScreen()`, `/notas/:id` → `NotaScreen(notaId: id)`), referencias en otras pantallas si las hay
- Test: `test/features/notas/nota_screen_test.dart`

**Interfaces:**
- Consumes: `AppFormScreen`, `AppAsyncDetail`, `FakeNotasRepository`, `notasProvider`, `notaByIdProvider`.

- [ ] **Step 1: Tests:** abrir la pantalla nueva y no escribir nada → `insertCount == 0` al salir; escribir "hola" → tras 2 s `insertCount == 1` y `stored.single.contenido == 'hola'`; seguir escribiendo → `updateCount` aumenta y `insertCount` sigue en 1; abrir una nota existente muestra su contenido; una nota con id inexistente muestra "Nota no encontrada."; borrar pide confirmación y quita la nota; si `failNext` está activo, el texto se conserva e indica "Sin guardar · Reintentar".
- [ ] **Step 2:** ver fallar. **Step 3:** Implementar con `autosave: true`, `skip: () => _id == null && contenido en blanco`; crear con `addNota` y guardar el `id`, luego `updateNota`. Siembra del formulario una sola vez. Ayuda `AppHelp(id: 'nota_general', ...)` con una o dos frases.
- [ ] **Step 4:** tests, analyze y suite en verde. **Step 5: Commit** `refactor: la nota general usa la pantalla base con autoguardado`.

### Task 7: Prepaciente

**Files:**
- Create: `lib/features/notas/presentation/screens/prepaciente_screen.dart` (`PrepacienteScreen({int? notaId})`)
- Delete: `prepaciente_create_screen.dart`, `prepaciente_detail_screen.dart`
- Modify: `app_router.dart` (`/notas/prepacientes/nuevo`, `/notas/prepacientes/:id`)
- Test: `test/features/notas/prepaciente_screen_test.dart`

- [ ] **Step 1: Tests:** en blanco no se guarda; nombre escrito crea una nota; teléfono sin nombre → no guarda e indicador "Sin guardar · falta el nombre" (según el validador existente) y, al escribir el nombre, guarda; teléfono con menos de 10 dígitos no guarda y lo dice; el botón de WhatsApp y cualquier otra acción de la pantalla actual siguen presentes en una nota existente (leer `prepaciente_detail_screen.dart` antes de borrarla y listar sus acciones en el test).
- [ ] **Step 2–4:** fallar, implementar (campos `nombre_contacto`, `telefono`, `tratamiento_probable`, `contenido`; `skip` = los cuatro vacíos y nota sin id), pasar. Ayuda `prepaciente`.
- [ ] **Step 5: Commit** `refactor: el prepaciente usa la pantalla base con autoguardado`.

### Task 8: Lista de materiales

**Files:**
- Create: `lib/features/notas/presentation/screens/lista_materiales_screen.dart` (`ListaMaterialesScreen({int? listaId})`)
- Delete: `lista_materiales_create_screen.dart`, `lista_materiales_detail_screen.dart`
- Modify: `app_router.dart` (`/notas/materiales/nueva`, `/notas/materiales/:id`), enlaces a cotizaciones
- Test: `test/features/notas/lista_materiales_screen_test.dart`

- [ ] **Step 1: Tests:** vacía no se guarda; escribir contenido o añadir un ítem crea la nota una vez; editar ítems usa `markChanged` y se guarda; abrir una existente muestra ítems y, debajo, sus cotizaciones (`cotizacionesDeListaProvider`); en una lista **aún no guardada** el botón de crear cotización no aparece (requiere `id`); borrar pide confirmación y avisa que se borran también sus cotizaciones.
- [ ] **Step 2–4:** fallar, implementar (`skip` = contenido en blanco y sin ítems y sin id; los ítems se editan con `NotaItemEditor` que avisa vía `AppFormScope`). Ayuda `lista_materiales`.
- [ ] **Step 5: Commit** `refactor: la lista de materiales usa la pantalla base con autoguardado`.

### Task 9: Cotización

**Files:**
- Create: `lib/features/notas/presentation/screens/cotizacion_screen.dart` (`CotizacionScreen({int? listaId, int? cotizacionId})`)
- Delete: `cotizacion_create_screen.dart`, `cotizacion_detail_screen.dart`
- Modify: `app_router.dart` (`.../cotizacion-nueva`, `.../cotizacion/:cotizacionId`)
- Test: `test/features/notas/cotizacion_screen_test.dart`

- [ ] **Step 1: Tests:** nueva cotización parte con los ítems de la lista (copia por valor, `precioUnitario: null`) y, sin tocar nada, **no** se guarda; escribir proveedor o un precio crea la cotización una vez con `idNotaRelacionada == listaId`; editar precios actualiza; abrir una existente muestra sus ítems guardados (no vuelve a sembrar); el total se calcula como antes; borrar pide confirmación.
- [ ] **Step 2–4:** fallar, implementar (`skip` = sin proveedor y sin ningún precio y sin id; `CotizacionItemChecklist` avisa con `AppFormScope`). Ayuda `cotizacion`.
- [ ] **Step 5: Commit** `refactor: la cotización usa la pantalla base con autoguardado`.

### Task 10: Guardarraíl de mensajes y cierre

**Files:**
- Create: `test/feedback_guardrail_test.dart`, `test/fixtures/feedback_guardrail/bad_example.dart.txt`
- Modify: `memory` y `docs` solo si cambia algo respecto al spec

- [ ] **Step 1: Test:** el escáner marca `SnackBar(` y `showSnackBar(` en el archivo de ejemplo prohibido; escanea `lib/` y falla si aparecen fuera de `lib/core/presentation/widgets/app_feedback.dart` y de la lista de legado; falla también si un archivo de la lista ya no contiene ninguno.
- [ ] **Step 2:** Generar la lista de legado con `grep -rl "SnackBar(\|showSnackBar(" lib` (quedan las pantallas aún no migradas) y escribirla dentro del test.
- [ ] **Step 3:** Ejecutar `flutter analyze --no-pub` y la suite completa; recorrer el spec punto por punto y anotar cualquier hueco. Comprobar con `grep` que no quedan referencias a las ocho pantallas borradas.
- [ ] **Step 4: Commit** `test: agrega el guardarraíl de mensajes`.

---

## Autorrevisión

- **Cobertura del spec:** helper (T1–2), `AppFormScreen` manual y autosave (T3–4), ayuda (T4), cuatro notas fusionadas (T6–9), guardarraíl (T10), restricción de recarga (T4 y T6), indicador de campo obligatorio (T4 y T7). Hueco declarado: la pasada manual en teléfono queda fuera del plan.
- **Consistencia de tipos:** `AutosaveController(save, skip, blockedReason, delay)` y `AppFormScreen(onSave, skip, blockedReason, …)` usan los mismos nombres en todas las tareas.
- **Proporción:** las firmas y los tests van fijados; los cuerpos los decide quien implementa.
