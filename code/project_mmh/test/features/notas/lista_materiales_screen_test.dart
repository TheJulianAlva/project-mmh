import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import 'package:project_mmh/features/notas/presentation/screens/comparador_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/cotizacion_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/lista_materiales_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notas_repository.dart';
import '../../helpers/fakes.dart';

const _pause = Duration(seconds: 2);

Nota _lista() => const Nota(
  idNota: 1,
  tipo: NotaTipo.listaMateriales,
  fecha: '2026-12-01T09:00:00',
  contenido: 'Material de endodoncia',
  items: [NotaItem(nombre: 'Limas', cantidad: 3, unidad: 'cajas')],
);

Nota _cotizacion(int idLista, String proveedor) => Nota(
  tipo: NotaTipo.cotizacion,
  fecha: '2026-12-02T09:00:00',
  proveedor: proveedor,
  idNotaRelacionada: idLista,
  items: const [NotaItem(nombre: 'Limas', cantidad: 3, precioUnitario: 10)],
);

Future<void> _name(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump();
}

Future<void> _addItem(
  WidgetTester tester,
  String nombre,
  String cantidad,
) async {
  await tester.ensureVisible(find.text('Agregar ítem'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Agregar ítem'));
  await tester.pumpAndSettle();
  final sheetFields = find.descendant(
    of: find.byType(BottomSheet),
    matching: find.byType(TextField),
  );
  await tester.enterText(sheetFields.at(0), nombre);
  await tester.enterText(sheetFields.at(1), cantidad);
  await tester.tap(
    find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Guardar'),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _settleSave(WidgetTester tester) async {
  await tester.pump(_pause);
  await tester.pumpAndSettle();
}

/// La lista con las rutas reales de cotización y comparador.
Future<void> _pumpRouted(
  WidgetTester tester,
  FakeNotasRepository repo, {
  int? listaId,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder:
            (context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => context.push('/lista'),
                  child: const Text('abrir'),
                ),
              ),
            ),
      ),
      GoRoute(
        path: '/lista',
        builder: (context, _) => ListaMaterialesScreen(listaId: listaId),
      ),
      GoRoute(
        path: '/notas/materiales/:id/cotizacion-nueva',
        builder:
            (context, state) => CotizacionScreen(
              listaId: int.parse(state.pathParameters['id']!),
            ),
      ),
      GoRoute(
        path: '/notas/materiales/:id/comparar',
        builder:
            (context, state) => ComparadorScreen(
              listaId: int.parse(state.pathParameters['id']!),
            ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        notasRepositoryProvider.overrideWithValue(repo),
        imageServiceProvider.overrideWithValue(FakeImageService()),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  group('espacios en blanco', () {
    testWidgets('un nombre de lista solo con espacios no crea nada', (
      tester,
    ) async {
      final repo = FakeNotasRepository();
      await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);
      await _name(tester, '     ');
      await _settleSave(tester);
      expect(repo.insertCount, 0);
    });

    testWidgets('un ítem con nombre solo de espacios no se agrega', (
      tester,
    ) async {
      final repo = FakeNotasRepository();
      await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);
      await _name(tester, 'Resinas');
      await _settleSave(tester);
      await _addItem(tester, '   ', '1');
      expect(find.text('Requerido'), findsOneWidget);
      await _settleSave(tester);
      expect(repo.stored.single.items, isEmpty);
    });

    testWidgets('el nombre de la lista se guarda sin espacios sobrantes', (
      tester,
    ) async {
      final repo = FakeNotasRepository();
      await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);
      await _name(tester, '  Resinas  ');
      await _settleSave(tester);
      expect(repo.stored.single.contenido, 'Resinas');
    });
  });

  group('guardar la lista antes de cotizar o comparar', () {
    setUpAll(() => initializeDateFormatting('es_ES'));

    testWidgets('un ítem escrito justo antes de Agregar cotización llega a '
        'la cotización', (tester) async {
      final repo = FakeNotasRepository();
      await _pumpRouted(tester, repo);
      await _name(tester, 'Resinas');
      await _settleSave(tester);

      await _addItem(tester, 'Resina A2', '2');
      await tester.ensureVisible(find.text('Agregar cotización'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar cotización'));
      await tester.pumpAndSettle();

      expect(repo.stored.single.items.single.nombre, 'Resina A2');
      expect(find.byType(CotizacionScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CotizacionScreen),
          matching: find.text('Resina A2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('si el guardado está bloqueado no navega', (tester) async {
      final repo = FakeNotasRepository();
      await _pumpRouted(tester, repo);
      await _name(tester, 'Resinas');
      await _settleSave(tester);

      await _name(tester, '');
      await tester.ensureVisible(find.text('Agregar cotización'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar cotización'));
      await tester.pumpAndSettle();

      expect(find.byType(CotizacionScreen), findsNothing);
    });

    testWidgets('Comparar cotizaciones espera el guardado', (tester) async {
      final repo = FakeNotasRepository([
        _lista(),
        _cotizacion(1, 'A'),
        _cotizacion(1, 'B'),
      ]);
      await _pumpRouted(tester, repo, listaId: 1);

      await _addItem(tester, 'Resina A2', '2');
      await tester.ensureVisible(find.text('Comparar cotizaciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comparar cotizaciones'));
      await tester.pumpAndSettle();

      expect(find.byType(ComparadorScreen), findsOneWidget);
      expect(
        repo.stored.firstWhere((n) => n.idNota == 1).items.map((i) => i.nombre),
        contains('Resina A2'),
      );
    });
  });

  testWidgets('escribir el nombre y borrarlo no crea nada', (tester) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

    await _name(tester, 'a');
    await _name(tester, '');
    await _settleSave(tester);

    expect(repo.insertCount, 0);
  });

  testWidgets('con nombre se crea una sola lista y los ítems la actualizan', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

    await _name(tester, 'Resinas');
    await _settleSave(tester);
    expect(repo.insertCount, 1);
    expect(repo.stored.single.tipo, NotaTipo.listaMateriales);
    expect(repo.stored.single.contenido, 'Resinas');

    await _addItem(tester, 'Resina A2', '2');
    await _settleSave(tester);

    expect(repo.insertCount, 1, reason: 'nunca una segunda inserción');
    expect(repo.updateCount, 1);
    expect(repo.stored.single.items.single.nombre, 'Resina A2');
    expect(repo.stored.single.items.single.cantidad, 2);
  });

  testWidgets('un ítem sin nombre de lista no guarda y dice qué falta', (
    tester,
  ) async {
    final repo = FakeNotasRepository();
    await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

    await _addItem(tester, 'Guantes', '1');
    await tester.pump(_pause);
    await tester.pump();

    expect(repo.insertCount, 0);
    expect(
      find.text('Sin guardar · falta el nombre de la lista'),
      findsOneWidget,
    );

    await _name(tester, 'Consumibles');
    await _settleSave(tester);
    expect(repo.stored.single.items.single.nombre, 'Guantes');
  });

  testWidgets('una lista nueva sin guardar no ofrece cotizaciones ni borrar', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(),
      FakeNotasRepository(),
    );

    expect(find.text('Agregar cotización'), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('al guardarse aparecen las cotizaciones y el borrar', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(),
      FakeNotasRepository(),
    );

    await _name(tester, 'Resinas');
    await _settleSave(tester);

    expect(find.text('Agregar cotización'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsWidgets);
  });

  testWidgets('abrir una existente muestra nombre, ítems y cotizaciones', (
    tester,
  ) async {
    final repo = FakeNotasRepository([
      _lista(),
      _cotizacion(1, 'Dental Norte'),
    ]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    expect(find.text('Material de endodoncia'), findsWidgets);
    expect(find.text('Limas'), findsOneWidget);
    expect(find.text('Dental Norte'), findsOneWidget);
    expect(find.text('Total: \$30.00'), findsOneWidget);
    expect(find.text('Agregar cotización'), findsOneWidget);
  });

  testWidgets('sin cotizaciones muestra el estado vacío', (tester) async {
    final repo = FakeNotasRepository([_lista()]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    expect(find.text('Aún no hay cotizaciones.'), findsOneWidget);
  });

  testWidgets('editar solo el nombre conserva los ítems guardados', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_lista()]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    await _name(tester, 'Endodoncia 2027');
    await _settleSave(tester);

    expect(repo.insertCount, 0);
    expect(repo.stored.single.contenido, 'Endodoncia 2027');
    expect(repo.stored.single.items.single.nombre, 'Limas');
  });

  testWidgets('borrar avisa de que se borran también sus cotizaciones', (
    tester,
  ) async {
    final repo = FakeNotasRepository([
      _lista(),
      _cotizacion(1, 'Dental Norte'),
      _cotizacion(1, 'Dental Sur'),
    ]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );

    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar lista de materiales'), findsOneWidget);
    expect(
      find.textContaining('también eliminará sus 2 cotizaciones'),
      findsOneWidget,
    );

    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(repo.stored, isEmpty);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('un id inexistente muestra "Lista no encontrada."', (
    tester,
  ) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 99),
      FakeNotasRepository(),
    );

    expect(find.text('Lista no encontrada.'), findsOneWidget);
  });

  testWidgets('muestra la ayuda la primera vez', (tester) async {
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(),
      FakeNotasRepository(),
    );

    expect(find.text('Listas de materiales'), findsOneWidget);
  });

  testWidgets('guardar la lista no pisa un plan guardado desde el comparador', (
    tester,
  ) async {
    final repo = FakeNotasRepository([_lista()]);
    await pumpNotasScreen(
      tester,
      const ListaMaterialesScreen(listaId: 1),
      repo,
    );
    // El comparador guarda un plan mientras esta pantalla sigue abierta.
    repo.stored[0] = repo.stored[0].copyWith(
      plan: const PurchasePlan(
        decididoEn: '2026-12-05T10:00:00',
        entries: [PlanEntry(idItem: 'x', estado: PlanEstado.pospuesto)],
      ),
    );

    await _name(tester, 'Otro nombre');
    await _settleSave(tester);

    expect(repo.stored.single.contenido, 'Otro nombre');
    expect(repo.stored.single.plan.entryFor('x'), isNotNull);
  });

  group('traer pospuestos', () {
    const vieja = Nota(
      idNota: 7,
      tipo: NotaTipo.listaMateriales,
      fecha: '2026-11-20T09:00:00',
      contenido: 'Compra de noviembre',
      items: [
        NotaItem(id: 'a', nombre: 'Adhesivo', cantidad: 1, precioUnitario: 40),
        NotaItem(id: 'g', nombre: 'Guantes', cantidad: 2),
      ],
      plan: PurchasePlan(
        entries: [PlanEntry(idItem: 'a', estado: PlanEstado.pospuesto)],
      ),
    );
    const boton = 'Traer pospuestos de «Compra de noviembre» (20 nov 2026)';

    setUpAll(() => initializeDateFormatting('es_ES'));

    testWidgets('al crear una lista aparece el botón y al aceptar agrega los '
        'ítems', (tester) async {
      final repo = FakeNotasRepository([vieja]);
      await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

      await tester.ensureVisible(find.text(boton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(boton));
      await tester.pumpAndSettle();

      expect(find.text('Adhesivo'), findsOneWidget);
      expect(find.text(boton), findsNothing);

      await _name(tester, 'Compra de diciembre');
      await _settleSave(tester);
      final nueva = repo.stored.firstWhere((n) => n.idNota != 7);
      expect(nueva.items.map((i) => i.nombre), ['Adhesivo']);
      expect(nueva.items.single.precioUnitario, isNull);
      expect(nueva.items.single.id, isNot('a'));
      // La vieja conserva su registro.
      expect(repo.stored.firstWhere((n) => n.idNota == 7), vieja);
    });

    testWidgets('sin pospuestos no aparece', (tester) async {
      final repo = FakeNotasRepository([_lista()]);
      await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);
      expect(find.textContaining('Traer pospuestos'), findsNothing);
    });

    testWidgets('en una lista ya existente no se ofrece', (tester) async {
      final repo = FakeNotasRepository([vieja, _lista()]);
      await pumpNotasScreen(
        tester,
        const ListaMaterialesScreen(listaId: 1),
        repo,
      );
      expect(find.textContaining('Traer pospuestos'), findsNothing);
    });

    testWidgets('rechazar no hace nada', (tester) async {
      final repo = FakeNotasRepository([vieja]);
      await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

      await tester.pump(_pause);
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(repo.insertCount, 0);
    });

    testWidgets('con varias listas con pospuestos deja elegir', (tester) async {
      final otra = vieja.copyWith(
        idNota: 8,
        fecha: '2026-10-05T09:00:00',
        contenido: 'Compra de octubre',
      );
      final repo = FakeNotasRepository([vieja, otra]);
      await pumpNotasScreen(tester, const ListaMaterialesScreen(), repo);

      await tester.ensureVisible(find.text('Traer pospuestos de otra lista'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Traer pospuestos de otra lista'));
      await tester.pumpAndSettle();
      expect(find.text('Compra de octubre'), findsOneWidget);
      await tester.tap(find.text('Compra de octubre'));
      await tester.pumpAndSettle();

      expect(find.text('Adhesivo'), findsOneWidget);
    });
  });
}
