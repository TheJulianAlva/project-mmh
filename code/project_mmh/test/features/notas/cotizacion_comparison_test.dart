import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/cotizacion_comparison.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';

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

Nota _cot(int id, String proveedor, List<NotaItem> items) => Nota(
  idNota: id,
  tipo: NotaTipo.cotizacion,
  fecha: '2026-12-02T09:00:00',
  proveedor: proveedor,
  idNotaRelacionada: 1,
  items: items,
);

NotaItem _p(NotaItem base, double? precio) =>
    base.copyWith(precioUnitario: precio);

// Datos del mockup: Resina A2 ×2, Guantes ×1, Adhesivo ×1.
final _dental = _cot(10, 'Dental SA', [
  _p(_resina, 180),
  _p(_guantes, 95),
  _p(_adhesivo, 420),
]);
final _matermex = _cot(11, 'MaterMex', [_p(_resina, 165), _p(_guantes, 110)]);
final _odonto = _cot(12, 'Odonto+', [_p(_guantes, 98), _p(_adhesivo, 399)]);

CotizacionComparison _build(List<Nota> cots, {Nota lista = _lista}) =>
    CotizacionComparison.build(lista: lista, cotizaciones: cots);

void main() {
  final cmp = _build([_dental, _matermex, _odonto]);

  test('totales por proveedor: 875 / 440 / 497', () {
    expect(cmp.columns.map((c) => c.total), [875, 440, 497]);
  });

  test('missing cuenta lo que el proveedor no ofrece: 0 / 1 / 1', () {
    expect(cmp.columns.map((c) => c.missing), [0, 1, 1]);
    expect(cmp.columns.map((c) => c.complete), [true, false, false]);
  });

  test(
    'la mejor completa es Dental SA, nunca MaterMex aunque sea más barata',
    () {
      expect(cmp.bestCompleteId, 10);
    },
  );

  test('marca el más barato por renglón', () {
    expect(cmp.rows[0].cheapest, {11}); // Resina: MaterMex 330
    expect(cmp.rows[1].cheapest, {10}); // Guantes: Dental 95
    expect(cmp.rows[2].cheapest, {12}); // Adhesivo: Odonto+ 399
  });

  test('el subtotal usa la cantidad de la lista y es nulo si no lo ofrece', () {
    expect(cmp.rows[0].subtotal[10], 360);
    expect(cmp.rows[0].subtotal[11], 330);
    expect(cmp.rows[0].subtotal[12], isNull);
  });

  test('mejor combinación: 824, con ahorro de 51 frente a Dental SA', () {
    expect(cmp.combined.total, 824);
    expect(cmp.combined.savings, 51);
    final byProveedor = {
      for (final g in cmp.combined.groups)
        g.cotizacion.proveedor: g.items.map((i) => i.nombre).toList(),
    };
    expect(byProveedor, {
      'MaterMex': ['Resina A2'],
      'Dental SA': ['Guantes'],
      'Odonto+': ['Adhesivo'],
    });
    expect(cmp.combined.groups.map((g) => g.subtotal), [95, 330, 399]);
  });

  test('sin proveedor completo, el ahorro es nulo', () {
    final c = _build([_matermex, _odonto]);
    expect(c.bestCompleteId, isNull);
    expect(c.combined.savings, isNull);
  });

  test('un empate de precio marca a ambos y la combinación elige uno', () {
    final a = _cot(20, 'A', [_p(_resina, 100), _p(_guantes, 50)]);
    final b = _cot(21, 'B', [_p(_resina, 100), _p(_guantes, 60)]);
    final c = _build([a, b]);

    expect(c.rows[0].cheapest, {20, 21});
    expect(c.combined.groups, hasLength(1));
    expect(c.combined.groups.single.cotizacion.idNota, 20);
  });

  test('un ítem sin id se empareja por nombre normalizado', () {
    const sinId = NotaItem(nombre: '  resina   a2 ', cantidad: 9);
    final cot = _cot(30, 'X', [_p(sinId, 100)]);

    final c = _build([cot]);

    expect(c.rows[0].subtotal[30], 200); // 2 pedidos × 100
    expect(c.extras, isEmpty);
  });

  test('un ítem sin precio cuenta como no ofrecido', () {
    final cot = _cot(31, 'X', [_resina, _p(_guantes, 10)]);
    final c = _build([cot]);

    expect(c.rows[0].subtotal[31], isNull);
    expect(c.columns.single.missing, 2);
  });

  test('un ítem de la cotización que no está en la lista va a extras', () {
    const nuevo = NotaItem(id: 'z', nombre: 'Mascarillas', cantidad: 5);
    final cot = _cot(32, 'X', [_p(_resina, 100), _p(nuevo, 8)]);

    final c = _build([cot]);

    expect(c.extras.map((e) => e.item.nombre), ['Mascarillas']);
    expect(c.extras.single.cotizacion.idNota, 32);
    expect(c.columns.single.total, 200); // los extras no suman
  });

  test('con una sola cotización todo es lo más barato', () {
    final c = _build([_dental]);
    expect(c.rows.every((r) => r.cheapest.contains(10)), isTrue);
    expect(c.bestCompleteId, 10);
    expect(c.combined.total, 875);
    expect(c.combined.savings, 0);
  });

  test('una lista sin ítems no tiene renglones ni mejor completa', () {
    final c = _build([_dental], lista: _lista.copyWith(items: const []));
    expect(c.rows, isEmpty);
    expect(c.columns.single.complete, isFalse);
    expect(c.bestCompleteId, isNull);
    expect(c.combined.total, 0);
  });

  test('sin cotizaciones no hay columnas ni combinación', () {
    final c = _build(const []);
    expect(c.columns, isEmpty);
    expect(c.rows.every((r) => r.cheapest.isEmpty), isTrue);
    expect(c.combined.groups, isEmpty);
  });

  test('un ítem que nadie ofrece queda fuera de la combinación', () {
    final cot = _cot(40, 'X', [_p(_resina, 100)]);
    final c = _build([cot]);
    expect(c.combined.total, 200);
    expect(c.combined.unquoted.map((i) => i.nombre), ['Guantes', 'Adhesivo']);
  });

  group('varias ofertas', () {
    final multi = _cot(20, 'Multi', [
      _resina.copyWith(
        precioUnitario: 200,
        etiquetaPrecio: '3M',
        alternativas: const [
          OfertaPrecio(id: 'gen', etiqueta: 'Genérica', precio: 150),
        ],
      ),
    ]);
    final otro = _cot(21, 'Otro', [_p(_resina, 180)]);
    final c = _build([multi, otro]);
    final row = c.rows.first;

    test('subtotal es la oferta más barata del proveedor', () {
      expect(row.subtotal[20], 300);
    });

    test('offers lista todas las ofertas de menor a mayor', () {
      expect(row.offers[20]!.map((o) => o.id), ['gen', kOfertaPrincipal]);
      expect(row.offers[20]!.map((o) => o.subtotal), [300, 400]);
      expect(row.offers[21]!.length, 1);
    });

    test('subtotalFor usa la oferta elegida', () {
      expect(row.subtotalFor(20, kOfertaPrincipal), 400);
    });

    test('subtotalFor con oferta inexistente o nula cae en la más barata', () {
      expect(row.subtotalFor(20, 'nada'), 300);
      expect(row.subtotalFor(20, null), 300);
      expect(row.subtotalFor(99, null), isNull);
    });

    test('precio por total usa la cantidad de la cotización', () {
      final t = _cot(22, 'Total', [
        _resina.copyWith(cantidad: 3, precioTotal: 360),
      ]);
      expect(_build([t, otro]).rows.first.subtotal[22], 240);
    });

    test('la combinación usa la más barata', () {
      expect(c.combined.total, 300);
    });
  });
}
