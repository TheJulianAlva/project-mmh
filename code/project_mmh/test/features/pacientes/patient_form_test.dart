import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/domain/patient_prefill.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import 'package:project_mmh/features/pacientes/presentation/screens/patient_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notas_repository.dart';
import '../../helpers/fake_patient_repository.dart';
import '../../helpers/fakes.dart';

// Pruebas de la pantalla de paciente. Nacieron como caracterización de las
// pantallas separadas de crear y editar y siguen valiendo para la unificada.
// Un solo lugar decide qué pantalla se monta:
PatientPrefill? _prefill;
Widget _screen(String? editingId) =>
    PatientScreen(patientId: editingId, prefill: _prefill);

Patient _ana({List<String> imagenes = const []}) => Patient(
  idExpediente: 'EXP-001',
  nombre: 'Ana',
  primerApellido: 'López',
  segundoApellido: 'Ruiz',
  edad: 30,
  sexo: 'Femenino',
  telefono: '5512345678',
  padecimientoRelevante: 'Diabetes',
  informacionAdicional: 'Alergia a penicilina',
  imagenesPaths: imagenes,
);

late FakePatientRepository repo;
late FakeNotasRepository notasRepo;
late FakeImageService images;
late File pngFile;

Future<void> _pump(
  WidgetTester tester, {
  String? editingId,
  bool primeList = true,
}) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        // Como la lista de pacientes de la app real, mantiene cargada la lista
        // que el formulario consulta para detectar expedientes repetidos.
        builder:
            (context, _) => Consumer(
              builder: (context, ref, _) {
                if (primeList) ref.watch(patientsProvider);
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => context.push('/form'),
                      child: const Text('abrir'),
                    ),
                  ),
                );
              },
            ),
      ),
      GoRoute(path: '/form', builder: (_, __) => _screen(editingId)),
      GoRoute(
        path: '/pacientes',
        builder: (_, __) => const Scaffold(body: Text('lista de pacientes')),
      ),
      GoRoute(
        path: '/pacientes/:id',
        builder:
            (_, s) => Scaffold(body: Text('detalle ${s.pathParameters['id']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        patientRepositoryProvider.overrideWithValue(repo),
        notasRepositoryProvider.overrideWithValue(notasRepo),
        imageServiceProvider.overrideWithValue(images),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

Finder _field(String name) =>
    find.byWidgetPredicate((w) => w is FormBuilderTextField && w.name == name);

Future<void> _type(WidgetTester tester, String name, String text) async {
  await tester.enterText(_field(name), text);
  await tester.pump();
}

Future<void> _chooseSexo(WidgetTester tester, String value) async {
  await tester.ensureVisible(find.text('Sexo *'));
  await tester.tap(find.text('Sexo *'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
}

Future<void> _fillRequired(
  WidgetTester tester, {
  String id = 'EXP-009',
  String edad = '41',
  bool phone = true,
}) async {
  await _type(tester, 'id_expediente', id);
  await _type(tester, 'nombre', 'Luis');
  await _type(tester, 'primer_apellido', 'Pérez');
  await _type(tester, 'edad', edad);
  if (phone) await _type(tester, 'telefono', '5511223344');
  await _chooseSexo(tester, 'Masculino');
}

Future<void> _tapSave(WidgetTester tester) async {
  final guardar = find.text('Guardar');
  await tester.tap(
    guardar.evaluate().isNotEmpty ? guardar : find.text('Hecho'),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _prefill = null;
    notasRepo = FakeNotasRepository();
    repo = FakePatientRepository([_ana()]);
    images = FakeImageService();
    pngFile = File('${Directory.systemTemp.path}/klinik_test_pixel.png')
      ..writeAsBytesSync(
        // PNG de 1x1 píxel.
        const [
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, //
          0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01,
          0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F,
          0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
          0x54, 0x78, 0x9C, 0x63, 0xF8, 0xFF, 0xFF, 0x3F, 0x00, 0x05,
          0xFE, 0x02, 0xFE, 0xA7, 0x35, 0x81, 0x84, 0x00, 0x00, 0x00,
          0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
        ],
      );
  });

  group('crear', () {
    testWidgets('campos obligatorios vacíos no guardan y muestran Requerido', (
      tester,
    ) async {
      await _pump(tester);

      await _tapSave(tester);

      expect(find.text('Requerido'), findsWidgets);
      expect(repo.insertCount, 0);
    });

    testWidgets('una edad fuera de rango se rechaza', (tester) async {
      await _pump(tester);

      await _fillRequired(tester, edad: '121');
      await _tapSave(tester);

      expect(find.text('Edad no válida'), findsOneWidget);
      expect(repo.insertCount, 0);
    });

    testWidgets('el teléfono no admite más de 10 dígitos', (tester) async {
      await _pump(tester);

      await _fillRequired(tester);
      await _type(tester, 'telefono', '123456789012');
      await _tapSave(tester);

      expect(repo.stored.last.telefono!.length, lessThanOrEqualTo(10));
    });

    testWidgets('guarda un paciente completo y regresa', (tester) async {
      await _pump(tester);

      await _fillRequired(tester);
      await _type(tester, 'segundo_apellido', 'Gómez');
      await _type(tester, 'padecimiento_relevante', 'Hipertensión');
      await _type(tester, 'informacion_adicional', 'Fuma');
      await _tapSave(tester);

      final p = repo.stored.last;
      expect(repo.insertCount, 1);
      expect(p.idExpediente, 'EXP-009');
      expect(p.nombre, 'Luis');
      expect(p.primerApellido, 'Pérez');
      expect(p.segundoApellido, 'Gómez');
      expect(p.edad, 41);
      expect(p.sexo, 'Masculino');
      expect(p.padecimientoRelevante, 'Hipertensión');
      expect(p.informacionAdicional, 'Fuma');
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('un expediente que ya existe se rechaza', (tester) async {
      await _pump(tester);

      await _fillRequired(tester, id: 'EXP-001');
      await _tapSave(tester);

      expect(find.textContaining('ya existe'), findsOneWidget);
      expect(repo.insertCount, 0);
    });

    testWidgets('si falla guardar se borran las imágenes ya copiadas', (
      tester,
    ) async {
      images.pickResult = XFile(pngFile.path);
      repo.failNext = StateError('boom');
      await _pump(tester);

      await tester.tap(find.text('Galería'));
      await tester.pumpAndSettle();
      await _fillRequired(tester);
      await _tapSave(tester);

      expect(images.saved, hasLength(1));
      expect(images.deletedImages, [
        'patient_images/EXP-009/${images.saved.single.$1}',
      ]);
      expect(repo.stored, hasLength(1), reason: 'no se creó el paciente');
      expect(
        find.text('abrir'),
        findsNothing,
        reason: 'sigue en el formulario',
      );
    });
  });

  group('editar', () {
    testWidgets('precarga todos los campos', (tester) async {
      await _pump(tester, editingId: 'EXP-001');

      expect(find.text('EXP-001'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('López'), findsOneWidget);
      expect(find.text('Ruiz'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      expect(find.text('Femenino'), findsOneWidget);
      expect(find.text('5512345678'), findsOneWidget);
      expect(find.text('Diabetes'), findsOneWidget);
      expect(find.text('Alergia a penicilina'), findsOneWidget);
    });

    testWidgets('conservar su propio expediente no cuenta como duplicado', (
      tester,
    ) async {
      await _pump(tester, editingId: 'EXP-001');

      await _tapSave(tester);

      expect(find.textContaining('ya existe'), findsNothing);
      expect(repo.updateCount, 1);
    });

    testWidgets('cambiar datos actualiza sin cambiar de expediente y regresa', (
      tester,
    ) async {
      await _pump(tester, editingId: 'EXP-001');

      await _type(tester, 'nombre', 'Ana María');
      await _tapSave(tester);

      expect(repo.stored.single.nombre, 'Ana María');
      expect(repo.updateIdCalls, isEmpty);
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets(
      'cambiar el expediente llama updatePatientId y navega al paciente nuevo',
      (tester) async {
        await _pump(tester, editingId: 'EXP-001');

        await _type(tester, 'id_expediente', 'EXP-002');
        await _tapSave(tester);

        expect(repo.updateIdCalls, [('EXP-001', 'EXP-002')]);
        expect(find.text('detalle EXP-002'), findsOneWidget);
      },
    );

    testWidgets('un expediente de otro paciente se rechaza', (tester) async {
      repo.stored.add(_ana().copyWith(idExpediente: 'EXP-002'));
      await _pump(tester, editingId: 'EXP-001');

      await _type(tester, 'id_expediente', 'EXP-002');
      await _tapSave(tester);

      expect(find.textContaining('ya existe'), findsOneWidget);
      expect(repo.updateIdCalls, isEmpty);
    });

    testWidgets('quitar una imagen la borra del disco al guardar, no antes', (
      tester,
    ) async {
      repo = FakePatientRepository([
        _ana(imagenes: ['patient_images/EXP-001/a.jpg']),
      ]);
      await _pump(tester, editingId: 'EXP-001');

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(images.deletedImages, isEmpty);

      await _tapSave(tester);

      expect(images.deletedImages, ['patient_images/EXP-001/a.jpg']);
      expect(repo.stored.single.imagenesPaths, isEmpty);
    });

    testWidgets('eliminar pide confirmación y borra al paciente', (
      tester,
    ) async {
      await _pump(tester, editingId: 'EXP-001');

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar Paciente?'), findsOneWidget);
      await tester.tap(find.text('Eliminar').last);
      await tester.pumpAndSettle();

      expect(repo.deleted, ['EXP-001']);
      expect(find.text('lista de pacientes'), findsOneWidget);
    });

    testWidgets('un id inexistente muestra "Paciente no encontrado."', (
      tester,
    ) async {
      await _pump(tester, editingId: 'NO-EXISTE');

      expect(find.text('Paciente no encontrado.'), findsOneWidget);
    });
  });

  group('pantalla unificada', () {
    testWidgets('un expediente de solo espacios se rechaza al crear', (
      tester,
    ) async {
      await _pump(tester);

      await _fillRequired(tester, id: '   ');
      await _tapSave(tester);

      expect(find.text('Requerido'), findsOneWidget);
      expect(repo.insertCount, 0);
    });

    testWidgets('nombre y primer apellido de solo espacios se rechazan', (
      tester,
    ) async {
      await _pump(tester);

      await _fillRequired(tester);
      await _type(tester, 'nombre', '  ');
      await _type(tester, 'primer_apellido', ' ');
      await _tapSave(tester);

      expect(find.text('Requerido'), findsNWidgets(2));
      expect(repo.insertCount, 0);
    });

    testWidgets('un expediente de solo espacios se rechaza al editar', (
      tester,
    ) async {
      await _pump(tester, editingId: 'EXP-001');

      await _type(tester, 'id_expediente', '   ');
      await _tapSave(tester);

      expect(find.text('Requerido'), findsOneWidget);
      expect(repo.updateCount, 0);
      expect(repo.updateIdCalls, isEmpty);
    });

    testWidgets('los espacios alrededor de los textos no se guardan', (
      tester,
    ) async {
      await _pump(tester);

      await _fillRequired(tester, id: '  EXP-009 ');
      await _type(tester, 'nombre', '  Luis ');
      await _tapSave(tester);

      expect(repo.stored.last.idExpediente, 'EXP-009');
      expect(repo.stored.last.nombre, 'Luis');
    });

    testWidgets('al editar, borrar el teléfono lo deja sin registrar', (
      tester,
    ) async {
      await _pump(tester, editingId: 'EXP-001');
      await _type(tester, 'telefono', '5512345678');
      await _type(tester, 'telefono', '');
      await _tapSave(tester);

      expect(repo.stored.first.telefono, isNull);
    });

    testWidgets('sin teléfono se puede guardar', (tester) async {
      await _pump(tester);

      await _fillRequired(tester, phone: false);
      await _tapSave(tester);

      expect(repo.insertCount, 1);
    });

    testWidgets('sin cambios, volver atrás no pregunta', (tester) async {
      await _pump(tester, editingId: 'EXP-001');

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Hay cambios sin guardar'), findsNothing);
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('con cambios, volver atrás pregunta y Salir descarta', (
      tester,
    ) async {
      await _pump(tester, editingId: 'EXP-001');

      await _type(tester, 'nombre', 'Otro');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Hay cambios sin guardar'), findsOneWidget);

      await tester.tap(find.text('Salir'));
      await tester.pumpAndSettle();

      expect(find.text('abrir'), findsOneWidget);
      expect(repo.updateCount, 0);
    });

    testWidgets('dos toques seguidos en Guardar guardan una sola vez', (
      tester,
    ) async {
      await _pump(tester);
      await _fillRequired(tester);

      await tester.tap(find.text('Guardar'));
      await tester.tap(find.byType(AppButton).first, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(repo.insertCount, 1);
    });

    testWidgets('al editar se puede agregar una foto; va con el expediente '
        'anterior', (tester) async {
      images.pickResult = XFile(pngFile.path);
      await _pump(tester, editingId: 'EXP-001');

      await tester.ensureVisible(find.text('Galería'));
      await tester.tap(find.text('Galería'));
      await tester.pumpAndSettle();
      await _tapSave(tester);

      expect(images.saved, [('klinik_test_pixel.png', 'EXP-001')]);
      expect(repo.stored.single.imagenesPaths, [
        'patient_images/EXP-001/klinik_test_pixel.png',
      ]);
    });

    testWidgets('si el paciente se recarga con la pantalla abierta no se '
        'pierde lo hecho', (tester) async {
      repo = FakePatientRepository([
        _ana(imagenes: ['patient_images/EXP-001/a.jpg']),
      ]);
      await _pump(tester, editingId: 'EXP-001');

      await _type(tester, 'nombre', 'Ana Lucía');
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      ProviderScope.containerOf(
        tester.element(find.byType(PatientScreen)),
      ).invalidate(patientByIdProvider('EXP-001'));
      await tester.pumpAndSettle();
      await _tapSave(tester);

      expect(repo.stored.single.nombre, 'Ana Lucía');
      expect(repo.stored.single.imagenesPaths, isEmpty);
    });

    testWidgets('un expediente repetido se rechaza aunque la lista no se '
        'hubiera cargado antes', (tester) async {
      repo.stored.add(_ana().copyWith(idExpediente: 'EXP-002'));
      await _pump(tester, editingId: 'EXP-001', primeList: false);

      await _type(tester, 'id_expediente', 'EXP-002');
      await tester.pumpAndSettle();
      await _tapSave(tester);

      expect(find.textContaining('ya existe'), findsOneWidget);
      expect(repo.updateIdCalls, isEmpty);
    });
  });

  group('desde un prepaciente', () {
    void seed() {
      notasRepo = FakeNotasRepository([
          const Nota(
            idNota: 3,
            tipo: NotaTipo.prepaciente,
            fecha: '2026-12-01T09:00:00',
            nombreContacto: 'María López',
            telefono: '5512345678',
          ),
        ])
        ..imagenes.add(
          const NotaImagen(
            idImagen: 1,
            idNota: 3,
            ruta: 'nota_images/3/a.png',
            fecha: '2026-12-01T10:00:00',
          ),
        );
      _prefill = PatientPrefill(
        nombre: 'María López',
        telefono: '5512345678',
        informacionAdicional: 'Tratamiento probable: Endodoncia',
        fotos: [XFile(pngFile.path, name: 'a.png')],
        idPrepaciente: 3,
      );
    }

    String valueOf(WidgetTester t, String name) =>
        t.widget<FormBuilderTextField>(_field(name)).initialValue ?? '';

    testWidgets('abre con los datos y las fotos del prepaciente', (
      tester,
    ) async {
      seed();
      await _pump(tester);

      expect(valueOf(tester, 'nombre'), 'María López');
      expect(valueOf(tester, 'telefono'), '5512345678');
      expect(
        valueOf(tester, 'informacion_adicional'),
        'Tratamiento probable: Endodoncia',
      );
      expect(valueOf(tester, 'id_expediente'), isEmpty);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('guardar crea el paciente con las fotos bajo su expediente', (
      tester,
    ) async {
      seed();
      await _pump(tester);

      await _fillRequired(tester);
      await _tapSave(tester);

      expect(repo.insertCount, 1);
      expect(images.saved, [('klinik_test_pixel.png', 'EXP-009')]);
      expect(repo.stored.last.imagenesPaths, [
        'patient_images/EXP-009/klinik_test_pixel.png',
      ]);
    });

    testWidgets('tras guardar el prepaciente queda convertido y sin fotos', (
      tester,
    ) async {
      seed();
      await _pump(tester);

      await _fillRequired(tester);
      await _tapSave(tester);

      final nota = notasRepo.stored.single;
      expect(nota.convertido, isTrue);
      expect(nota.idPacienteConvertido, 'EXP-009');
      expect(notasRepo.imagenes, isEmpty);
    });

    testWidgets('si guardar falla el prepaciente conserva fotos y no se '
        'marca', (tester) async {
      seed();
      await _pump(tester);
      repo.failNext = StateError('boom');

      await _fillRequired(tester);
      await _tapSave(tester);

      expect(notasRepo.stored.single.convertido, isFalse);
      expect(notasRepo.imagenes, hasLength(1));
    });

    testWidgets('sembrado una sola vez: no se resiembra al recargar', (
      tester,
    ) async {
      seed();
      await _pump(tester);
      await _type(tester, 'nombre', 'Cambiado');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PatientScreen)),
      );
      container.invalidate(patientsProvider);
      await tester.pumpAndSettle();

      expect(
        tester
                .widget<FormBuilderTextField>(_field('nombre'))
                .controller
                ?.text ??
            FormBuilder.of(
              tester.element(_field('nombre')),
            )?.instantValue['nombre'],
        'Cambiado',
      );
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('sin prefill el formulario nace vacío', (tester) async {
      await _pump(tester);
      expect(valueOf(tester, 'nombre'), isEmpty);
      expect(find.byType(Image), findsNothing);
    });
  });
}
