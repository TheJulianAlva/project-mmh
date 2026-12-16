import 'package:flutter/material.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/notas/domain/cotizacion_comparison.dart';
import 'package:project_mmh/features/notas/presentation/widgets/comparison_table.dart';

/// Vista B del comparador: qué comprar a cada proveedor para pagar lo menos,
/// con el total y lo que se ahorra frente a la mejor cotización completa.
class CombinedView extends StatelessWidget {
  const CombinedView({super.key, required this.comparison});

  final CotizacionComparison comparison;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final combined = comparison.combined;
    final bestName =
        comparison.bestCompleteId == null
            ? null
            : comparison.columns
                .firstWhere(
                  (c) => c.cotizacion.idNota == comparison.bestCompleteId,
                )
                .cotizacion
                .proveedor;
    final dim = AppText.caption.copyWith(color: scheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in combined.groups) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        g.cotizacion.proveedor ?? '(Sin proveedor)',
                        style: AppText.cardTitle.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      formatMoney(g.subtotal),
                      style: AppText.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final i in g.items)
                  Text(
                    '${i.nombre} ×${i.cantidad % 1 == 0 ? i.cantidad.toInt() : i.cantidad}',
                    style: AppText.body.copyWith(color: scheme.onSurface),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (combined.unquoted.isNotEmpty) ...[
          Text(
            'Sin cotizar: ${combined.unquoted.map((i) => i.nombre).join(', ')}',
            style: dim,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          'Total ${formatMoney(combined.total)}',
          style: AppText.cardTitle.copyWith(color: scheme.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (combined.savings != null && bestName != null)
          Text(
            'Ahorras ${formatMoney(combined.savings!)} frente a $bestName',
            style: AppText.body.copyWith(color: scheme.onSurface),
          )
        else
          Text('Ningún proveedor ofrece todo.', style: dim),
      ],
    );
  }
}
