import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/application/postponed_items.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';

const _a = NotaItem(id: 'a', nombre: 'Adhesivo', cantidad: 1, unidad: 'pza');
const _b = NotaItem(id: 'b', nombre: 'Guantes', cantidad: 2, precioUnitario: 9);

Nota _lista(int id, String fecha, List<PlanEntry> entries) => Nota(
  idNota: id,
  tipo: NotaTipo.listaMateriales,
  fecha: fecha,
  contenido: 'Lista $id',
  items: const [_a, _b],
  plan: PurchasePlan(entries: entries),
);

const _pospuestoA = PlanEntry(idItem: 'a', estado: PlanEstado.pospuesto);
const _asignadoB = PlanEntry(
  idItem: 'b',
  idCotizacion: 7,
  estado: PlanEstado.asignado,
);

void main() {
  test('solo ofrece listas con pospuestos', () {
    final con = _lista(1, '2026-12-01T09:00:00', [_pospuestoA, _asignadoB]);
    final sin = _lista(2, '2026-12-02T09:00:00', [_asignadoB]);
    const otra = Nota(
      idNota: 3,
      tipo: NotaTipo.general,
      fecha: '2026-12-03T09:00:00',
    );

    final sources = postponedSources([con, sin, otra]);

    expect(sources.map((s) => s.lista.idNota), [1]);
    expect(sources.single.items.map((i) => i.nombre), ['Adhesivo']);
  });

  test('la más reciente va primero', () {
    final vieja = _lista(1, '2026-11-01T09:00:00', [_pospuestoA]);
    final nueva = _lista(2, '2026-12-01T09:00:00', [_pospuestoA]);

    expect(postponedSources([vieja, nueva]).map((s) => s.lista.idNota), [2, 1]);
  });

  test('un pospuesto de un ítem que ya no está en la lista se ignora', () {
    final lista = _lista(1, '2026-12-01T09:00:00', [
      const PlanEntry(idItem: 'zzz', estado: PlanEstado.pospuesto),
    ]);
    expect(postponedSources([lista]), isEmpty);
  });

  test('copyPostponed copia sin precios y con ids nuevos', () {
    final lista = _lista(1, '2026-12-01T09:00:00', [
      _pospuestoA,
      const PlanEntry(idItem: 'b', estado: PlanEstado.pospuesto),
    ]);

    final copy = copyPostponed(lista);

    expect(copy.map((i) => i.nombre), ['Adhesivo', 'Guantes']);
    expect(copy.map((i) => i.cantidad), [1, 2]);
    expect(copy.map((i) => i.unidad), ['pza', null]);
    expect(copy.every((i) => i.precioUnitario == null), isTrue);
    expect(copy.map((i) => i.id), isNot(contains('a')));
    expect(copy.map((i) => i.id), isNot(contains('b')));
    expect(copy.every((i) => i.id != null && i.id!.isNotEmpty), isTrue);
  });

  test('la lista vieja no cambia', () {
    final lista = _lista(1, '2026-12-01T09:00:00', [_pospuestoA]);
    copyPostponed(lista);
    expect(lista.items, [_a, _b]);
    expect(lista.plan.entryFor('a')!.estado, PlanEstado.pospuesto);
  });
}
