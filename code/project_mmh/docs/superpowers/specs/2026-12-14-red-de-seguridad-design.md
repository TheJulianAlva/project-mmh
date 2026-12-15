# Red de seguridad: tests de datos, migraciones y CI bloqueante

Fecha: 2026-12-14
Estado: propuesto (pendiente de revisión)
Spec 1 de 5 del plan de calidad y seguridad de datos (ver "Contexto").

## Contexto

El 2026-12-14 se acordó una hoja de ruta de cinco specs, en este orden:

1. **Red de seguridad** (este documento).
2. Respaldo y restauración local cifrados.
3. Bloqueo de la app.
4. Unificación de UI (helper de errores, pantalla base de formulario/detalle).
5. Partir pantallas gigantes.

Después queda un sexto spec posterior: cuenta en la nube y traspaso entre
dispositivos, que reutiliza el archivo cifrado del spec 2.

Este spec va primero porque la restauración del spec 2 **reemplaza toda la base
de datos**. Hoy no existe ningún test de repositorios ni de migraciones; los
~1.200 líneas de test actuales cubren widgets y tema. Un error en datos
causaría pérdida real de información de pacientes.

## Objetivos

- Poder probar `DatabaseHelper` y los repositorios con SQLite real en
  memoria, sin tocar el singleton de producción.
- Cubrir con tests las migraciones y las reglas de negocio de mayor riesgo.
- Que un test rojo bloquee el merge en CI.

## Fuera de alcance

- Umbral de cobertura mínima.
- Tests de integración (`integration_test`) y tests de widgets nuevos.
- Cambios de esquema o de comportamiento de la app. Este spec no modifica
  datos ni pantallas.

## Diseño

### 1. Punto de inyección en `DatabaseHelper`

Archivo: `lib/core/database/database_helper.dart`.

- Hoy `DatabaseHelper` es un singleton (`factory DatabaseHelper()`) con ruta
  fija: `getDatabasesPath()` + `odontologia_student.db`.
- Se agrega un constructor `DatabaseHelper.forTesting(String path)`,
  anotado con `@visibleForTesting`, que **no** es el singleton. Abre la base en
  `path` (`inMemoryDatabasePath` o un archivo temporal) con las mismas
  `onCreate`, `onUpgrade`, `onDowngrade` y `onOpen` que producción.
- `_onCreate` y `_onUpgrade` siguen privados. Los tests los ejercitan abriendo
  una base cuyo archivo ya existe en una versión anterior y reabriéndola con
  `version: 4`.
- Los repositorios ya aceptan `DatabaseHelper? dbHelper` por parámetro, y
  `OdontogramaRepository` lo recibe por constructor; no requieren cambios.
- El comportamiento de producción no cambia. El spec 2 reutiliza este mismo
  mecanismo para cerrar y reabrir la base al restaurar un respaldo.

Dev dependency nueva: `sqflite_common_ffi`. En los tests se inicializa con
`sqfliteFfiInit()` y `databaseFactory = databaseFactoryFfi`.

### 2. Qué se prueba, por prioridad

1. **Migraciones** (`test/core/database/`).
   - Fixtures SQL de los esquemas v1, v2 y v3 (v1 reconstruido del commit
     `ff693b1`), con datos de ejemplo.
   - Migrar v1→v4, v2→v4 y v3→v4 conserva los datos existentes.
   - **Equivalencia de esquemas:** la estructura de una base nueva
     (`onCreate`) coincide con la de una migrada desde v1, v2 y v3. Se compara
     por columnas (`PRAGMA table_info`), llaves foráneas
     (`PRAGMA foreign_key_list`) e índices creados (`PRAGMA index_list`), no
     por el SQL crudo de `sqlite_master`: las bases migradas desde v1 no
     tienen los `CHECK` de las nuevas (límite conocido de las migraciones).
   - Downgrade no destructivo: abrir con una versión menor conserva los datos.
   - Las FKs quedan habilitadas tras abrir (`PRAGMA foreign_keys`).
2. **Agenda** (`agenda_repository`).
   - `createTratamientosEnLote` es atómico: si una inserción falla, no queda
     ningún tratamiento ni sesión.
   - `recalcObjetivoProgress` se actualiza al editar, reasignar o borrar un
     tratamiento.
   - Borrar un tratamiento borra sus sesiones.
3. **Notas** (`notas_repository`).
   - Ida y vuelta de `items_json` (lista de `NotaItem`).
   - Borrar una lista de materiales borra sus cotizaciones
     (`ON DELETE CASCADE`).
   - El campo `convertido` se guarda y lee como booleano.
4. **Pacientes y clínicas.**
   - Soft delete de pacientes: un paciente borrado no aparece en listados ni
     se recupera por ID (BUG-03 de `docs/analisis-estado-actual.md`).
   - Unicidad de clínica por periodo (`UNIQUE (id_periodo, nombre_clinica)`).
5. **Odontograma.** Seed de las 52 piezas ISO, persistencia de una pieza
   (incluido el estado `ProtesisFija`), y unicidad de un odontograma por
   paciente. `PiezaDental.toDb()` no persiste `id_grupo_puente`, por lo que
   los grupos de puente no se prueban aquí.

Los tests de cada área usan una base en memoria nueva por test (`setUp` /
`tearDown`) para no compartir estado.

### 3. CI

Archivo: `.github/workflows/` (workflow "Flutter CI").

- Quitar `continue-on-error: true` del paso `flutter test --no-pub`.
- **Antes de quitarlo**, correr la suite actual y arreglar lo que esté rojo.
  Hoy nadie sabe si pasa, porque el paso nunca bloqueó. Es la primera tarea de
  la implementación.
- Verificar que el runner tenga `libsqlite3` (lo requiere `sqflite_common_ffi`
  para cargar SQLite); si no, añadir un paso `apt-get install libsqlite3-dev`.
- Se mantiene `flutter analyze --no-fatal-infos` como está.

## Riesgos y supuestos

- **Versión de Flutter:** el CI usa 3.44.8 y el entorno local puede usar
  otra; ver la nota de memoria `flutter-version-y-dart-format`. No correr
  `dart format` sobre todo `lib/`.
- **Tests existentes rojos:** puede haber tests que fallen hoy. Se corrigen o,
  si cubren código obsoleto, se eliminan con justificación en el commit.
- **Fixtures de esquemas antiguos:** v2 y v3 se derivan del historial de git;
  deben revisarse contra el código de `_migrateToV3` para ser fieles.

## Criterios de éxito

- `flutter test` pasa localmente y en CI, y un test rojo bloquea el merge.
- Existe al menos un test por cada una de las cinco áreas.
- La prueba de equivalencia de esquemas pasa (nueva == migrada).
- Ningún cambio de comportamiento visible en la app.
