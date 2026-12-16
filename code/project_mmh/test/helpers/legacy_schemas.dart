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

/// v4: v3 más la tabla `notas`.
const schemaV4 = <String>[
  ...schemaV3,
  '''
  CREATE TABLE notas (
    id_nota INTEGER PRIMARY KEY AUTOINCREMENT,
    tipo TEXT NOT NULL CHECK(tipo IN ('general', 'prepaciente', 'lista_materiales', 'cotizacion')),
    contenido TEXT,
    fecha TEXT NOT NULL,
    id_paciente TEXT,
    id_clinica INTEGER,
    id_nota_relacionada INTEGER,
    items_json TEXT,
    proveedor TEXT,
    origen TEXT NOT NULL DEFAULT 'manual' CHECK(origen IN ('manual', 'imagen', 'pdf')),
    nombre_contacto TEXT,
    telefono TEXT,
    tratamiento_probable TEXT,
    convertido INTEGER NOT NULL DEFAULT 0 CHECK(convertido IN (0, 1)),
    id_paciente_convertido TEXT,
    FOREIGN KEY (id_paciente) REFERENCES pacientes (id_expediente) ON DELETE SET NULL,
    FOREIGN KEY (id_clinica) REFERENCES clinicas (id_clinica) ON DELETE SET NULL,
    FOREIGN KEY (id_nota_relacionada) REFERENCES notas (id_nota) ON DELETE CASCADE,
    FOREIGN KEY (id_paciente_convertido) REFERENCES pacientes (id_expediente) ON DELETE SET NULL
  )''',
  'CREATE INDEX idx_notas_tipo ON notas (tipo)',
  'CREATE INDEX idx_notas_relacionada ON notas (id_nota_relacionada)',
  'CREATE INDEX idx_notas_paciente ON notas (id_paciente)',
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
