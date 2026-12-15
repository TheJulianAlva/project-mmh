# Respaldo y restauración local cifrados

Fecha: 2026-12-14
Estado: propuesto (pendiente de revisión)
Spec 2 de 5 del plan de calidad y seguridad de datos. El spec 1 (red de
seguridad) ya está en `main` (PR #7) y deja los helpers de test que este spec
reutiliza (`test/helpers/`, `DatabaseHelper.forTesting`).

## Contexto y objetivos

Klinik guarda todo en el teléfono (SQLite + imágenes en `patient_images/`),
sin cuenta ni nube. Hoy, perder o cambiar de teléfono significa perder los
expedientes. Este spec agrega un respaldo manual, cifrado y portable, y su
restauración. Es la **Capa 1**; una Capa 2 posterior (spec 6) subirá este mismo
archivo cifrado a la nube propia de Klinik para el traspaso entre dispositivos
(uso alterno, no simultáneo).

Objetivos:

- Exportar un archivo único que el usuario pueda guardar fuera del teléfono.
- Que el archivo sea ilegible sin la contraseña o la clave de recuperación
  (son datos de salud de terceros).
- Restaurar en el mismo teléfono o en otro, sin dejar un estado a medias si
  algo falla.

## Decisiones tomadas

| Tema | Decisión |
|---|---|
| Destino | Archivo manual vía hoja de compartir del sistema |
| Alcance de la restauración | Todo o nada: reemplaza los datos del teléfono (sin fusión) |
| Cifrado | Contraseña de respaldo + clave de recuperación asimétrica (X25519) |
| Clave de recuperación | Una por instalación, se muestra una vez; se puede regenerar |
| Recordatorio | Aviso dentro de la app; sin notificaciones nuevas |
| Ubicación en la UI | Pantalla propia "Datos y respaldo" en Ajustes |
| Contenido | Opción "Incluir imágenes" al crear (respaldo ligero o completo) |

## Fuera de alcance

- Nube y cuentas (spec 6).
- Restauración parcial o por fusión de datos.
- Respaldos programados automáticos.
- Integración directa con la API de Drive u otra nube.

## Diseño

### 1. Formato y criptografía

Paquete `cryptography` (Dart puro): Argon2id, AES-256-GCM y X25519.

- Archivo `Klinik-respaldo-AAAA-MM-DD.klk`: encabezado en claro (marca,
  versión del formato, parámetros de Argon2id y salt) y cuerpo cifrado.
- **Clave de datos (DEK)**: aleatoria por respaldo. Se guarda envuelta de dos
  maneras:
  - con una clave derivada de la contraseña (Argon2id);
  - sellada con la clave pública X25519 de recuperación (clave efímera +
    HKDF + AES-GCM).
- **Clave de recuperación**: semilla aleatoria de 160 bits mostrada como
  8 grupos de 4 caracteres (base32). De ella se deriva el par X25519. La app
  guarda **solo la clave pública**, que se incluye en cada respaldo; la semilla
  nunca se almacena. Tras restaurar en otro teléfono, la misma clave sigue
  sirviendo.
- **Cuerpo**: un contenedor propio de entradas (nombre, tamaño, datos; no es
  un `.zip`) cifrado por bloques de 1 MiB (AES-GCM, nonce derivado de un
  contador). El último bloque va marcado para detectar archivos truncados.
  Se arma en un archivo temporal en disco, no en memoria. Se descartó `.zip`
  porque no se pudo verificar la API del paquete `archive` y un contenedor
  propio da control total del flujo.
- Argon2id con parámetros moderados (referencia: ~19 MiB, 2 iteraciones)
  ejecutado en un isolate. Se mide en un teléfono real al hacer el plan.
- No se confirmó en la documentación que `cryptography` cifre por flujo
  archivos grandes; por eso el formato de bloques es propio y se prueba.

### 2. Contenido y creación

Contenido del contenedor:

- `manifest.json`: versión de la app, versión de la base, fecha, conteos y
  `incluyeImagenes` (true/false).
- Copia de la base: se cierra la conexión un instante, se copia el archivo y
  se reabre. No se usa `VACUUM INTO` porque requiere SQLite 3.27 y la app
  tiene como mínimo Android 7 (minSdk 24, el valor por defecto de Flutter; el
  21 de `pubspec.yaml` solo afecta al generador de iconos), y no se verificó que
  su SQLite del sistema llegue a esa versión.
- La carpeta `patient_images/` **solo si** se eligió "Incluir imágenes".
- Preferencias: tema, último periodo visto y ajustes de recordatorios.

**Respaldo ligero vs. completo.** Casi todo el peso son fotos y radiografías; la
base sola pesa poco. Al crear el respaldo hay un interruptor "Incluir
imágenes", con el texto de lo que contiene cada modo. Así se puede mandar
seguido un respaldo ligero por correo o chat, y de vez en cuando uno completo.
(Los tamaños reales se miden al implementar; los límites de correo mencionados
en la conversación, ~25 MB, son aproximados y no se verificaron.)

Flujo de creación:

1. Contraseña (mínimo 8 caracteres, con confirmación) e interruptor de
   imágenes.
2. Si es el primer respaldo: se muestra la clave de recuperación (copiar y
   compartir) y se pide reescribir sus últimos 4 caracteres para continuar.
3. Se crea el archivo, se muestra el mensaje y se abre la hoja de compartir
   (`share_plus`). El archivo queda en la carpeta temporal y se borra al
   crear el siguiente: no se borra al compartir porque la hoja puede devolver
   el control antes de que el destino termine de leer el archivo.
4. Mensaje al terminar: "Este respaldo solo te sirve si lo guardas fuera del
   teléfono. Envíalo a Drive, a tu correo o a un chat contigo mismo."

### 3. Restauración (todo o nada)

1. Elegir archivo, pedir contraseña **o** clave de recuperación, descifrar a un
   temporal y validar el manifest.
2. Rechazar si el respaldo viene de una base más nueva que la de esta app, con
   un mensaje de "actualiza Klinik".
3. Confirmación fuerte: "Esto reemplaza todos los datos de este teléfono".
   Si el respaldo es ligero, el texto lo dice y aclara que las imágenes que ya
   están en el teléfono no se borran.
4. Copia de seguridad automática de lo actual en la carpeta privada de la app.
5. Cerrar la base, reemplazar la base (y las imágenes si el respaldo las
   incluye), reabrir aplicando migraciones si el respaldo es de una versión
   menor, refrescar los providers de Riverpod y reprogramar las notificaciones
   de citas.
6. Si cualquier paso falla, se vuelve a lo anterior sin estado intermedio.

**Respaldo ligero y archivos de imagen ausentes.** Restaurar un respaldo ligero
**no** toca `patient_images/`: las fotos presentes se conservan. Los pacientes
cuyas rutas apunten a archivos que no existen en el teléfono deben mostrarse con
un marcador de posición, sin errores. Verificar en la implementación que las
pantallas que cargan imágenes de paciente (p. ej. el avatar del detalle)
toleran archivos faltantes; si no, corregirlo como parte de este spec.

### 4. Pantalla y aviso

Pantalla "Datos y respaldo" (nueva fila en Ajustes):

- **Estado:** fecha del último respaldo creado.
- **Crear respaldo**.
- **Restaurar desde archivo**, con la advertencia de que reemplaza los datos.
- **Clave de recuperación:** fecha de configuración y "Generar una nueva" (la
  nueva solo aplica a respaldos futuros; los viejos siguen necesitando la
  anterior).

Aviso dentro de la app: tarjeta descartable en Inicio cuando pasaron más de 14
días desde el último respaldo o no hay ninguno. "Último respaldo" significa
cuándo se **creó** el archivo: la hoja de compartir no confirma que llegó a un
destino, y la app no lo afirma.

### 5. Estructura y pruebas

Un servicio sin dependencia de Flutter, dividido en piezas pequeñas:

- formato y cifrado (cabecera, envoltura de claves, bloques);
- empaquetado (contenedor, manifest, copia de la base);
- restauración (validación, reemplazo, reversión).

La pantalla solo consume el servicio. Pruebas, reutilizando los helpers del
spec 1:

- ida y vuelta con contraseña y con clave de recuperación;
- contraseña incorrecta, archivo truncado y archivo alterado;
- respaldo de versión futura rechazado;
- restauración que falla a mitad y revierte;
- respaldo de una base migrada desde v1;
- respaldo ligero: restaurar conserva las imágenes locales;
- generar una clave nueva: el respaldo viejo se abre con la clave anterior.

## Decisiones tomadas al planear

- **"Guardar en…" descartado en este spec.** `FilePicker.saveFile` carga el
  archivo completo en memoria y en Android puede cerrar la app por falta de
  memoria con respaldos grandes. Se mantiene solo la hoja de compartir, que
  trabaja por ruta de archivo.
- **Restaurar** usa `file_picker` (`pickFiles`) con `FileType.any`, porque la
  extensión `.klk` no tiene tipo MIME registrado.

## Riesgos

- **Olvido de contraseña y clave:** el respaldo es irrecuperable. La pantalla de
  la clave debe dejarlo claro.
- **Rendimiento de Argon2id** en teléfonos modestos: se mide y se ajusta.
- **Restauración sobre datos existentes:** mitigada con la confirmación fuerte y
  la copia automática previa.

## Criterios de éxito

- Un respaldo creado en un teléfono se restaura en otro (o en el mismo) con
  todos los datos, por contraseña y por clave de recuperación.
- Ningún respaldo se abre con una clave o contraseña incorrecta.
- Una restauración fallida deja los datos como estaban.
- Las pruebas de la sección 5 pasan en CI.
