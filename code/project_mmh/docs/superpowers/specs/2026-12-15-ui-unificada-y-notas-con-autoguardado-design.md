# Mensajes unificados, pantalla base de formulario y Notas con autoguardado

Fecha: 2026-12-15
Estado: propuesto (pendiente de revisión)
Spec 4 de 5 del plan de calidad y seguridad de datos. Los specs 1 (red de
seguridad), 2 (respaldo y restauración) y 3 (bloqueo de la app) ya están en
`main`.

## Contexto y objetivos

Klinik tiene 88 `SnackBar` escritos a mano en 23 archivos y ningún helper
compartido. El mismo `try/catch` con `e.toString().replaceAll('Exception: ',
'')` está copiado en unos 29 sitios; diez repiten "Error al guardar: …" y dos
muestran `Error: $e` sin limpiar, así que el usuario puede ver texto técnico
de SQLite.

El módulo de Notas tiene cuatro tipos (general, prepaciente, lista de
materiales, cotización) y ocho pantallas (una de creación y una de detalle por
tipo). Las ocho repiten el mismo esqueleto: bandera `_isSaving`, `try/catch`,
estados cargando/error/no encontrado y, en las de detalle, borrado con
confirmación. Ninguna avisa al salir con cambios sin guardar: hoy se pierden.

Lo que el usuario siente como "incompleto" en Notas es sobre todo un problema
de producto: no queda claro para qué sirve cada pantalla ni cómo se usa. Este
spec pone la **base común** para arreglarlo; el rediseño de Notas (spec
siguiente) pone el contenido.

Objetivos:

1. Un solo lugar que decide cómo se avisa de un éxito o de un error, con
   mensajes claros en español y sin texto técnico.
2. Una pantalla base de formulario/detalle (`AppFormScreen`) que absorba el
   esqueleto repetido, con dos modos: **manual** (botón "Guardar") y
   **autoguardado**.
3. Que las notas se guarden solas, sin perder lo escrito y sin duplicarse.
4. Una ayuda "cómo usar esto" reutilizable: tarjeta la primera vez que se abre
   una pantalla, más un icono "?" que la vuelve a mostrar.
5. Impedir que vuelvan a crecer los `SnackBar` escritos a mano.

## Fuera de alcance

- **Imágenes en las notas**, borrar solo las imágenes de una nota y el espacio
  para adjuntos con contenido. Van en el rediseño de Notas (requieren migración
  de la base a la versión 5 y comprobar que el respaldo las incluya). Aquí solo
  se deja el hueco en la pantalla base.
- Textos de ayuda definitivos, conversión de prepaciente a paciente y
  comparador de cotizaciones (rediseño de Notas).
- Migrar los ~60 `SnackBar` de otras pantallas (se hará poco a poco; el
  guardarraíl impide que aumenten).
- Partir las pantallas gigantes (spec 5).
- Cambios en la base de datos.

## Anti-objetivos (fallos aunque "funcione")

- Que el autoguardado pierda lo que el usuario escribió, o lo sobrescriba al
  recargar la pantalla.
- Que un guardado repetido o concurrente cree notas duplicadas.
- Que el usuario vea el texto de una excepción interna.
- Que la tarjeta de ayuda reaparezca cada vez que se abre la pantalla.
- Que se pregunte "¿salir sin guardar?" cuando todo está guardado.

## Enfoques considerados

- **A. Widget base que envuelve la pantalla (elegido).** `AppFormScreen`, en el
  mismo estilo que los widgets `App*`: cada pantalla aporta título, contenido y
  funciones (`onSave`, `onDelete`) y el widget resuelve el resto. Unifica el
  aspecto y la lógica a la vez, que es lo que molesta al usuario.
- **B. Mixin con la lógica de guardado**, cada pantalla con su `AppScaffold`.
  Más flexible, pero no unifica el aspecto. Descartado.
- **C. Controlador de formulario genérico** con seguimiento de cambios y
  autoguardado para toda la app. Demasiado para esta etapa. Descartado: A ya
  incluye el autoguardado donde hace falta.

## Decisiones

| Tema | Decisión |
|---|---|
| Base | `AppFormScreen` (enfoque A) con modo `manual` y modo `autosave` |
| Autoguardado | Las cuatro notas lo usan; sin botón "Guardar" |
| Nota nueva | No existe hasta que el usuario escribe algo; entrar y salir sin escribir no deja nada |
| Salir | Con contenido, la nota queda guardada; no hay "cancelar", solo borrar |
| Indicador | "Guardando…", "Guardado" o "Sin guardar · Reintentar" junto al título |
| Errores al usuario | Texto en español claro; el detalle técnico va solo al registro de depuración |
| Ayuda | Tarjeta la primera vez por pantalla + icono "?" que la reabre; el estado vive en `SharedPreferences` |
| Mensajes existentes | Notas, respaldo y bloqueo pasan al helper; el resto, poco a poco |
| Guardarraíl | Test que prohíbe `SnackBar(`/`showSnackBar(` nuevos fuera del helper y de una lista de legado que solo puede encogerse |

## Diseño

### 1. Helper de mensajes y errores

Archivo nuevo: `lib/core/presentation/widgets/app_feedback.dart` (más el
tipo de excepción en `lib/core/errors/`).

- `UserFacingException` (interfaz): excepción cuyo `message` está pensado para
  el usuario. `BackupException` la implementa (ya tiene `message`). El único
  `throw Exception('El expediente $newId ya existe.')` pasa a ser una
  `AppException(message)` que también la implementa.
- `String friendlyError(Object error, {required String accion})`:
  - si `error` es `UserFacingException`, devuelve su `message`;
  - en cualquier otro caso devuelve `No se pudo $accion. Intenta de nuevo.`
    (por ejemplo "No se pudo guardar. Intenta de nuevo.") y escribe el error y
    su traza en el registro de depuración (`debugPrint`/`developer.log`).
- `showAppSuccess(BuildContext, String message, {VoidCallback? onUndo})` y
  `showAppError(BuildContext, Object error, {required String accion})`:
  - un único estilo (flotante, colores del tema, nunca literales);
  - ocultan el aviso anterior antes de mostrar el nuevo;
  - duración: 3 s éxito, 5 s error, 6 s si lleva "Deshacer".
- Ningún mensaje compone texto con `$e`.

### 2. `AppFormScreen`

Archivo nuevo: `lib/core/presentation/widgets/app_form_screen.dart`.

Envuelve a `AppScaffold` y es dueño del `FormBuilder`. Parámetros (nombres
orientativos):

- `title`, `child` (el contenido del formulario).
- `autosave` (bool).
- `onSave(Map<String, dynamic> values)`: **crea o actualiza**, sin navegar. En
  modo manual, tras guardar con éxito la pantalla hace `pop`.
- `isBlank()` (opcional): si devuelve `true` y la nota aún no existe, no se
  guarda.
- `canSave()` (opcional): validación extra para listas y otros estados que
  viven fuera de `FormBuilder`.
- `onDelete` (opcional) + textos de confirmación; si es `null` no hay botón de
  borrar (una nota que aún no existe no tiene qué borrar).
- `help` (`AppHelp?`, ver 4) y `attachments` (`Widget?`, hueco vacío por ahora).

Los widgets con estado propio (la lista de ítems de una cotización, por
ejemplo) avisan de cambios con `AppFormScope.of(context).markChanged()`. Los
campos de `FormBuilder` avisan solos.

Estados de carga: widget auxiliar `AppAsyncDetail<T>` que resuelve
`AsyncValue<T?>` con cargando, `AppErrorView` con reintento y "no encontrado".
**Debe usar `skipLoadingOnReload` y `skipLoadingOnRefresh`** (ver restricciones).

### 3. Autoguardado

Reglas del modo `autosave`:

- **Cuándo guarda:** unos 2 segundos después del último cambio, al salir de la
  pantalla y cuando la app pasa a segundo plano (`AppLifecycleState.paused`).
- **Un guardado a la vez.** Si llega un cambio mientras se guarda, queda
  exactamente un guardado en cola. El `id` que devuelve la primera inserción se
  conserva en la pantalla y los siguientes guardados actualizan esa misma nota.
  Nunca debe haber dos inserciones.
- **No guarda** si `canSave()` es falso o si la nota no existe y `isBlank()` es
  verdadero. Una nota que ya existe y se vacía se guarda vacía; no se borra
  sola.
- **Indicador** junto al título: `Guardando…`, `Guardado` o
  `Sin guardar · Reintentar` (al tocarlo reintenta). Un fallo no muestra un
  aviso por cada intento; lo escrito se queda en pantalla.
- **Campo obligatorio vacío** (por ejemplo el nombre de un prepaciente cuando ya
  hay teléfono escrito): no se guarda y el indicador dice qué falta ("Sin
  guardar · falta el nombre"), tomado del mensaje del validador, en lugar de
  un "Reintentar" que no serviría de nada.
- **Al salir** (atrás del sistema o de la barra): si hay un guardado pendiente
  se completa antes de salir. Si no se pudo guardar (falló o es inválido), se
  pregunta "Hay cambios sin guardar. ¿Salir sin guardar?" con "Seguir editando"
  y "Salir". Si todo está guardado, nunca se pregunta.
- **Borrar** cancela el guardado pendiente antes de borrar.

Modo `manual` (para pantallas que no sean notas): botón "Guardar", validación
al pulsarlo y la misma pregunta al salir si hay cambios sin guardar.

### 4. Ayuda "cómo usar esto"

- `AppHelp({id, title, body})` describe el contenido.
- `AppHelpCard`: tarjeta al inicio de la pantalla la primera vez que se abre
  esa pantalla. Un botón "Entendido" la cierra y guarda `help_seen_<id>` en
  `SharedPreferences`; no vuelve a salir.
- Icono "?" en la barra (lo pone `AppFormScreen` cuando hay `help`): abre el
  mismo contenido en `showAppSheet`.
- Las claves `help_seen_*` son de este teléfono: no viajan en el respaldo
  (`BackupLayout.isPortablePref` solo admite una lista cerrada de claves; una
  prueba lo fija).
- Textos iniciales: una o dos frases por tipo de nota, provisionales; el
  rediseño de Notas los reescribe.

### 5. Notas sobre la base nueva

- Con autoguardado, crear y editar son la misma pantalla con `id` nulo o no.
  Se fusionan por tipo: **cuatro pantallas** en lugar de ocho. Las rutas
  actuales (`/notas/nueva`, `/notas/:id`, etc.) se conservan y apuntan a la
  misma pantalla.
- Qué cuenta como "vacío" (`isBlank`) por tipo:
  - general: contenido en blanco;
  - prepaciente: sin nombre de contacto, teléfono, tratamiento ni contenido;
  - lista de materiales: sin contenido ni ítems;
  - cotización: sin proveedor y sin ningún precio, aunque venga sembrada con
    los ítems de su lista (ver spec 2026-09-01, la siembra es una copia por
    valor).
- La cotización sigue naciendo con la lista de materiales como padre
  (`id_nota_relacionada`); esa relación llega a la pantalla como hoy.
- `NotasNotifier.addNota`/`updateNota` se reutilizan sin cambios de contrato.

### 6. Guardarraíl de mensajes

Test nuevo `test/feedback_guardrail_test.dart`, con el mismo espíritu que
`design_system_guardrail_test.dart`:

- Falla si aparece `SnackBar(` o `showSnackBar(` en `lib/` fuera de
  `app_feedback.dart`, salvo en los archivos de una lista de legado dentro del
  propio test.
- Falla también si un archivo de la lista de legado ya no contiene ninguno
  (así la lista solo se encoge).
- Se genera la lista inicial al implementar, después de migrar Notas, respaldo
  y bloqueo.

## Restricciones

- **El autoguardado no puede reiniciar el formulario.** `NotasNotifier.updateNota`
  invalida `notaByIdProvider(id)` y recarga la lista en cada guardado. La
  pantalla debe sembrar el formulario una sola vez desde los datos cargados
  (como ya hace `_items ??= List.of(nota.items)` en cotización) y
  `AppAsyncDetail` no debe pasar a "cargando" por una recarga; si no, cada
  pausa del usuario borraría el cursor y lo que está escribiendo.
- Sin cambios de esquema; la base sigue en la versión 4.
- Se respetan el guardarraíl del sistema de diseño y los tokens (`AppSpacing`,
  `AppText`, colores del tema, `showAppSheet`, `AppScaffold`).
- Flutter 3.44, Riverpod 2.6. Los `dependency_overrides` de `pubspec.yaml` se
  mantienen.
- Convenciones del repo: commits en español con prefijo en minúscula, ramas
  distintas de `main`, sin coautoría en commits ni PR, no ejecutar
  `dart format` sobre todo `lib/`.

## Pruebas

Se escriben antes de implementar:

- `friendlyError`: devuelve el mensaje de un `UserFacingException`; para
  cualquier otra excepción devuelve el texto genérico y nunca contiene el texto
  de la excepción.
- `showAppSuccess`/`showAppError`: texto visible, "Deshacer" llama a `onUndo`,
  un aviso nuevo reemplaza al anterior.
- `AppFormScreen` en modo autosave (con reloj simulado): guarda tras la pausa;
  dos cambios seguidos producen una sola inserción y luego actualizaciones;
  un cambio durante un guardado queda en cola; una nota en blanco que no existe
  no se guarda; un formulario inválido no se guarda; salir completa el guardado
  pendiente; un fallo muestra "Sin guardar · Reintentar" y reintentar lo
  guarda; salir con fallo pregunta, salir con todo guardado no pregunta; borrar
  cancela lo pendiente.
- `AppFormScreen` en modo manual: pregunta al salir solo si hay cambios.
- `AppAsyncDetail`: cargando, error con reintento, no encontrado, y que una
  recarga no desmonta el contenido.
- `AppHelpCard`: sale la primera vez, "Entendido" persiste, el "?" la reabre,
  las claves `help_seen_*` no viajan en el respaldo.
- Una prueba por tipo de nota: escribir crea una sola nota; volver a abrirla
  muestra lo escrito.
- Guardarraíl de mensajes (con un archivo de ejemplo prohibido, como el del
  sistema de diseño).
- La suite actual (237 tests) y `flutter analyze` siguen en verde.

## Lo que queda al implementador

- Nombres de archivos y de clases auxiliares, y la forma exacta de exponer
  `AppFormScope` y el estado del indicador.
- El tiempo exacto de espera del autoguardado (≈2 s) y el estilo del
  indicador.
- Si `AppAsyncDetail` es un widget o una función.
- Los textos de ayuda iniciales y los nombres de las cuatro pantallas
  fusionadas.
- El orden de migración de las pantallas, mientras cada paso deje la app
  compilando y la suite en verde.

## Sin verificar en esta etapa

Todo se prueba con tests de widgets y repositorios. No se verificará en un
teléfono real el comportamiento al pasar a segundo plano ni con el teclado
abierto; conviene una pasada manual al terminar.
