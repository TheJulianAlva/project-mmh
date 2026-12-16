import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:project_mmh/core/presentation/widgets/app_selection_sheet.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_radii.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/notas/domain/cotizacion_comparison.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';

/// `$1,234.50`-style amount used across the comparator.
String formatMoney(double value) => '\$${value.toStringAsFixed(2)}';

String _missingLabel(int n) => n == 1 ? 'falta 1 ítem' : 'faltan $n ítems';

/// Vista principal del comparador: ítems en renglones, proveedores en
/// columnas, lo más barato de cada renglón con `*` y el total al pie.
class ComparisonTable extends StatelessWidget {
  const ComparisonTable({
    super.key,
    required this.comparison,
    this.decisions = const {},
    this.onAssign,
    this.onPostpone,
    this.onClear,
  });

  final CotizacionComparison comparison;

  /// Decisiones vigentes del plan por id de ítem (solo las que siguen siendo
  /// válidas).
  final Map<String, PlanEntry> decisions;

  /// Asigna el ítem al proveedor de esa columna.
  /// `idOferta` nulo = la oferta más barata del proveedor.
  final void Function(NotaItem item, Nota cotizacion, {String? idOferta})?
  onAssign;
  final ValueChanged<NotaItem>? onPostpone;

  /// Quita la decisión del ítem.
  final ValueChanged<NotaItem>? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dim = AppText.caption.copyWith(color: scheme.onSurfaceVariant);
    Widget cell(Widget child, {Alignment align = Alignment.centerLeft}) =>
        Container(
          alignment: align,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          child: child,
        );
    final cols = comparison.columns;

    final header = TableRow(
      children: [
        cell(const SizedBox.shrink()),
        for (final c in cols)
          cell(
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  c.cotizacion.proveedor ?? '(Sin proveedor)',
                  textAlign: TextAlign.end,
                  style: AppText.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  DateFormat(
                    'd MMM y',
                    'es_ES',
                  ).format(DateTime.parse(c.cotizacion.fecha)),
                  style: dim,
                ),
              ],
            ),
            align: Alignment.centerRight,
          ),
      ],
    );

    final body = [
      for (final r in comparison.rows)
        TableRow(
          children: [
            cell(_itemCell(context, r, dim)),
            for (final c in cols)
              _priceCell(
                context,
                r,
                c,
                cell: cell,
                chosen: _decision(r.item)?.idCotizacion == c.cotizacion.idNota,
              ),
          ],
        ),
    ];

    final total = TableRow(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      children: [
        cell(
          Text(
            'Total',
            style: AppText.body.copyWith(
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ),
        for (final c in cols)
          cell(
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatMoney(c.total),
                  style: AppText.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color:
                        c.cotizacion.idNota == comparison.bestCompleteId
                            ? scheme.primary
                            : scheme.onSurface,
                  ),
                ),
                if (!c.complete) Text(_missingLabel(c.missing), style: dim),
              ],
            ),
            align: Alignment.centerRight,
          ),
      ],
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const FixedColumnWidth(136),
        columnWidths: const {0: FixedColumnWidth(176)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [header, ...body, total],
      ),
    );
  }

  PlanEntry? _decision(NotaItem item) =>
      item.id == null ? null : decisions[item.id];

  /// Selector «Comprar / Después» del renglón. Sin elegir = sin decidir.
  Widget _itemCell(BuildContext context, ComparisonRow row, TextStyle dim) {
    final item = row.item;
    final scheme = Theme.of(context).colorScheme;
    final entry = _decision(item);
    final canDecide =
        item.id != null && (onPostpone != null || onClear != null);
    final cheapestId = row.cheapest.isEmpty ? null : row.cheapest.first;
    final cheapestCol = comparison.columns.where(
      (c) => c.cotizacion.idNota == cheapestId,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${item.nombre} ×${_qty(item.cantidad)}',
          style: AppText.body.copyWith(color: scheme.onSurface),
        ),
        if (canDecide)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SegmentedButton<bool>(
                key: Key('decision-${item.id}'),
                emptySelectionAllowed: true,
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: const [
                  ButtonSegment(value: false, label: Text('Comprar')),
                  ButtonSegment(value: true, label: Text('Después')),
                ],
                selected: {
                  if (entry?.estado == PlanEstado.asignado) false,
                  if (entry?.estado == PlanEstado.pospuesto) true,
                },
                onSelectionChanged: (v) {
                  if (v.isEmpty) {
                    onClear?.call(item);
                  } else if (v.first) {
                    onPostpone?.call(item);
                  } else if (cheapestCol.isNotEmpty) {
                    onAssign?.call(item, cheapestCol.first.cotizacion);
                  }
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _priceCell(
    BuildContext context,
    ComparisonRow row,
    ComparisonColumn col, {
    required Widget Function(Widget, {Alignment align}) cell,
    required bool chosen,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final idCot = col.cotizacion.idNota!;
    final decision = _decision(row.item);
    final value =
        chosen
            ? row.subtotalFor(idCot, decision?.idOferta)
            : row.subtotal[idCot];
    final multi = (row.offers[idCot]?.length ?? 0) > 1;
    final postponed = decision?.estado == PlanEstado.pospuesto;
    final content = _price(
      context,
      value,
      row.cheapest.contains(idCot),
      chosen: chosen,
      dropdown: multi,
    );
    final canDecide = value != null && row.item.id != null && onAssign != null;
    final child =
        chosen
            ? DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: AppRadii.mdAll,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: content,
              ),
            )
            : content;
    return cell(
      Opacity(
        opacity: postponed ? AppOpacity.muted : 1,
        child:
            canDecide
                ? InkWell(
                  onTap:
                      multi
                          ? () =>
                              _pickOffer(context, row, col, decision, chosen)
                          : () =>
                              chosen
                                  ? onClear?.call(row.item)
                                  : onAssign!(row.item, col.cotizacion),
                  child: child,
                )
                : child,
      ),
      align: Alignment.centerRight,
    );
  }

  /// Hoja para elegir la oferta de un proveedor con más de una.
  Future<void> _pickOffer(
    BuildContext context,
    ComparisonRow row,
    ComparisonColumn col,
    PlanEntry? decision,
    bool chosen,
  ) async {
    final offers = row.offers[col.cotizacion.idNota!]!;
    final choices = [
      const _OfferChoice(_cheapestId, 'La más barata'),
      for (var i = 0; i < offers.length; i++)
        _OfferChoice(
          offers[i].id,
          offers[i].etiqueta ?? 'Precio principal',
          '${formatMoney(offers[i].subtotal)}${i == 0 ? ' · más barata' : ''}',
        ),
      if (chosen) const _OfferChoice(_clearId, 'Quitar del plan'),
    ];
    final selected =
        !chosen
            ? null
            : choices.firstWhere(
              (c) => c.id == decision?.idOferta,
              orElse: () => choices.first,
            );
    final pick = await showAppSelectionSheet<_OfferChoice>(
      context,
      title: col.cotizacion.proveedor ?? '(Sin proveedor)',
      options: choices,
      labelOf: (c) => c.label,
      sublabelOf: (c) => c.sublabel,
      selected: selected,
    );
    if (pick == null) return;
    if (pick.id == _clearId) {
      onClear?.call(row.item);
    } else {
      onAssign!(
        row.item,
        col.cotizacion,
        idOferta: pick.id == _cheapestId ? null : pick.id,
      );
    }
  }

  Widget _price(
    BuildContext context,
    double? value,
    bool cheapest, {
    bool chosen = false,
    bool dropdown = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (value == null) {
      return Text(
        '—',
        style: AppText.body.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    final text = Text(
      cheapest ? '${formatMoney(value)} *' : formatMoney(value),
      style: AppText.body.copyWith(
        fontWeight: cheapest || chosen ? FontWeight.w700 : FontWeight.w400,
        color: chosen ? scheme.onPrimaryContainer : scheme.onSurface,
      ),
    );
    if (!dropdown) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: text),
        Icon(
          Icons.arrow_drop_down,
          size: 20,
          color: chosen ? scheme.onPrimaryContainer : scheme.onSurface,
        ),
      ],
    );
  }
}

const _cheapestId = '__cheapest';
const _clearId = '__clear';

/// Opción del menú de ofertas; se compara por id.
class _OfferChoice {
  const _OfferChoice(this.id, this.label, [this.sublabel]);

  final String id;
  final String label;
  final String? sublabel;

  @override
  bool operator ==(Object other) => other is _OfferChoice && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Cantidad sin ceros de más (`2`, `1.5`).
String _qty(num n) => n == n.roundToDouble() ? n.toInt().toString() : '$n';
