import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
  final void Function(NotaItem item, Nota cotizacion)? onAssign;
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
            cell(_itemCell(context, r.item, dim)),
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
        defaultColumnWidth: const FixedColumnWidth(120),
        columnWidths: const {0: FixedColumnWidth(150)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [header, ...body, total],
      ),
    );
  }

  PlanEntry? _decision(NotaItem item) =>
      item.id == null ? null : decisions[item.id];

  Widget _itemCell(BuildContext context, NotaItem item, TextStyle dim) {
    final scheme = Theme.of(context).colorScheme;
    final postponed = _decision(item)?.estado == PlanEstado.pospuesto;
    final canDecide = item.id != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${item.nombre} ×${_qty(item.cantidad)}',
          style: AppText.body.copyWith(color: scheme.onSurface),
        ),
        if (canDecide && (onPostpone != null || onClear != null))
          InkWell(
            onTap:
                () => postponed ? onClear?.call(item) : onPostpone?.call(item),
            child: Text(
              postponed ? 'Pospuesto (quitar)' : 'No comprar ahora',
              style: dim.copyWith(color: scheme.primary),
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
    final value = row.subtotal[col.cotizacion.idNota!];
    final content = _price(
      context,
      value,
      row.cheapest.contains(col.cotizacion.idNota),
      chosen: chosen,
    );
    final tappable = value != null && row.item.id != null && onAssign != null;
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
      tappable
          ? InkWell(
            onTap:
                () =>
                    chosen
                        ? onClear?.call(row.item)
                        : onAssign!(row.item, col.cotizacion),
            child: child,
          )
          : child,
      align: Alignment.centerRight,
    );
  }

  Widget _price(
    BuildContext context,
    double? value,
    bool cheapest, {
    bool chosen = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (value == null) {
      return Text(
        '—',
        style: AppText.body.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    return Text(
      cheapest ? '${formatMoney(value)} *' : formatMoney(value),
      style: AppText.body.copyWith(
        fontWeight: cheapest || chosen ? FontWeight.w700 : FontWeight.w400,
        color: chosen ? scheme.onPrimaryContainer : scheme.onSurface,
      ),
    );
  }
}

/// Cantidad sin ceros de más (`2`, `1.5`).
String _qty(num n) => n == n.roundToDouble() ? n.toInt().toString() : '$n';
