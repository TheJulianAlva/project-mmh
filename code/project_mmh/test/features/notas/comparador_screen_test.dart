import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';
import 'package:project_mmh/features/notas/presentation/screens/comparador_screen.dart';
import 'package:project_mmh/features/notas/presentation/screens/lista_materiales_screen.dart';

import '../../helpers/fake_notas_repository.dart';

const _resina = NotaItem(id: 'r', nombre: 'Resina A2', cantidad: 2);
const _guantes = NotaItem(id: 'g', nombre: 'Guantes', cantidad: 1);
const _adhesivo = NotaItem(id: 'a', nombre: 'Adhesivo', cantidad: 1);

const _lista = Nota(
  idNota: 1,
  tipo: NotaTipo.listaMateriales,
  fecha: '2026-12-01T09:00:00',
  contenido: 'Compra',
  items: [_resina, _guantes, _adhesivo],
);

Nota _cot(int id, String prov, String fecha, List<NotaItem> items) => Nota(
  idNota: id,
  tipo: NotaTipo.cotizacion,
  fecha: fecha,
  proveedor: prov,
  idNotaRelacionada: 1,
  items: items,
);

NotaItem _p(NotaItem i, double p) => i.copyWith(precioUnitario: p);

final _dental = _cot(10, 'Dental SA', '2026-12-02T09:00:00', [
  _p(_resina, 180),
  _p(_guantes, 95),
  _p(_adhesivo, 420),
]);
final _matermex = _cot(11, 'MaterMex', '2026-12-03T09:00:00', [
  _p(_resina, 165),
  _p(_guantes, 110),
]);
final _odonto = _cot(12, 'Odonto+', '2026-12-04T09:00:00', [
  _p(_guantes, 98),
  _p(_adhesivo, 399),
]);

Future<void> _open(WidgetTester t, List<Nota> cots) async {
  await pumpNotasScreen(
    t,
    const ComparadorScreen(listaId: 1),
    FakeNotasRepository([_lista, ...cots]),
  );
}

Color _colorOf(WidgetTester t, String text) =>
    t.widget<Text>(find.text(text)).style!.color!;

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('muestra la tabla con proveedores, más baratos marcados y — '
      'donde no ofrece', (t) async {
    await _open(t, [_dental, _matermex, _odonto]);

    expect(find.text('Dental SA'), findsOneWidget);
    expect(find.text('MaterMex'), findsOneWidget);
    expect(find.text('Odonto+'), findsOneWidget);
    expect(find.text('Resina A2 ×2'), findsOneWidget);
    // Resina: MaterMex 330 es el más barato; Dental 360 no.
    expect(find.text('\$330.00 *'), findsOneWidget);
    expect(find.text('\$360.00'), findsOneWidget);
    expect(find.text('\$95.00 *'), findsOneWidget);
    expect(find.text('\$399.00 *'), findsOneWidget);
    // MaterMex no ofrece el adhesivo y Odonto+ no ofrece la resina.
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('el total incompleto lleva "falta 1 ítem" y no se destaca', (
    t,
  ) async {
    await _open(t, [_dental, _matermex, _odonto]);

    expect(find.text('\$875.00'), findsOneWidget);
    expect(find.text('\$440.00'), findsOneWidget);
    expect(find.text('falta 1 ítem'), findsNWidgets(2));
    final scheme = AppTheme.light().colorScheme;
    expect(_colorOf(t, '\$875.00'), scheme.primary);
    expect(_colorOf(t, '\$440.00'), isNot(scheme.primary));
  });

  testWidgets('cada cotización muestra su fecha de creación', (t) async {
    await _open(t, [_dental, _matermex, _odonto]);

    expect(find.text('2 dic 2026'), findsOneWidget);
    expect(find.text('3 dic 2026'), findsOneWidget);
    expect(find.text('4 dic 2026'), findsOneWidget);
  });

  testWidgets('el botón cambia a la combinación con total y ahorro', (t) async {
    await _open(t, [_dental, _matermex, _odonto]);

    await t.tap(find.text('Ver mejor combinación'));
    await t.pumpAndSettle();

    expect(find.text('Total \$824.00'), findsOneWidget);
    expect(find.text('Ahorras \$51.00 frente a Dental SA'), findsOneWidget);
    expect(find.text('Ver tabla'), findsOneWidget);

    await t.tap(find.text('Ver tabla'));
    await t.pumpAndSettle();
    expect(find.text('Ver mejor combinación'), findsOneWidget);
  });

  testWidgets('sin proveedor completo no muestra ahorro', (t) async {
    await _open(t, [_matermex, _odonto]);

    await t.tap(find.text('Ver mejor combinación'));
    await t.pumpAndSettle();

    expect(find.textContaining('Ahorras'), findsNothing);
    expect(find.text('Ningún proveedor ofrece todo.'), findsOneWidget);
  });

  testWidgets('con menos de 2 cotizaciones la lista no ofrece comparar', (
    t,
  ) async {
    await pumpNotasScreen(
      t,
      const ListaMaterialesScreen(listaId: 1),
      FakeNotasRepository([_lista, _dental]),
    );
    expect(find.text('Comparar cotizaciones'), findsNothing);
  });

  testWidgets('con 2 o más cotizaciones la lista ofrece comparar', (t) async {
    await pumpNotasScreen(
      t,
      const ListaMaterialesScreen(listaId: 1),
      FakeNotasRepository([_lista, _dental, _matermex]),
    );
    await t.ensureVisible(find.text('Comparar cotizaciones'));
    expect(find.text('Comparar cotizaciones'), findsOneWidget);
  });

  testWidgets('una lista inexistente muestra "Lista no encontrada."', (
    t,
  ) async {
    await pumpNotasScreen(
      t,
      const ComparadorScreen(listaId: 99),
      FakeNotasRepository(),
    );
    expect(find.text('Lista no encontrada.'), findsOneWidget);
  });

  testWidgets('con menos de 2 cotizaciones la pantalla lo explica', (t) async {
    await _open(t, [_dental]);
    expect(
      find.text('Necesitas al menos 2 cotizaciones para comparar.'),
      findsOneWidget,
    );
  });

  testWidgets('los ítems de una cotización que no están en la lista salen '
      'como fuera de la lista', (t) async {
    final extra = _cot(13, 'Dental Sur', '2026-12-05T09:00:00', [
      _p(_resina, 170),
      _p(const NotaItem(id: 'z', nombre: 'Mascarillas', cantidad: 5), 8),
    ]);
    await _open(t, [_dental, extra]);

    expect(find.text('FUERA DE LA LISTA'), findsOneWidget);
    expect(find.text('Mascarillas · Dental Sur'), findsOneWidget);
  });

  testWidgets('sin ítems extra no aparece «Fuera de la lista»', (t) async {
    await _open(t, [_dental, _matermex]);
    expect(find.text('FUERA DE LA LISTA'), findsNothing);
  });

  group('varias ofertas', () {
    // Dental ofrece la resina (×2) con dos ofertas: 3M 180 y Genérica 150.
    final dentalMulti = _cot(10, 'Dental SA', '2026-12-02T09:00:00', [
      _resina.copyWith(
        precioUnitario: 180,
        etiquetaPrecio: '3M',
        alternativas: const [
          OfertaPrecio(id: 'gen', etiqueta: 'Genérica', precio: 150),
        ],
      ),
    ]);
    final matermex = _cot(11, 'MaterMex', '2026-12-03T09:00:00', [
      _p(_resina, 165),
    ]);

    PurchasePlan saved(FakeNotasRepository repo) =>
        repo.stored.firstWhere((n) => n.idNota == 1).plan;

    Future<FakeNotasRepository> openMulti(
      WidgetTester t, {
      PurchasePlan plan = const PurchasePlan(),
    }) async {
      final repo = FakeNotasRepository([
        _lista.copyWith(plan: plan),
        dentalMulti,
        matermex,
      ]);
      await pumpNotasScreen(t, const ComparadorScreen(listaId: 1), repo);
      return repo;
    }

    testWidgets('un proveedor con dos ofertas muestra ▾ y la hoja las lista', (
      t,
    ) async {
      await openMulti(t);

      // Dental: la más barata (300) gana la columna; MaterMex (330) no.
      expect(find.text('\$300.00 *'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_drop_down), findsOneWidget);

      await t.tap(find.text('\$300.00 *'));
      await t.pumpAndSettle();

      expect(find.text('La más barata'), findsOneWidget);
      expect(find.text('Genérica'), findsOneWidget);
      expect(find.text('3M'), findsOneWidget);
    });

    testWidgets('elegir la oferta cara guarda idOferta y el plan la suma', (
      t,
    ) async {
      final repo = await openMulti(t);
      await t.tap(find.text('\$300.00 *'));
      await t.pumpAndSettle();
      await t.tap(find.text('3M'));
      await t.pumpAndSettle();

      final e = saved(repo).entryFor('r')!;
      expect(e.idCotizacion, 10);
      expect(e.idOferta, kOfertaPrincipal);
      expect(find.text('Total del plan \$360.00'), findsOneWidget);
    });

    testWidgets('La más barata asigna sin idOferta', (t) async {
      final repo = await openMulti(t);
      await t.tap(find.text('\$300.00 *'));
      await t.pumpAndSettle();
      await t.tap(find.text('La más barata'));
      await t.pumpAndSettle();

      final e = saved(repo).entryFor('r')!;
      expect(e.idCotizacion, 10);
      expect(e.idOferta, isNull);
      expect(find.text('Total del plan \$300.00'), findsOneWidget);
    });

    testWidgets('una oferta elegida que ya no existe cuenta como la más '
        'barata', (t) async {
      await openMulti(
        t,
        plan: const PurchasePlan(
          decididoEn: '2026-12-05T10:00:00',
          entries: [
            PlanEntry(
              idItem: 'r',
              idCotizacion: 10,
              idOferta: 'borrada',
              proveedor: 'Dental SA',
              estado: PlanEstado.asignado,
            ),
          ],
        ),
      );
      expect(find.text('Total del plan \$300.00'), findsOneWidget);
    });

    testWidgets('una celda con una sola oferta se asigna al tocar', (t) async {
      final repo = await openMulti(t);
      await t.tap(find.text('\$330.00').first);
      await t.pumpAndSettle();
      expect(saved(repo).entryFor('r')!.idCotizacion, 11);
    });
  });

  group('plan de compra', () {
    Future<FakeNotasRepository> openWith(
      WidgetTester t, {
      Nota lista = _lista,
      List<Nota> cots = const [],
    }) async {
      final repo = FakeNotasRepository([lista, ...cots]);
      await pumpNotasScreen(t, const ComparadorScreen(listaId: 1), repo);
      return repo;
    }

    PurchasePlan saved(FakeNotasRepository repo) =>
        repo.stored.firstWhere((n) => n.idNota == 1).plan;

    final cots = [_dental, _matermex, _odonto];

    testWidgets('tocar el precio de un renglón en una columna asigna ese '
        'proveedor y lo guarda', (t) async {
      final repo = await openWith(t, cots: cots);

      await t.tap(find.text('\$330.00 *'));
      await t.pumpAndSettle();

      final e = saved(repo).entryFor('r')!;
      expect(e.estado, PlanEstado.asignado);
      expect(e.idCotizacion, 11);
      expect(e.proveedor, 'MaterMex');
      expect(saved(repo).decididoEn, isNotNull);
      expect(find.text('Total del plan \$330.00'), findsOneWidget);
    });

    testWidgets('Después marca pospuesto y no suma al total', (t) async {
      final repo = await openWith(t, cots: cots);
      await t.tap(find.text('\$330.00 *'));
      await t.pumpAndSettle();

      await t.tap(find.text('Después').first);
      await t.pumpAndSettle();

      expect(saved(repo).entryFor('r')!.estado, PlanEstado.pospuesto);
      expect(saved(repo).entryFor('r')!.idCotizacion, isNull);
      expect(find.text('Total del plan \$0.00'), findsOneWidget);
      expect(find.text('1 pospuesto'), findsOneWidget);
    });

    testWidgets('Comprar sin decisión asigna al proveedor más barato', (
      t,
    ) async {
      final repo = await openWith(t, cots: cots);

      await t.tap(find.text('Comprar').first);
      await t.pumpAndSettle();

      final e = saved(repo).entryFor('r')!;
      expect(e.estado, PlanEstado.asignado);
      expect(e.idCotizacion, 11); // MaterMex, 330
      expect(e.idOferta, isNull);
    });

    testWidgets('tocar de nuevo Después quita la decisión', (t) async {
      final repo = await openWith(t, cots: cots);
      await t.tap(find.text('Después').first);
      await t.pumpAndSettle();

      await t.tap(find.text('Después').first);
      await t.pumpAndSettle();

      expect(saved(repo).entryFor('r'), isNull);
    });

    testWidgets('el renglón pospuesto atenúa sus precios', (t) async {
      await openWith(t, cots: cots);
      Opacity opacityOf(String text) => t.widget<Opacity>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Opacity))
            .first,
      );
      expect(opacityOf('\$330.00 *').opacity, 1);

      await t.tap(find.text('Después').first);
      await t.pumpAndSettle();

      expect(opacityOf('\$330.00 *').opacity, lessThan(1));
    });

    testWidgets('cambiar la asignación reemplaza la anterior y conserva la '
        'fecha', (t) async {
      final repo = await openWith(t, cots: cots);
      await t.tap(find.text('\$330.00 *'));
      await t.pumpAndSettle();
      final fecha = saved(repo).decididoEn;

      await t.tap(find.text('\$360.00'));
      await t.pumpAndSettle();

      expect(saved(repo).entries.where((e) => e.idItem == 'r'), hasLength(1));
      expect(saved(repo).entryFor('r')!.idCotizacion, 10);
      expect(saved(repo).decididoEn, fecha);
    });

    testWidgets('tocar de nuevo la asignación la quita', (t) async {
      final repo = await openWith(t, cots: cots);
      await t.tap(find.text('\$330.00 *'));
      await t.pumpAndSettle();

      await t.tap(find.text('\$330.00 *'));
      await t.pumpAndSettle();

      expect(saved(repo).entryFor('r'), isNull);
    });

    testWidgets('un plan guardado se muestra al reabrir, con su fecha', (
      t,
    ) async {
      await openWith(
        t,
        lista: _lista.copyWith(
          plan: const PurchasePlan(
            decididoEn: '2026-12-05T10:00:00',
            entries: [
              PlanEntry(
                idItem: 'r',
                idCotizacion: 11,
                proveedor: 'MaterMex',
                estado: PlanEstado.asignado,
              ),
              PlanEntry(
                idItem: 'g',
                idCotizacion: 10,
                proveedor: 'Dental SA',
                estado: PlanEstado.asignado,
              ),
              PlanEntry(
                idItem: 'a',
                idCotizacion: 12,
                proveedor: 'Odonto+',
                estado: PlanEstado.asignado,
              ),
            ],
          ),
        ),
        cots: cots,
      );

      expect(find.text('Decidido el 5 dic 2026'), findsOneWidget);
      expect(find.text('Total del plan \$824.00'), findsOneWidget);
      expect(find.textContaining('Este plan no incluye'), findsNothing);
    });

    const base = PurchasePlan(
      decididoEn: '2026-12-05T10:00:00',
      entries: [
        PlanEntry(
          idItem: 'r',
          idCotizacion: 11,
          proveedor: 'MaterMex',
          estado: PlanEstado.asignado,
        ),
        PlanEntry(
          idItem: 'g',
          idCotizacion: 10,
          proveedor: 'Dental SA',
          estado: PlanEstado.asignado,
        ),
        PlanEntry(idItem: 'a', estado: PlanEstado.pospuesto),
      ],
    );

    testWidgets('si la lista ganó un ítem el plan lo conserva y avisa', (
      t,
    ) async {
      final repo = await openWith(
        t,
        lista: _lista.copyWith(
          plan: base,
          items: [
            ..._lista.items,
            const NotaItem(id: 'e', nombre: 'Eyectores', cantidad: 3),
          ],
        ),
        cots: cots,
      );

      expect(find.text('Este plan no incluye Eyectores'), findsOneWidget);
      expect(saved(repo).entries, hasLength(3));
    });

    testWidgets('si un ítem salió de la lista avisa que ya no está', (t) async {
      await openWith(
        t,
        lista: _lista.copyWith(plan: base, items: [_resina, _guantes]),
        cots: cots,
      );

      expect(find.text('Adhesivo ya no está en la lista'), findsOneWidget);
    });

    testWidgets('si ninguna cotización conserva el nombre del ítem que salió '
        'no hay aviso', (t) async {
      // Adhesivo salió de la lista y ninguna cotización lo ofrece.
      final sinAdhesivo = [
        _dental.copyWith(items: [_p(_resina, 180), _p(_guantes, 95)]),
        _matermex,
      ];
      await openWith(
        t,
        lista: _lista.copyWith(plan: base, items: [_resina, _guantes]),
        cots: sinAdhesivo,
      );

      expect(find.textContaining('ya no está en la lista'), findsNothing);
      expect(find.text('Un ítem ya no está en la lista'), findsNothing);
    });

    testWidgets('si se borra una cotización asignada esos renglones vuelven '
        'a sin decidir y avisa', (t) async {
      await openWith(
        t,
        lista: _lista.copyWith(plan: base),
        cots: [_dental, _odonto],
      );

      expect(
        find.text('La cotización de MaterMex ya no existe'),
        findsOneWidget,
      );
      // Solo queda Guantes (95) asignado: la resina ya no suma.
      expect(find.text('Total del plan \$95.00'), findsOneWidget);
    });

    testWidgets('un pospuesto no dispara el aviso de falta', (t) async {
      await openWith(t, lista: _lista.copyWith(plan: base), cots: cots);

      expect(find.textContaining('Este plan no incluye'), findsNothing);
      expect(find.text('1 pospuesto'), findsOneWidget);
    });

    testWidgets('sin plan no hay avisos ni sección de decisión', (t) async {
      await openWith(t, cots: cots);
      expect(find.textContaining('Este plan no incluye'), findsNothing);
      expect(find.textContaining('Decidido el'), findsNothing);
    });
  });
}
