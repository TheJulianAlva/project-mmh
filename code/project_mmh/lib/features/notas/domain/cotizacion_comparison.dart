import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';

/// Un renglón de la tabla: un ítem de la lista y lo que cuesta con cada
/// proveedor.
/// Una oferta de un proveedor para un ítem: `cantidad de la lista × unitario`.
class OfertaCotizada {
  const OfertaCotizada({
    required this.id,
    this.etiqueta,
    required this.subtotal,
  });

  final String id;
  final String? etiqueta;
  final double subtotal;
}

class ComparisonRow {
  const ComparisonRow({
    required this.item,
    required this.subtotal,
    required this.cheapest,
    this.offers = const {},
  });

  /// Ofertas por id de cotización, de menor a mayor subtotal.
  final Map<int, List<OfertaCotizada>> offers;

  /// Subtotal de la oferta `idOferta` del proveedor; si no existe (o es nula),
  /// el de su oferta más barata. Nulo si el proveedor no ofrece el ítem.
  double? subtotalFor(int idCotizacion, String? idOferta) {
    final list = offers[idCotizacion];
    if (list == null || list.isEmpty) return null;
    for (final o in list) {
      if (o.id == idOferta) return o.subtotal;
    }
    return list.first.subtotal;
  }

  final NotaItem item;

  /// `cantidad pedida × precio` por id de cotización; nulo si no lo ofrece.
  final Map<int, double?> subtotal;

  /// Ids de las cotizaciones más baratas para este renglón (varias si empatan).
  final Set<int> cheapest;
}

/// Una columna de la tabla: un proveedor y su total.
class ComparisonColumn {
  const ComparisonColumn({
    required this.cotizacion,
    required this.total,
    required this.missing,
    required this.complete,
  });

  final Nota cotizacion;

  /// Suma de lo que ofrece; no incluye lo que falta.
  final double total;

  /// Cuántos ítems de la lista no ofrece.
  final int missing;

  /// Ofrece todos los ítems (y la lista no está vacía).
  final bool complete;
}

/// Ítems de un solo proveedor dentro de la mejor combinación.
class CombinedGroup {
  const CombinedGroup({
    required this.cotizacion,
    required this.items,
    required this.subtotal,
  });

  final Nota cotizacion;
  final List<NotaItem> items;
  final double subtotal;
}

/// Comprar cada ítem donde sale más barato.
class CombinedPlan {
  const CombinedPlan({
    required this.groups,
    required this.total,
    required this.savings,
    required this.unquoted,
  });

  final List<CombinedGroup> groups;
  final double total;

  /// Lo que se ahorra frente a la mejor cotización completa; nulo si no hay.
  final double? savings;

  /// Ítems que ningún proveedor ofrece.
  final List<NotaItem> unquoted;
}

/// Un ítem de una cotización que no está en la lista.
class ComparisonExtra {
  const ComparisonExtra({required this.cotizacion, required this.item});

  final Nota cotizacion;
  final NotaItem item;
}

/// Compara las cotizaciones de una lista de materiales. Lógica pura.
///
/// Los renglones son los ítems de la lista; se unen por `id` y, si alguno no
/// lo tiene, por nombre normalizado. El precio de un renglón es la cantidad
/// que pide la lista por el precio del proveedor; un ítem sin precio cuenta
/// como no ofrecido.
class CotizacionComparison {
  CotizacionComparison._({
    required this.rows,
    required this.columns,
    required this.bestCompleteId,
    required this.combined,
    required this.extras,
  });

  factory CotizacionComparison.build({
    required Nota lista,
    required List<Nota> cotizaciones,
  }) {
    final ids = [for (final c in cotizaciones) c.idNota!];

    // Para cada cotización, qué ítem de la lista es cada uno de los suyos.
    final matched =
        <int, Map<int, NotaItem>>{}; // idCot → índice de lista → ítem
    final extras = <ComparisonExtra>[];
    for (final c in cotizaciones) {
      final byIndex = <int, NotaItem>{};
      for (final item in c.items) {
        final index = _indexOf(lista.items, item);
        if (index == null || byIndex.containsKey(index)) {
          if (index == null) {
            extras.add(ComparisonExtra(cotizacion: c, item: item));
          }
          continue;
        }
        byIndex[index] = item;
      }
      matched[c.idNota!] = byIndex;
    }

    final rows = <ComparisonRow>[];
    for (var i = 0; i < lista.items.length; i++) {
      final item = lista.items[i];
      final subtotal = <int, double?>{};
      final offers = <int, List<OfertaCotizada>>{};
      for (final id in ids) {
        final list = [
          for (final o in matched[id]![i]?.ofertas ?? const <OfertaItem>[])
            OfertaCotizada(
              id: o.id,
              etiqueta: o.etiqueta,
              subtotal: item.cantidad * o.unitario,
            ),
        ]..sort((a, b) => a.subtotal.compareTo(b.subtotal));
        if (list.isNotEmpty) offers[id] = list;
        subtotal[id] = list.isEmpty ? null : list.first.subtotal;
      }
      final offered = subtotal.values.whereType<double>();
      final best =
          offered.isEmpty ? null : offered.reduce((a, b) => a < b ? a : b);
      rows.add(
        ComparisonRow(
          item: item,
          subtotal: subtotal,
          offers: offers,
          cheapest: {
            if (best != null)
              for (final e in subtotal.entries)
                if (e.value == best) e.key,
          },
        ),
      );
    }

    final columns = [
      for (final c in cotizaciones)
        () {
          var total = 0.0;
          var missing = 0;
          for (final r in rows) {
            final v = r.subtotal[c.idNota!];
            if (v == null) {
              missing++;
            } else {
              total += v;
            }
          }
          return ComparisonColumn(
            cotizacion: c,
            total: total,
            missing: missing,
            complete: rows.isNotEmpty && missing == 0,
          );
        }(),
    ];

    ComparisonColumn? bestComplete;
    for (final col in columns) {
      if (!col.complete) continue;
      if (bestComplete == null || col.total < bestComplete.total) {
        bestComplete = col;
      }
    }

    final byId = {for (final c in cotizaciones) c.idNota!: c};
    final groupItems = <int, List<NotaItem>>{};
    final groupTotals = <int, double>{};
    final unquoted = <NotaItem>[];
    var combinedTotal = 0.0;
    for (final r in rows) {
      if (r.cheapest.isEmpty) {
        unquoted.add(r.item);
        continue;
      }
      // En un empate gana la primera cotización de la lista.
      final winner = ids.firstWhere(r.cheapest.contains);
      groupItems.putIfAbsent(winner, () => []).add(r.item);
      final value = r.subtotal[winner]!;
      groupTotals[winner] = (groupTotals[winner] ?? 0) + value;
      combinedTotal += value;
    }

    final combined = CombinedPlan(
      groups: [
        for (final id in ids)
          if (groupItems.containsKey(id))
            CombinedGroup(
              cotizacion: byId[id]!,
              items: groupItems[id]!,
              subtotal: groupTotals[id]!,
            ),
      ],
      total: combinedTotal,
      savings: bestComplete == null ? null : bestComplete.total - combinedTotal,
      unquoted: unquoted,
    );

    return CotizacionComparison._(
      rows: rows,
      columns: columns,
      bestCompleteId: bestComplete?.cotizacion.idNota,
      combined: combined,
      extras: extras,
    );
  }

  final List<ComparisonRow> rows;
  final List<ComparisonColumn> columns;

  /// La cotización completa más barata; nula si ninguna ofrece todo.
  final int? bestCompleteId;
  final CombinedPlan combined;

  /// Ítems de cotizaciones que no están en la lista.
  final List<ComparisonExtra> extras;

  /// Índice en [list] del ítem equivalente a [item]: por id y, si falta en
  /// alguno de los dos, por nombre normalizado.
  static int? _indexOf(List<NotaItem> list, NotaItem item) {
    final name = normalizeItemName(item.nombre);
    for (var i = 0; i < list.length; i++) {
      final other = list[i];
      if (other.id != null && item.id != null) {
        if (other.id == item.id) return i;
      } else if (normalizeItemName(other.nombre) == name) {
        return i;
      }
    }
    return null;
  }
}
