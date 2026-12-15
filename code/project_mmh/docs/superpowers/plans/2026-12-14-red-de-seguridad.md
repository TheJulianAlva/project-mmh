# Red de seguridad Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Poder probar `DatabaseHelper` y los repositorios con SQLite real, cubrir migraciones y reglas de negocio de mayor riesgo, y que un test rojo bloquee el merge en CI.

**Architecture:** Se agrega a `DatabaseHelper` un constructor `forTesting(path)` (instancia no singleton) y un `close()`. Los tests abren bases SQLite en archivos temporales mediante `sqflite_common_ffi`, siembran datos con SQL crudo y ejercitan repositorios reales. Las migraciones se prueban creando bases "legadas" (v1/v2/v3) desde fixtures SQL y abriéndolas con el helper actual.

**Tech Stack:** Flutter 3.44.8, sqflite 2.4.2, `sqflite_common_ffi` (dev), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-12-14-red-de-seguridad-design.md`

## Global Constraints

- Línea base verificada el 2026-12-14: `flutter test --no-pub` pasa completo (73 tests). No debe romperse ninguno.
- Cero cambios de comportamiento de la app: solo se agrega `DatabaseHelper.forTesting` y `DatabaseHelper.close()`, y `_database` pasa de campo estático a de instancia (el singleton sigue siendo la única instancia de producción).
- No ejecutar `dart format` sobre todo `lib/` (ver memoria `flutter-version-y-dart-format`). Formatear solo los archivos nuevos o tocados.
- Commits en español, prefijo en minúscula (`test:`, `refactor:`, `ci:`), en una rama distinta de `main`. **Sin** líneas `Co-Authored-By` ni `Claude-Session` (ver memoria `commit-coauthoria`).
- No agregar al índice `.agents/` ni `docs/release-notes-1.2.1.md` (archivos no relacionados que ya estaban sin versionar).
- Los tests de datos usan un archivo SQLite temporal por test (nunca el singleton ni rutas de la app).
- Verificación por tarea: `flutter test --no-pub <archivo>` y al final de cada tarea `flutter analyze --no-fatal-infos` sin errores ni warnings nuevos (baseline ~17 infos).

## File Structure

| Archivo | Responsabilidad |
|---|---|
| `lib/core/database/database_helper.dart` (modificar) | `forTesting(path)`, `close()`, `_database` de instancia |
| `test/helpers/test_database.dart` (crear) | `initSqfliteFfi`, `TestDb`, `tableNames`, `describeSchema` |
| `test/helpers/legacy_schemas.dart` (crear) | SQL de esquemas v1/v2/v3 y `createLegacyDb` con datos semilla |
| `test/helpers/seed.dart` (crear) | `seedBase(helper)`: periodo, clínica, objetivo, paciente |
| `test/helpers/fakes.dart` (crear) | `FakeImageService` |
| `test/core/database/database_helper_test.dart` (crear) | Apertura, FKs, close, downgrade |
| `test/core/database/migrations_test.dart` (crear) | Migraciones v1/v2/v3 → v4 y equivalencia de esquemas |
| `test/features/agenda/agenda_repository_test.dart` (crear) | Lote atómico, progreso de objetivos, cascada |
| `test/features/notas/notas_repository_test.dart` (crear) | items_json, cascada de cotizaciones, convertido |
| `test/features/pacientes/patient_repository_test.dart` (crear) | Soft/hard delete, cambio de expediente |
| `test/features/clinicas_metas/clinicas_repository_test.dart` (crear) | Unicidad por periodo, cascada de periodo |
| `test/features/odontograma/odontograma_repository_test.dart` (crear) | Seed de 52 piezas, persistencia, unicidad |
| `pubspec.yaml` (modificar) | dev dependency `sqflite_common_ffi` |
| `.github/workflows/<flutter-ci>.yml` (modificar) | Quitar `continue-on-error`, asegurar libsqlite3 |

---

### Task 0: Rama y ajustes al spec

**Files:**
- Modify: `docs/superpowers/specs/2026-12-14-red-de-seguridad-design.md`
- Add: `docs/superpowers/plans/2026-12-14-red-de-seguridad.md`

- [ ] **Step 1: Crear la rama**

```bash
cd /home/the_julian_alva/Documentos/Projects/project-mmh
git switch -c test/red-de-seguridad
```
Expected: `Switched to a new branch 'test/red-de-seguridad'`

- [ ] **Step 2: Ajustar el spec a lo descubierto al leer el código**

En el spec, sustituir la línea de equivalencia de esquemas (sección 2, punto 1) por:

```markdown
   - **Equivalencia de esquemas:** la estructura de una base nueva
     (`onCreate`) coincide con la de una migrada desde v1, v2 y v3. Se compara
     por columnas (`PRAGMA table_info`), llaves foráneas
     (`PRAGMA foreign_key_list`) e índices creados (`PRAGMA index_list`), no
     por el SQL crudo de `sqlite_master`: las bases migradas desde v1 no
     tienen los `CHECK` de las nuevas (límite conocido de las migraciones).
```

Sustituir en la sección 1 el viñeta que empieza con "Los repositorios ya aceptan" por:

```markdown
- Los repositorios ya aceptan `DatabaseHelper? dbHelper` por parámetro, y
  `OdontogramaRepository` lo recibe por constructor; no requieren cambios.
```

Sustituir en la sección 2, punto 5, el texto por:

```markdown
5. **Odontograma.** Seed de las 52 piezas ISO, persistencia de una pieza
   (incluido el estado `ProtesisFija`), y unicidad de un odontograma por
   paciente. `PiezaDental.toDb()` no persiste `id_grupo_puente`, por lo que
   los grupos de puente no se prueban aquí.
```

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/specs/2026-12-14-red-de-seguridad-design.md docs/superpowers/plans/2026-12-14-red-de-seguridad.md
git commit -m "docs: agrega spec y plan de la red de seguridad de datos"
```

---

### Task 1: Punto de inyección en `DatabaseHelper` y primeros tests

**Files:**
- Modify: `lib/core/database/database_helper.dart` (campos y `_initDatabase`, líneas ~6-37)
- Modify: `pubspec.yaml` (dev_dependencies)
- Create: `test/helpers/test_database.dart`
- Test: `test/core/database/database_helper_test.dart`

**Interfaces:**
- Produces (usado por todas las tareas siguientes):
  - `DatabaseHelper.forTesting(String path)` → instancia independiente sobre `path`.
  - `Future<void> DatabaseHelper.close()` → cierra y permite reabrir.
  - `void initSqfliteFfi()` → llamar en `setUpAll`.
  - `class TestDb { static TestDb create(); String path; DatabaseHelper helper(); void dispose(); }`
  - `Future<List<String>> tableNames(Database db)`
  - `Future<Map<String, Object>> describeSchema(Database db)`

- [ ] **Step 1: Agregar la dependencia**

```bash
cd /home/the_julian_alva/Documentos/Projects/project-mmh/code/project_mmh
flutter pub add --dev sqflite_common_ffi
```
Expected: `sqflite_common_ffi` aparece en `dev_dependencies` de `pubspec.yaml` y `pubspec.lock` se actualiza.

- [ ] **Step 2: Escribir el helper de tests**

Crear `test/helpers/test_database.dart`:

```dart
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Inicializa sqflite sobre FFI para tests de VM. Llamar en `setUpAll`.
void initSqfliteFfi() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}

/// Base SQLite temporal en archivo, aislada por test.
class TestDb {
  TestDb._(this._dir) : path = p.join(_dir.path, 'test.db');

  final Directory _dir;

  /// Ruta del archivo `.db` (aún no existe hasta que algo lo abra).
  final String path;

  static TestDb create() =>
      TestDb._(Directory.systemTemp.createTempSync('klinik_db_test_'));

  /// Helper no singleton apuntando a [path].
  DatabaseHelper helper() => DatabaseHelper.forTesting(path);

  void dispose() {
    if (_dir.existsSync()) _dir.deleteSync(recursive: true);
  }
}

/// Nombres de tablas de usuario, ordenados.
Future<List<String>> tableNames(Database db) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' ORDER BY name",
  );
  return rows.map((r) => r['name'] as String).toList();
}

/// Descripción estructural del esquema (columnas, llaves foráneas e índices
/// creados explícitamente). No incluye los `CHECK`: las bases migradas desde
/// v1 no los tienen y es un límite conocido de las migraciones.
Future<Map<String, Object>> describeSchema(Database db) async {
  final result = <String, Object>{};
  for (final table in await tableNames(db)) {
    final columns = (await db.rawQuery('PRAGMA table_info($table)'))
        .map(
          (c) =>
              '${c['name']}|${c['type']}|${c['notnull']}|'
              '${c['dflt_value']}|${c['pk']}',
        )
        .toList();
    final foreignKeys = (await db.rawQuery('PRAGMA foreign_key_list($table)'))
        .map(
          (f) => '${f['from']}->${f['table']}.${f['to']}|${f['on_delete']}',
        )
        .toList()
      ..sort();
    final indexes = <String>[];
    for (final idx in await db.rawQuery('PRAGMA index_list($table)')) {
      if (idx['origin'] != 'c') continue;
      final cols = (await db.rawQuery('PRAGMA index_info(${idx['name']})'))
          .map((c) => c['name'])
          .join(',');
      indexes.add('${idx['name']}|unique=${idx['unique']}|$cols');
    }
    indexes.sort();
    result[table] = {
      'columns': columns,
      'foreignKeys': foreignKeys,
      'indexes': indexes,
    };
  }
  return result;
}
```

- [ ] **Step 3: Escribir el test que falla**

Crear `test/core/database/database_helper_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;

  setUp(() {
    testDb = TestDb.create();
    helper = testDb.helper();
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  test('una base nueva se crea en la versión 4 con todas las tablas', () async {
    final db = await helper.database;
    expect(await db.getVersion(), 4);
    expect(await tableNames(db), [
      'clinicas',
      'notas',
      'objetivos',
      'odontogramas',
      'pacientes',
      'periodos',
      'piezas_dentales',
      'sesiones',
      'tratamientos',
    ]);
  });

  test('las llaves foráneas quedan habilitadas al abrir', () async {
    final db = await helper.database;
    final rows = await db.rawQuery('PRAGMA foreign_keys');
    expect(rows.first['foreign_keys'], 1);
  });

  test('close permite reabrir la base y conserva los datos', () async {
    final db = await helper.database;
    await db.insert('periodos', {'nombre_periodo': '2026-1'});

    await helper.close();

    final reopened = await helper.database;
    final rows = await reopened.query('periodos');
    expect(rows, hasLength(1));
    expect(rows.first['nombre_periodo'], '2026-1');
  });

  test('forTesting no comparte conexión con otra instancia', () async {
    final other = TestDb.create();
    final otherHelper = other.helper();
    addTearDown(() async {
      await otherHelper.close();
      other.dispose();
    });

    final db = await helper.database;
    await db.insert('periodos', {'nombre_periodo': 'solo-en-A'});

    final otherDb = await otherHelper.database;
    expect(await otherDb.query('periodos'), isEmpty);
  });

  test('un downgrade conserva los datos (no destructivo)', () async {
    // Base creada por una "versión futura" (5) con una fila.
    final raw = await databaseFactory.openDatabase(
      testDb.path,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE periodos ('
            'id_periodo INTEGER PRIMARY KEY AUTOINCREMENT, '
            'nombre_periodo TEXT NOT NULL)',
          );
          await db.insert('periodos', {'nombre_periodo': 'futuro'});
        },
      ),
    );
    await raw.close();

    // El helper actual (versión 4) la abre sin borrarla.
    final db = await helper.database;
    final rows = await db.query('periodos');
    expect(rows, hasLength(1));
    expect(rows.first['nombre_periodo'], 'futuro');
  });
}
```

- [ ] **Step 4: Ejecutar para verificar que falla**

Run: `flutter test --no-pub test/core/database/database_helper_test.dart`
Expected: FAIL de compilación: `The method 'forTesting' isn't defined for the type 'DatabaseHelper'` y `The method 'close' isn't defined`.

- [ ] **Step 5: Implementar el cambio mínimo en `DatabaseHelper`**

En `lib/core/database/database_helper.dart`, reemplazar el bloque:

```dart
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() {
    return _instance;
  }

  DatabaseHelper._internal();

  static const int _databaseVersion = 4;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'odontologia_student.db');
    return await openDatabase(
```

por:

```dart
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();

  factory DatabaseHelper() {
    return _instance;
  }

  DatabaseHelper._internal() : _pathOverride = null;

  /// Instancia independiente (no singleton) sobre [path], con las mismas
  /// migraciones y configuración que producción. Solo para tests.
  @visibleForTesting
  DatabaseHelper.forTesting(String path) : _pathOverride = path;

  /// Ruta alternativa a la base de producción; `null` usa la ruta de la app.
  final String? _pathOverride;
  Database? _database;

  static const int _databaseVersion = 4;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Cierra la conexión. La siguiente lectura de [database] la reabre.
  Future<void> close() async {
    final db = _database;
    _database = null;
    await db?.close();
  }

  Future<Database> _initDatabase() async {
    final path =
        _pathOverride ??
        join(await getDatabasesPath(), 'odontologia_student.db');
    return await openDatabase(
```

- [ ] **Step 6: Ejecutar para verificar que pasa**

Run: `flutter test --no-pub test/core/database/database_helper_test.dart`
Expected: PASS (5 tests). Si falla al cargar SQLite (`Failed to load dynamic library 'libsqlite3.so'`), instalar `libsqlite3-dev` (`sudo apt-get install -y libsqlite3-dev`) y reintentar; anotar el hallazgo para la Tarea 7.

- [ ] **Step 7: Verificar que nada se rompió**

Run: `flutter analyze --no-fatal-infos && flutter test --no-pub`
Expected: sin errores/warnings nuevos; toda la suite verde (73 anteriores + 5 nuevos).

- [ ] **Step 8: Commit**

```bash
dart format test/helpers/test_database.dart test/core/database/database_helper_test.dart lib/core/database/database_helper.dart
git add pubspec.yaml pubspec.lock lib/core/database/database_helper.dart test/helpers/test_database.dart test/core/database/database_helper_test.dart
git commit -m "test: agrega DatabaseHelper.forTesting y pruebas de apertura de la base"
```

> Nota: si `dart format` reordena código de `database_helper.dart` más allá de los bloques tocados (versión de Flutter distinta de la que lo formateó), descartar esos cambios con `git checkout -p` y conservar solo los de la Tarea 1.

---

### Task 2: Migraciones y equivalencia de esquemas

**Files:**
- Create: `test/helpers/legacy_schemas.dart`
- Test: `test/core/database/migrations_test.dart`

**Interfaces:**
- Consumes: `TestDb`, `initSqfliteFfi`, `describeSchema`, `tableNames` (Tarea 1).
- Produces: `schemaV1`, `schemaV2`, `schemaV3` (`List<String>`) y
  `Future<void> createLegacyDb(String path, int version, List<String> schema, {bool duplicateOdontograma = false})`.

- [ ] **Step 1: Escribir los fixtures de esquemas legados**

Crear `test/helpers/legacy_schemas.dart`. v1 viene del commit `ff693b1`; v2 agrega `deleted_at`; v3 es el esquema previo a la tabla `notas` (equivale a las secciones 1-3 de `_onCreate`).

```dart
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Esquema de la versión 1 (commit ff693b1).
const schemaV1 = <String>[
  '''
  CREATE TABLE periodos (
    id_periodo INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre_periodo TEXT NOT NULL
  )''',
  '''
  CREATE TABLE clinicas (
    id_clinica INTEGER PRIMARY KEY AUTOINCREMENT,
    id_periodo INTEGER NOT NULL,
    nombre_clinica TEXT NOT NULL UNIQUE,
    color TEXT NOT NULL,
    horarios TEXT,
    FOREIGN KEY (id_periodo) REFERENCES periodos (id_periodo) ON DELETE CASCADE
  )''',
  '''
  CREATE TABLE objetivos (
    id_objetivo INTEGER PRIMARY KEY AUTOINCREMENT,
    id_clinica INTEGER NOT NULL,
    nombre_tratamiento TEXT NOT NULL,
    cantidad_meta INTEGER NOT NULL,
    cantidad_actual INTEGER NOT NULL DEFAULT 0,
    FOREIGN KEY (id_clinica) REFERENCES clinicas (id_clinica) ON DELETE CASCADE
  )''',
  '''
  CREATE TABLE pacientes (
    id_expediente TEXT PRIMARY KEY,
    nombre TEXT NOT NULL,
    primer_apellido TEXT NOT NULL,
    segundo_apellido TEXT,
    edad INTEGER NOT NULL,
    sexo TEXT NOT NULL,
    telefono TEXT,
    padecimiento_relevante TEXT,
    informacion_adicional TEXT,
    imagenes_paths TEXT
  )''',
  '''
  CREATE TABLE odontogramas (
    id_odontograma INTEGER PRIMARY KEY AUTOINCREMENT,
    id_expediente TEXT NOT NULL,
    FOREIGN KEY (id_expediente) REFERENCES pacientes (id_expediente) ON DELETE CASCADE
  )''',
  '''
  CREATE TABLE piezas_dentales (
    id_pieza TEXT PRIMARY KEY,
    id_odontograma INTEGER NOT NULL,
    numero_pieza INTEGER NOT NULL,
    tipo_diente TEXT,
    estado_general TEXT,
    id_grupo_puente TEXT,
    superficies TEXT,
    tiene_sellador INTEGER DEFAULT 0,
    FOREIGN KEY (id_odontograma) REFERENCES odontogramas (id_odontograma) ON DELETE CASCADE
  )''',
  '''
  CREATE TABLE tratamientos (
    id_tratamiento INTEGER PRIMARY KEY AUTOINCREMENT,
    id_clinica INTEGER NOT NULL,
    id_expediente TEXT NOT NULL,
    id_objetivo INTEGER,
    nombre_tratamiento TEXT NOT NULL,
    fecha_creacion TEXT NOT NULL,
    estado TEXT NOT NULL,
    FOREIGN KEY (id_clinica) REFERENCES clinicas (id_clinica) ON DELETE CASCADE,
    FOREIGN KEY (id_expediente) REFERENCES pacientes (id_expediente) ON DELETE CASCADE,
    FOREIGN KEY (id_objetivo) REFERENCES objetivos (id_objetivo) ON DELETE SET NULL
  )''',
  '''
  CREATE TABLE sesiones (
    id_sesion INTEGER PRIMARY KEY AUTOINCREMENT,
    id_tratamiento INTEGER NOT NULL,
    fecha_inicio TEXT NOT NULL,
    fecha_fin TEXT NOT NULL,
    estado_asistencia TEXT,
    FOREIGN KEY (id_tratamiento) REFERENCES tratamientos (id_tratamiento) ON DELETE CASCADE
  )''',
];

/// v2: soft delete de pacientes.
const schemaV2 = <String>[
  ...schemaV1,
  'ALTER TABLE pacientes ADD COLUMN deleted_at TEXT',
];

/// v3: clínica única por periodo, odontograma único por paciente, índices y
/// CHECKs (todo lo de `_onCreate` salvo la tabla `notas`).
const schemaV3 = <String>[
  '''
  CREATE TABLE periodos (
    id_periodo INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre_periodo TEXT NOT NULL CHECK(LENGTH(nombre_periodo) > 0)
  )''',
  '''
  CREATE TABLE clinicas (
    id_clinica INTEGER PRIMARY KEY AUTOINCREMENT,
    id_periodo INTEGER NOT NULL,
    nombre_clinica TEXT NOT NULL CHECK(LENGTH(nombre_clinica) > 0),
    color TEXT NOT NULL,
    horarios TEXT,
    FOREIGN KEY (id_periodo) REFERENCES periodos (id_periodo) ON DELETE CASCADE,
    UNIQUE (id_periodo, nombre_clinica)
  )''',
  '''
  CREATE TABLE objetivos (
    id_objetivo INTEGER PRIMARY KEY AUTOINCREMENT,
    id_clinica INTEGER NOT NULL,
    nombre_tratamiento TEXT NOT NULL,
    cantidad_meta INTEGER NOT NULL CHECK(cantidad_meta > 0),
    cantidad_actual INTEGER NOT NULL DEFAULT 0 CHECK(cantidad_actual >= 0),
    FOREIGN KEY (id_clinica) REFERENCES clinicas (id_clinica) ON DELETE CASCADE
  )''',
  '''
  CREATE TABLE pacientes (
    id_expediente TEXT PRIMARY KEY,
    nombre TEXT NOT NULL CHECK(LENGTH(nombre) > 0),
    primer_apellido TEXT NOT NULL CHECK(LENGTH(primer_apellido) > 0),
    segundo_apellido TEXT,
    edad INTEGER NOT NULL CHECK(edad >= 0 AND edad <= 120),
    sexo TEXT NOT NULL,
    telefono TEXT,
    padecimiento_relevante TEXT,
    informacion_adicional TEXT,
    imagenes_paths TEXT,
    deleted_at TEXT
  )''',
  '''
  CREATE TABLE odontogramas (
    id_odontograma INTEGER PRIMARY KEY AUTOINCREMENT,
    id_expediente TEXT NOT NULL,
    FOREIGN KEY (id_expediente) REFERENCES pacientes (id_expediente) ON DELETE CASCADE
  )''',
  'CREATE UNIQUE INDEX idx_odontogramas_expediente ON odontogramas (id_expediente)',
  '''
  CREATE TABLE piezas_dentales (
    id_pieza TEXT PRIMARY KEY,
    id_odontograma INTEGER NOT NULL,
    numero_pieza INTEGER NOT NULL CHECK(numero_pieza > 0),
    tipo_diente TEXT,
    estado_general TEXT,
    id_grupo_puente TEXT,
    superficies TEXT,
    tiene_sellador INTEGER DEFAULT 0 CHECK(tiene_sellador IN (0, 1)),
    FOREIGN KEY (id_odontograma) REFERENCES odontogramas (id_odontograma) ON DELETE CASCADE
  )''',
  'CREATE INDEX idx_piezas_odontograma ON piezas_dentales (id_odontograma)',
  '''
  CREATE TABLE tratamientos (
    id_tratamiento INTEGER PRIMARY KEY AUTOINCREMENT,
    id_clinica INTEGER NOT NULL,
    id_expediente TEXT NOT NULL,
    id_objetivo INTEGER,
    nombre_tratamiento TEXT NOT NULL CHECK(LENGTH(nombre_tratamiento) > 0),
    fecha_creacion TEXT NOT NULL,
    estado TEXT NOT NULL,
    FOREIGN KEY (id_clinica) REFERENCES clinicas (id_clinica) ON DELETE CASCADE,
    FOREIGN KEY (id_expediente) REFERENCES pacientes (id_expediente) ON DELETE CASCADE,
    FOREIGN KEY (id_objetivo) REFERENCES objetivos (id_objetivo) ON DELETE SET NULL
  )''',
  'CREATE INDEX idx_tratamientos_expediente ON tratamientos (id_expediente)',
  'CREATE INDEX idx_tratamientos_clinica ON tratamientos (id_clinica)',
  '''
  CREATE TABLE sesiones (
    id_sesion INTEGER PRIMARY KEY AUTOINCREMENT,
    id_tratamiento INTEGER NOT NULL,
    fecha_inicio TEXT NOT NULL,
    fecha_fin TEXT NOT NULL,
    estado_asistencia TEXT,
    FOREIGN KEY (id_tratamiento) REFERENCES tratamientos (id_tratamiento) ON DELETE CASCADE
  )''',
  'CREATE INDEX idx_sesiones_tratamiento ON sesiones (id_tratamiento)',
];

/// Crea en [path] una base "de una versión anterior": aplica [schema], la
/// marca como [version] y le siembra datos de ejemplo. Con
/// [duplicateOdontograma] agrega un segundo odontograma del mismo paciente
/// (posible en v1/v2; la migración a v3 debe de-duplicarlo).
Future<void> createLegacyDb(
  String path,
  int version,
  List<String> schema, {
  bool duplicateOdontograma = false,
}) async {
  final db = await databaseFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: version,
      onCreate: (db, _) async {
        for (final statement in schema) {
          await db.execute(statement);
        }
        await _seedLegacyData(db, duplicateOdontograma);
      },
    ),
  );
  await db.close();
}

Future<void> _seedLegacyData(Database db, bool duplicateOdontograma) async {
  await db.insert('periodos', {'id_periodo': 1, 'nombre_periodo': '2025-2'});
  await db.insert('clinicas', {
    'id_clinica': 1,
    'id_periodo': 1,
    'nombre_clinica': 'Integral I',
    'color': '#fc4391',
  });
  await db.insert('objetivos', {
    'id_objetivo': 1,
    'id_clinica': 1,
    'nombre_tratamiento': 'Endodoncia',
    'cantidad_meta': 10,
    'cantidad_actual': 2,
  });
  await db.insert('pacientes', {
    'id_expediente': 'EXP-1',
    'nombre': 'Ana',
    'primer_apellido': 'López',
    'edad': 30,
    'sexo': 'F',
  });
  await db.insert('tratamientos', {
    'id_tratamiento': 1,
    'id_clinica': 1,
    'id_expediente': 'EXP-1',
    'id_objetivo': 1,
    'nombre_tratamiento': 'Endodoncia pieza 36',
    'fecha_creacion': '2026-01-01T10:00:00',
    'estado': 'concluido',
  });
  await db.insert('sesiones', {
    'id_sesion': 1,
    'id_tratamiento': 1,
    'fecha_inicio': '2026-01-02T10:00:00',
    'fecha_fin': '2026-01-02T11:00:00',
    'estado_asistencia': 'programada',
  });
  await db.insert('odontogramas', {
    'id_odontograma': 1,
    'id_expediente': 'EXP-1',
  });
  await db.insert('piezas_dentales', {
    'id_pieza': 'p1',
    'id_odontograma': 1,
    'numero_pieza': 36,
    'estado_general': 'Sano',
  });
  if (duplicateOdontograma) {
    await db.insert('odontogramas', {
      'id_odontograma': 2,
      'id_expediente': 'EXP-1',
    });
    await db.insert('piezas_dentales', {
      'id_pieza': 'p2',
      'id_odontograma': 2,
      'numero_pieza': 11,
      'estado_general': 'Sano',
    });
  }
}
```

- [ ] **Step 2: Escribir los tests de migración**

Crear `test/core/database/migrations_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/legacy_schemas.dart';
import '../../helpers/test_database.dart';

typedef _LegacyCase = ({int version, List<String> schema, bool duplicate});

void main() {
  setUpAll(initSqfliteFfi);

  final cases = <_LegacyCase>[
    (version: 1, schema: schemaV1, duplicate: true),
    (version: 2, schema: schemaV2, duplicate: true),
    (version: 3, schema: schemaV3, duplicate: false),
  ];

  // Esquema de referencia: base nueva creada con `onCreate`.
  late Map<String, Object> freshSchema;

  setUpAll(() async {
    final fresh = TestDb.create();
    final helper = fresh.helper();
    freshSchema = await describeSchema(await helper.database);
    await helper.close();
    fresh.dispose();
  });

  for (final c in cases) {
    group('migración v${c.version} → v4', () {
      late TestDb testDb;
      late DatabaseHelper helper;

      setUp(() async {
        testDb = TestDb.create();
        await createLegacyDb(
          testDb.path,
          c.version,
          c.schema,
          duplicateOdontograma: c.duplicate,
        );
        helper = testDb.helper();
      });

      tearDown(() async {
        await helper.close();
        testDb.dispose();
      });

      test('queda en la versión 4 y crea la tabla notas vacía', () async {
        final db = await helper.database;
        expect(await db.getVersion(), 4);
        expect(await db.query('notas'), isEmpty);
      });

      test('conserva los datos de todas las tablas', () async {
        final db = await helper.database;
        expect((await db.query('periodos')).single['nombre_periodo'], '2025-2');
        expect(
          (await db.query('clinicas')).single['nombre_clinica'],
          'Integral I',
        );
        expect((await db.query('objetivos')).single['cantidad_actual'], 2);
        expect((await db.query('pacientes')).single['id_expediente'], 'EXP-1');
        // Reconstruir `clinicas` no debe disparar ON DELETE CASCADE.
        expect(await db.query('tratamientos'), hasLength(1));
        expect(await db.query('sesiones'), hasLength(1));
      });

      test('de-duplica odontogramas y limpia piezas huérfanas', () async {
        final db = await helper.database;
        expect(await db.query('odontogramas'), hasLength(1));
        final piezas = await db.query('piezas_dentales');
        expect(piezas.map((r) => r['id_pieza']), ['p1']);
      });

      test('el paciente tiene la columna deleted_at', () async {
        final db = await helper.database;
        final columns = (await db.rawQuery('PRAGMA table_info(pacientes)'))
            .map((r) => r['name']);
        expect(columns, contains('deleted_at'));
      });

      test('no deja violaciones de llaves foráneas', () async {
        final db = await helper.database;
        expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      });

      test('la clínica es única por periodo, no global', () async {
        final db = await helper.database;
        await db.insert('periodos', {
          'id_periodo': 2,
          'nombre_periodo': '2026-1',
        });
        // Mismo nombre en otro periodo: permitido.
        await db.insert('clinicas', {
          'id_periodo': 2,
          'nombre_clinica': 'Integral I',
          'color': '#000000',
        });
        // Mismo nombre en el mismo periodo: rechazado.
        expect(
          () => db.insert('clinicas', {
            'id_periodo': 2,
            'nombre_clinica': 'Integral I',
            'color': '#111111',
          }),
          throwsA(isA<DatabaseException>()),
        );
      });

      test('el esquema migrado es equivalente al de una base nueva', () async {
        final db = await helper.database;
        expect(await describeSchema(db), freshSchema);
      });
    });
  }
}
```

- [ ] **Step 3: Ejecutar**

Run: `flutter test --no-pub test/core/database/migrations_test.dart`
Expected: PASS (7 tests × 3 versiones = 21).

Si **falla la equivalencia de esquemas**, es un hallazgo real, no un error del test. Leer el diff que imprime `expect`, y:
- Si la divergencia es un cambio de orden de columnas o nombre de índice entre `onCreate` y las migraciones, **no** cambiar el esquema de producción en este plan: registrar la diferencia en el mensaje del commit y en una nota al final del spec, y afirmar explícitamente la diferencia esperada en el test (comparar contra `freshSchema` con la diferencia aplicada), con un comentario que explique por qué.
- Si falla otra aserción (datos perdidos, FKs rotas), detener el plan y reportarlo: es un bug de migración.

- [ ] **Step 4: Commit**

```bash
dart format test/helpers/legacy_schemas.dart test/core/database/migrations_test.dart
git add test/helpers/legacy_schemas.dart test/core/database/migrations_test.dart
git commit -m "test: agrega pruebas de migración v1, v2 y v3 a v4 y equivalencia de esquemas"
```

---

### Task 3: Tests del repositorio de agenda

**Files:**
- Create: `test/helpers/seed.dart`
- Test: `test/features/agenda/agenda_repository_test.dart`

**Interfaces:**
- Consumes: `TestDb`, `initSqfliteFfi` (Tarea 1).
- Produces: `Future<void> seedBase(DatabaseHelper helper)`: inserta periodo 1, clínica 1 (`Endodoncia I`), objetivo 1 (meta 5, actual 0) y paciente `EXP-001` (Ana López).

- [ ] **Step 1: Escribir el seed compartido**

Crear `test/helpers/seed.dart`:

```dart
import 'package:project_mmh/core/database/database_helper.dart';

/// Datos mínimos y coherentes: periodo 1, clínica 1, objetivo 1 (meta 5,
/// actual 0) y paciente `EXP-001`.
Future<void> seedBase(DatabaseHelper helper) async {
  final db = await helper.database;
  await db.insert('periodos', {'id_periodo': 1, 'nombre_periodo': '2026-1'});
  await db.insert('clinicas', {
    'id_clinica': 1,
    'id_periodo': 1,
    'nombre_clinica': 'Endodoncia I',
    'color': '#fc4391',
  });
  await db.insert('objetivos', {
    'id_objetivo': 1,
    'id_clinica': 1,
    'nombre_tratamiento': 'Endodoncia',
    'cantidad_meta': 5,
    'cantidad_actual': 0,
  });
  await db.insert('pacientes', {
    'id_expediente': 'EXP-001',
    'nombre': 'Ana',
    'primer_apellido': 'López',
    'edad': 30,
    'sexo': 'F',
  });
}
```

- [ ] **Step 2: Escribir los tests**

Crear `test/features/agenda/agenda_repository_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/agenda/data/repositories/agenda_repository.dart';
import 'package:project_mmh/features/agenda/domain/estado_asistencia.dart';
import 'package:project_mmh/features/agenda/domain/estado_tratamiento.dart';
import 'package:project_mmh/features/agenda/domain/sesion.dart';
import 'package:project_mmh/features/agenda/domain/tratamiento.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

Tratamiento _tratamiento({
  int idClinica = 1,
  int? idObjetivo = 1,
  String nombre = 'Endodoncia pieza 36',
}) => Tratamiento(
  idClinica: idClinica,
  idExpediente: 'EXP-001',
  idObjetivo: idObjetivo,
  nombreTratamiento: nombre,
  fechaCreacion: '2026-01-01T10:00:00',
  estado: EstadoTratamiento.pendiente,
);

Sesion _sesion({String inicio = '2026-01-02T10:00:00'}) => Sesion(
  idTratamiento: 0, // se reemplaza por el id real del tratamiento
  fechaInicio: inicio,
  fechaFin: '2026-01-02T11:00:00',
  estadoAsistencia: EstadoAsistencia.programada,
);

Future<int> _count(DatabaseHelper helper, String table) async {
  final db = await helper.database;
  return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $table'),
      ) ??
      0;
}

Future<int> _progreso(DatabaseHelper helper, int idObjetivo) async {
  final db = await helper.database;
  final rows = await db.query(
    'objetivos',
    columns: ['cantidad_actual'],
    where: 'id_objetivo = ?',
    whereArgs: [idObjetivo],
  );
  return rows.single['cantidad_actual'] as int;
}

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late AgendaRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = AgendaRepository(dbHelper: helper);
    await seedBase(helper);
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  group('createTratamientosEnLote', () {
    test('crea cada tratamiento con una copia de las sesiones', () async {
      final ids = await repo.createTratamientosEnLote(
        [_tratamiento(nombre: 'A'), _tratamiento(nombre: 'B')],
        [_sesion(), _sesion(inicio: '2026-01-09T10:00:00')],
      );

      expect(ids, hasLength(2));
      expect(await _count(helper, 'tratamientos'), 2);
      expect(await _count(helper, 'sesiones'), 4);
      for (final id in ids) {
        expect(await repo.getSesionesByTratamiento(id), hasLength(2));
      }
    });

    test('es atómico: si uno falla no se guarda nada', () async {
      // El segundo tratamiento apunta a una clínica inexistente (viola la FK).
      await expectLater(
        repo.createTratamientosEnLote(
          [_tratamiento(nombre: 'A'), _tratamiento(idClinica: 99)],
          [_sesion()],
        ),
        throwsA(isA<DatabaseException>()),
      );

      expect(await _count(helper, 'tratamientos'), 0);
      expect(await _count(helper, 'sesiones'), 0);
    });
  });

  group('progreso de objetivos', () {
    test('finalizar un tratamiento suma al objetivo y es idempotente', () async {
      final id = await repo.createTratamiento(_tratamiento());

      await repo.markTreatmentAsFinalized(id);
      expect(await _progreso(helper, 1), 1);

      await repo.markTreatmentAsFinalized(id);
      expect(await _progreso(helper, 1), 1);
    });

    test('reasignar el objetivo recalcula ambos', () async {
      final db = await helper.database;
      await db.insert('objetivos', {
        'id_objetivo': 2,
        'id_clinica': 1,
        'nombre_tratamiento': 'Resina',
        'cantidad_meta': 3,
      });
      final id = await repo.createTratamiento(_tratamiento());
      await repo.markTreatmentAsFinalized(id);
      expect(await _progreso(helper, 1), 1);

      final actual = (await repo.getTratamientoById(id))!;
      await repo.updateTratamiento(actual.copyWith(idObjetivo: 2));

      expect(await _progreso(helper, 1), 0);
      expect(await _progreso(helper, 2), 1);
    });

    test('borrar un tratamiento concluido resta del objetivo', () async {
      final id = await repo.createTratamiento(_tratamiento());
      await repo.markTreatmentAsFinalized(id);
      expect(await _progreso(helper, 1), 1);

      await repo.deleteTratamiento(id);

      expect(await _progreso(helper, 1), 0);
    });
  });

  group('borrado', () {
    test('borrar un tratamiento borra sus sesiones', () async {
      final ids = await repo.createTratamientosEnLote(
        [_tratamiento()],
        [_sesion(), _sesion(inicio: '2026-01-09T10:00:00')],
      );
      expect(await _count(helper, 'sesiones'), 2);

      await repo.deleteTratamiento(ids.single);

      expect(await _count(helper, 'tratamientos'), 0);
      expect(await _count(helper, 'sesiones'), 0);
    });
  });

  group('getAllTratamientosRich', () {
    test('enriquece con paciente y clínica y calcula la próxima sesión', () async {
      final futura = DateTime.now().add(const Duration(days: 1));
      final ids = await repo.createTratamientosEnLote(
        [_tratamiento()],
        [_sesion(inicio: futura.toIso8601String())],
      );

      final rich = await repo.getAllTratamientosRich();

      expect(rich, hasLength(1));
      expect(rich.single.nombrePaciente, 'Ana López');
      expect(rich.single.nombreClinica, 'Endodoncia I');
      expect(rich.single.tratamiento.idTratamiento, ids.single);
      expect(rich.single.proximaSesion, isNotNull);
    });
  });
}
```

- [ ] **Step 3: Ejecutar**

Run: `flutter test --no-pub test/features/agenda/agenda_repository_test.dart`
Expected: PASS (7 tests). Si un test falla porque el repositorio **no** se comporta como el spec describe (p. ej. el lote no es atómico), es un hallazgo: detener y reportar con la salida, no ajustar el test para que pase.

- [ ] **Step 4: Commit**

```bash
dart format test/helpers/seed.dart test/features/agenda/agenda_repository_test.dart
git add test/helpers/seed.dart test/features/agenda/agenda_repository_test.dart
git commit -m "test: agrega pruebas del repositorio de agenda"
```

---

### Task 4: Tests del repositorio de notas

**Files:**
- Test: `test/features/notas/notas_repository_test.dart`

**Interfaces:**
- Consumes: `TestDb`, `initSqfliteFfi` (Tarea 1).

- [ ] **Step 1: Escribir los tests**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/notas/data/repositories/notas_repository.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';

import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late NotasRepository repo;

  setUp(() {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = NotasRepository(dbHelper: helper);
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  Nota lista({String fecha = '2026-09-01T10:00:00.000'}) => Nota(
    tipo: NotaTipo.listaMateriales,
    contenido: 'Materiales endodoncia',
    fecha: fecha,
    items: const [
      NotaItem(nombre: 'Resina', cantidad: 3, unidad: 'pza'),
      NotaItem(nombre: 'Lima', cantidad: 1.5, precioUnitario: 25.5),
    ],
  );

  test('items_json hace ida y vuelta por la base', () async {
    final id = await repo.insertNota(lista());

    final leida = await repo.getNotaById(id);

    expect(leida, isNotNull);
    expect(leida!.tipo, NotaTipo.listaMateriales);
    expect(leida.items, lista().items);
  });

  test('el total de una cotización se calcula desde los items guardados', () async {
    final idLista = await repo.insertNota(lista());
    final idCot = await repo.insertNota(
      Nota(
        tipo: NotaTipo.cotizacion,
        fecha: '2026-09-02T10:00:00.000',
        idNotaRelacionada: idLista,
        proveedor: 'Dental Sur',
        items: const [
          NotaItem(nombre: 'Resina', cantidad: 3, precioUnitario: 10),
          NotaItem(nombre: 'Lima', cantidad: 2, precioUnitario: 5.5),
        ],
      ),
    );

    final cot = await repo.getNotaById(idCot);

    expect(cot!.totalCotizacion, closeTo(41.0, 0.0001));
  });

  test('borrar una lista de materiales borra sus cotizaciones', () async {
    final idLista = await repo.insertNota(lista());
    final idCot = await repo.insertNota(
      Nota(
        tipo: NotaTipo.cotizacion,
        fecha: '2026-09-02T10:00:00.000',
        idNotaRelacionada: idLista,
        proveedor: 'Dental Sur',
      ),
    );
    final idOtra = await repo.insertNota(
      Nota(tipo: NotaTipo.general, contenido: 'x', fecha: '2026-09-03T10:00:00'),
    );

    await repo.deleteNota(idLista);

    expect(await repo.getNotaById(idCot), isNull);
    expect(await repo.getNotaById(idOtra), isNotNull);
  });

  test('convertido se guarda y se lee como booleano', () async {
    final id = await repo.insertNota(
      const Nota(
        tipo: NotaTipo.prepaciente,
        fecha: '2026-09-01T10:00:00.000',
        nombreContacto: 'Luis',
        telefono: '5512345678',
        convertido: true,
      ),
    );

    final leida = await repo.getNotaById(id);

    expect(leida!.convertido, isTrue);
    expect(leida.nombreContacto, 'Luis');
  });

  test('getAllNotas ordena de la más reciente a la más antigua', () async {
    await repo.insertNota(lista(fecha: '2026-09-01T10:00:00.000'));
    await repo.insertNota(lista(fecha: '2026-09-03T10:00:00.000'));
    await repo.insertNota(lista(fecha: '2026-09-02T10:00:00.000'));

    final fechas = (await repo.getAllNotas()).map((n) => n.fecha).toList();

    expect(fechas, [
      '2026-09-03T10:00:00.000',
      '2026-09-02T10:00:00.000',
      '2026-09-01T10:00:00.000',
    ]);
  });

  test('updateNota modifica el contenido', () async {
    final id = await repo.insertNota(
      const Nota(
        tipo: NotaTipo.general,
        contenido: 'antes',
        fecha: '2026-09-01T10:00:00.000',
      ),
    );
    final nota = (await repo.getNotaById(id))!;

    await repo.updateNota(nota.copyWith(contenido: 'después'));

    expect((await repo.getNotaById(id))!.contenido, 'después');
  });
}
```

- [ ] **Step 2: Ejecutar**

Run: `flutter test --no-pub test/features/notas/notas_repository_test.dart`
Expected: PASS (6 tests).

- [ ] **Step 3: Commit**

```bash
dart format test/features/notas/notas_repository_test.dart
git add test/features/notas/notas_repository_test.dart
git commit -m "test: agrega pruebas del repositorio de notas"
```

---

### Task 5: Tests de pacientes y de clínicas

**Files:**
- Create: `test/helpers/fakes.dart`
- Test: `test/features/pacientes/patient_repository_test.dart`
- Test: `test/features/clinicas_metas/clinicas_repository_test.dart`

**Interfaces:**
- Consumes: `TestDb`, `initSqfliteFfi` (Tarea 1), `seedBase` (Tarea 3).
- Produces: `FakeImageService` con `deleted` (`List<String>`) y `moved` (`List<(String, String)>`).

- [ ] **Step 1: Escribir el fake de ImageService**

Crear `test/helpers/fakes.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/services/image_service.dart';

/// Reemplaza al `ImageService` real (que necesita `path_provider`) y registra
/// las operaciones de disco que el repositorio de pacientes pide.
class FakeImageService extends Fake implements ImageService {
  final List<String> deleted = [];
  final List<(String, String)> moved = [];

  @override
  Future<void> deletePatientImages(String subDirectory) async =>
      deleted.add(subDirectory);

  @override
  Future<void> movePatientImages(String oldSub, String newSub) async =>
      moved.add((oldSub, newSub));
}
```

- [ ] **Step 2: Escribir los tests de pacientes**

Crear `test/features/pacientes/patient_repository_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/pacientes/data/repositories/patient_repository.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';

import '../../helpers/fakes.dart';
import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late FakeImageService images;
  late PatientRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    images = FakeImageService();
    repo = PatientRepository(dbHelper: helper, imageService: images);
    await seedBase(helper); // incluye al paciente EXP-001
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  Future<void> addTratamiento(String idExpediente) async {
    final db = await helper.database;
    await db.insert('tratamientos', {
      'id_clinica': 1,
      'id_expediente': idExpediente,
      'nombre_tratamiento': 'Limpieza',
      'fecha_creacion': '2026-01-01T10:00:00',
      'estado': 'pendiente',
    });
  }

  Future<void> addOdontograma(String idExpediente) async {
    final db = await helper.database;
    await db.insert('odontogramas', {'id_expediente': idExpediente});
  }

  group('deletePatient', () {
    test('sin historial borra al paciente y sus imágenes', () async {
      await repo.deletePatient('EXP-001');

      final db = await helper.database;
      expect(await db.query('pacientes'), isEmpty);
      expect(await repo.getPatientById('EXP-001'), isNull);
      expect(images.deleted, ['EXP-001']);
    });

    test('con historial hace soft delete y conserva los tratamientos', () async {
      await addTratamiento('EXP-001');
      await addOdontograma('EXP-001');

      await repo.deletePatient('EXP-001');

      final db = await helper.database;
      final fila = (await db.query('pacientes')).single;
      expect(fila['deleted_at'], isNotNull);
      expect(await db.query('tratamientos'), hasLength(1));
      expect(await db.query('odontogramas'), isEmpty);
      expect(images.deleted, isEmpty);
    });

    test('un paciente archivado no aparece ni se recupera por id', () async {
      await addTratamiento('EXP-001');

      await repo.deletePatient('EXP-001');

      expect(await repo.getAllPatients(), isEmpty);
      expect(await repo.getPatientById('EXP-001'), isNull);
    });
  });

  group('updatePatientId', () {
    Patient conId(Patient base, String id) => base.copyWith(idExpediente: id);

    test('mueve tratamientos y odontograma al nuevo expediente', () async {
      await addTratamiento('EXP-001');
      await addOdontograma('EXP-001');
      final actual = (await repo.getPatientById('EXP-001'))!;

      await repo.updatePatientId('EXP-001', conId(actual, 'EXP-777'));

      final db = await helper.database;
      expect(await repo.getPatientById('EXP-001'), isNull);
      expect(await repo.getPatientById('EXP-777'), isNotNull);
      expect(
        (await db.query('tratamientos')).single['id_expediente'],
        'EXP-777',
      );
      expect(
        (await db.query('odontogramas')).single['id_expediente'],
        'EXP-777',
      );
      expect(images.moved, [('EXP-001', 'EXP-777')]);
    });

    test('rechaza un expediente que ya existe y no cambia nada', () async {
      final db = await helper.database;
      await db.insert('pacientes', {
        'id_expediente': 'EXP-002',
        'nombre': 'Luis',
        'primer_apellido': 'Pérez',
        'edad': 40,
        'sexo': 'M',
      });
      await addTratamiento('EXP-001');
      final actual = (await repo.getPatientById('EXP-001'))!;

      await expectLater(
        repo.updatePatientId('EXP-001', conId(actual, 'EXP-002')),
        throwsException,
      );

      expect(await repo.getPatientById('EXP-001'), isNotNull);
      expect(
        (await db.query('tratamientos')).single['id_expediente'],
        'EXP-001',
      );
      expect(images.moved, isEmpty);
    });
  });

  test('getAllPatients no incluye archivados', () async {
    final db = await helper.database;
    await db.insert('pacientes', {
      'id_expediente': 'EXP-002',
      'nombre': 'Luis',
      'primer_apellido': 'Pérez',
      'edad': 40,
      'sexo': 'M',
      'deleted_at': '2026-02-01T10:00:00',
    });

    final ids = (await repo.getAllPatients()).map((p) => p.idExpediente);

    expect(ids, ['EXP-001']);
  });
}
```

- [ ] **Step 3: Escribir los tests de clínicas**

Crear `test/features/clinicas_metas/clinicas_repository_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/clinicas_metas/data/repositories/clinicas_repository.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late ClinicasRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = ClinicasRepository(dbHelper: helper);
    await seedBase(helper); // periodo 1 con la clínica "Endodoncia I"
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  test('la misma clínica puede existir en otro periodo', () async {
    final idPeriodo = await repo.insertPeriodo(
      const Periodo(nombrePeriodo: '2026-2'),
    );

    await repo.insertClinica(
      Clinica(idPeriodo: idPeriodo, nombreClinica: 'Endodoncia I', color: '#000'),
    );

    expect(await repo.getClinicasByPeriodo(idPeriodo), hasLength(1));
    expect(await repo.getClinicasByPeriodo(1), hasLength(1));
  });

  test('no se repite el nombre de clínica dentro de un periodo', () async {
    await expectLater(
      repo.insertClinica(
        const Clinica(idPeriodo: 1, nombreClinica: 'Endodoncia I', color: '#000'),
      ),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('borrar un periodo borra clínicas, objetivos y tratamientos', () async {
    final db = await helper.database;
    await db.insert('tratamientos', {
      'id_clinica': 1,
      'id_expediente': 'EXP-001',
      'id_objetivo': 1,
      'nombre_tratamiento': 'Limpieza',
      'fecha_creacion': '2026-01-01T10:00:00',
      'estado': 'pendiente',
    });

    await repo.deletePeriodo(1);

    expect(await db.query('clinicas'), isEmpty);
    expect(await db.query('objetivos'), isEmpty);
    expect(await db.query('tratamientos'), isEmpty);
    // Los pacientes no dependen del periodo.
    expect(await db.query('pacientes'), hasLength(1));
  });
}
```

- [ ] **Step 4: Ejecutar**

Run: `flutter test --no-pub test/features/pacientes test/features/clinicas_metas`
Expected: PASS (7 + 3 tests). Si el test de "rechaza un expediente que ya existe" falla porque el repositorio sí cambia datos, es un hallazgo real: reportar.

- [ ] **Step 5: Commit**

```bash
dart format test/helpers/fakes.dart test/features/pacientes/patient_repository_test.dart test/features/clinicas_metas/clinicas_repository_test.dart
git add test/helpers/fakes.dart test/features/pacientes test/features/clinicas_metas
git commit -m "test: agrega pruebas de pacientes (soft delete, cambio de expediente) y clínicas"
```

---

### Task 6: Tests del repositorio de odontograma

**Files:**
- Test: `test/features/odontograma/odontograma_repository_test.dart`

**Interfaces:**
- Consumes: `TestDb`, `initSqfliteFfi` (Tarea 1), `seedBase` (Tarea 3).

- [ ] **Step 1: Escribir los tests**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/odontograma/data/odontograma_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late OdontogramaRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = OdontogramaRepository(helper);
    await seedBase(helper); // paciente EXP-001
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  test('la primera lectura crea el odontograma con las 52 piezas ISO', () async {
    final piezas = await repo.getOdontograma('EXP-001');

    expect(piezas, hasLength(52));
    expect(piezas.map((p) => p.iso), contains(36));
    expect(piezas.map((p) => p.iso), contains(85));
    // Ordenadas por número de pieza.
    final isos = piezas.map((p) => p.iso).toList();
    expect(isos, [...isos]..sort());
    expect(piezas.every((p) => p.estadoGeneral == 'Sano'), isTrue);
  });

  test('leer dos veces no duplica odontograma ni piezas', () async {
    await repo.getOdontograma('EXP-001');
    final piezas = await repo.getOdontograma('EXP-001');

    final db = await helper.database;
    expect(piezas, hasLength(52));
    expect(await db.query('odontogramas'), hasLength(1));
    expect(await db.query('piezas_dentales'), hasLength(52));
  });

  test('updatePieza persiste estado general, superficie y sellador', () async {
    final piezas = await repo.getOdontograma('EXP-001');
    final original = piezas.firstWhere((p) => p.iso == 36);

    await repo.updatePieza(
      original.copyWith(
        estadoGeneral: 'ProtesisFija',
        estadoOclusal: 'Caries',
        tieneSellador: true,
      ),
    );

    final releida = (await repo.getOdontograma(
      'EXP-001',
    )).firstWhere((p) => p.iso == 36);
    expect(releida.estadoGeneral, 'ProtesisFija');
    expect(releida.estadoOclusal, 'Caries');
    expect(releida.estadoMesial, 'Sano');
    expect(releida.tieneSellador, isTrue);
  });

  test('solo puede haber un odontograma por paciente', () async {
    await repo.getOdontograma('EXP-001');
    final db = await helper.database;

    await expectLater(
      db.insert('odontogramas', {'id_expediente': 'EXP-001'}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('borrar al paciente borra su odontograma y sus piezas', () async {
    await repo.getOdontograma('EXP-001');
    final db = await helper.database;

    await db.delete(
      'pacientes',
      where: 'id_expediente = ?',
      whereArgs: ['EXP-001'],
    );

    expect(await db.query('odontogramas'), isEmpty);
    expect(await db.query('piezas_dentales'), isEmpty);
  });
}
```

- [ ] **Step 2: Ejecutar**

Run: `flutter test --no-pub test/features/odontograma/odontograma_repository_test.dart`
Expected: PASS (5 tests).

- [ ] **Step 3: Commit**

```bash
dart format test/features/odontograma/odontograma_repository_test.dart
git add test/features/odontograma/odontograma_repository_test.dart
git commit -m "test: agrega pruebas del repositorio de odontograma"
```

---

### Task 7: CI bloqueante

**Files:**
- Modify: `.github/workflows/<archivo del workflow "Flutter CI">.yml` (paso `Run tests`)

- [ ] **Step 1: Verificar la suite completa y el análisis**

Run: `flutter analyze --no-fatal-infos && flutter test --no-pub`
Expected: sin errores/warnings nuevos y todos los tests en verde (73 previos + los nuevos).

- [ ] **Step 2: Localizar el workflow**

Run: `ls /home/the_julian_alva/Documentos/Projects/project-mmh/.github/workflows/`
Anotar el nombre del archivo que contiene `name: Flutter CI`.

- [ ] **Step 3: Quitar `continue-on-error` y asegurar SQLite**

En ese archivo, reemplazar:

```yaml
      - name: 🧪 Run tests
        run: flutter test --no-pub
        continue-on-error: true
```

por:

```yaml
      - name: 🗄️ Install SQLite (tests de base de datos)
        run: sudo apt-get update && sudo apt-get install -y libsqlite3-dev

      - name: 🧪 Run tests
        run: flutter test --no-pub
```

- [ ] **Step 4: Validar el YAML**

Run: `python3 -c "import yaml,sys; yaml.safe_load(open(sys.argv[1]))" /home/the_julian_alva/Documentos/Projects/project-mmh/.github/workflows/<archivo>.yml && echo OK`
Expected: `OK`

- [ ] **Step 5: Commit**

```bash
cd /home/the_julian_alva/Documentos/Projects/project-mmh
git add .github/workflows
git commit -m "ci: hace bloqueante el paso de tests e instala SQLite en el runner"
```

- [ ] **Step 6: Verificación final**

Run: `cd code/project_mmh && flutter analyze --no-fatal-infos && flutter test --no-pub`
Expected: todo verde. Luego `git status --short` solo debe mostrar los archivos ajenos (`.agents/`, `docs/release-notes-1.2.1.md`).

---

## Self-Review

**Cobertura del spec**
- §1 Punto de inyección (`forTesting`, `close`, dependencia): Tarea 1.
- §2.1 Migraciones (v1/v2/v3→v4, equivalencia, downgrade, FKs): Tareas 1 (downgrade, FKs) y 2.
- §2.2 Agenda: Tarea 3. §2.3 Notas: Tarea 4. §2.4 Pacientes y clínicas: Tarea 5. §2.5 Odontograma: Tarea 6.
- §3 CI (quitar `continue-on-error`, libsqlite3, suite verde primero): Tarea 7 y línea base en Global Constraints.
- Ajustes descubiertos al leer el código (equivalencia estructural, odontograma sin cambios, puentes): Tarea 0.

**Consistencia de tipos:** `TestDb.create()/helper()/dispose()`, `initSqfliteFfi`, `tableNames`, `describeSchema`, `seedBase`, `createLegacyDb`, `FakeImageService.deleted/moved` se definen en las tareas 1-5 y se usan con los mismos nombres en las siguientes.

**Riesgos conocidos al ejecutar:** la prueba de equivalencia de esquemas (Tarea 2) puede revelar una divergencia real; el paso 3 de esa tarea dice cómo tratarla.
