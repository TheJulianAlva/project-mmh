import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';

const _resina = NotaItem(id: 'r', nombre: 'Resina', cantidad: 2);
const _guantes = NotaItem(id: 'g', nombre: 'Guantes', cantidad: 1);
const _adhesivo = NotaItem(id: 'a', nombre: 'Adhesivo', cantidad: 1);

void main() {
  test('ida y vuelta por JSON conserva entradas y fecha', () {
    const plan = PurchasePlan(
      decididoEn: '2026-12-15T10:00:00',
      entries: [
        PlanEntry(
          idItem: 'r',
          idCotizacion: 7,
          proveedor: 'MaterMex',
          estado: PlanEstado.asignado,
        ),
        PlanEntry(idItem: 'g', estado: PlanEstado.pospuesto),
      ],
    );

    final back = PurchasePlan.fromJson(plan.toJson());

    expect(back.decididoEn, '2026-12-15T10:00:00');
    expect(back.entries, hasLength(2));
    expect(back.entryFor('r')!.idCotizacion, 7);
    expect(back.entryFor('r')!.proveedor, 'MaterMex');
    expect(back.entryFor('g')!.estado, PlanEstado.pospuesto);
    expect(back.entryFor('zz'), isNull);
  });

  test('un plan vacío está vacío y sin JSON útil', () {
    expect(const PurchasePlan().isEmpty, isTrue);
    expect(PurchasePlan.fromJson(null).isEmpty, isTrue);
  });

  test(
    'withEntry reemplaza la entrada del mismo ítem y withoutEntry la quita',
    () {
      var plan = const PurchasePlan().withEntry(
        const PlanEntry(
          idItem: 'r',
          idCotizacion: 1,
          estado: PlanEstado.asignado,
        ),
      );
      plan = plan.withEntry(
        const PlanEntry(
          idItem: 'r',
          idCotizacion: 2,
          estado: PlanEstado.asignado,
        ),
      );
      expect(plan.entries, hasLength(1));
      expect(plan.entryFor('r')!.idCotizacion, 2);
      expect(plan.withoutEntry('r').isEmpty, isTrue);
    },
  );

  group('diff', () {
    const plan = PurchasePlan(
      entries: [
        PlanEntry(idItem: 'r', idCotizacion: 1, estado: PlanEstado.asignado),
        PlanEntry(idItem: 'g', estado: PlanEstado.pospuesto),
      ],
    );

    test('lo que cuadra no genera avisos', () {
      final d = plan.diff(items: [_resina, _guantes], idsCotizaciones: {1});
      expect(d.hasChanges, isFalse);
    });

    test('un ítem nuevo sin entrada va a sinDecidir', () {
      final d = plan.diff(
        items: [_resina, _guantes, _adhesivo],
        idsCotizaciones: {1},
      );
      expect(d.sinDecidir.map((i) => i.id), ['a']);
    });

    test('una entrada de un ítem borrado va a sobrantes', () {
      final d = plan.diff(items: [_resina], idsCotizaciones: {1});
      expect(d.sobrantes.map((e) => e.idItem), ['g']);
    });

    test('una cotización que ya no existe va a cotizacionPerdida', () {
      final d = plan.diff(items: [_resina, _guantes], idsCotizaciones: {});
      expect(d.cotizacionPerdida.map((e) => e.idItem), ['r']);
    });

    test('un pospuesto no cuenta como sin decidir', () {
      final d = plan.diff(items: [_guantes], idsCotizaciones: {});
      expect(d.sinDecidir, isEmpty);
    });
  });

  test('PlanEntry idOferta hace ida y vuelta por JSON', () {
    const e = PlanEntry(
      idItem: 'r',
      idCotizacion: 3,
      idOferta: 'gen',
      estado: PlanEstado.asignado,
    );
    expect(e.toJson()['id_oferta'], 'gen');
    expect(PlanEntry.fromJson(e.toJson()).idOferta, 'gen');
  });

  test('sin id_oferta se lee como nulo y no se escribe', () {
    const e = PlanEntry(idItem: 'r', estado: PlanEstado.pospuesto);
    expect(e.toJson().containsKey('id_oferta'), isFalse);
    expect(PlanEntry.fromJson(e.toJson()).idOferta, isNull);
  });
}
