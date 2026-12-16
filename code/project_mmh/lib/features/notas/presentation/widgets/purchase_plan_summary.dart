import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/notas/presentation/widgets/comparison_table.dart';

/// Resumen del plan de compra: fecha, total, pospuestos y avisos de lo que
/// cambió en la lista o en las cotizaciones desde que se decidió.
class PurchasePlanSummary extends StatelessWidget {
  const PurchasePlanSummary({
    super.key,
    required this.decididoEn,
    required this.total,
    required this.postponed,
    required this.warnings,
  });

  final String? decididoEn;
  final double total;
  final int postponed;
  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dim = AppText.caption.copyWith(color: scheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader('Plan de compra'),
        if (decididoEn != null)
          Text(
            'Decidido el ${DateFormat('d MMM y', 'es_ES').format(DateTime.parse(decididoEn!))}',
            style: dim,
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Total del plan ${formatMoney(total)}',
          style: AppText.cardTitle.copyWith(color: scheme.primary),
        ),
        if (postponed > 0)
          Text(
            postponed == 1 ? '1 pospuesto' : '$postponed pospuestos',
            style: AppText.body.copyWith(color: scheme.onSurface),
          ),
        for (final w in warnings) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: scheme.error),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  w,
                  style: AppText.body.copyWith(color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
