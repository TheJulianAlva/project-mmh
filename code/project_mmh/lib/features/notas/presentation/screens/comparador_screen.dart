import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/notas/domain/cotizacion_comparison.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/widgets/combined_view.dart';
import 'package:project_mmh/features/notas/presentation/widgets/comparison_table.dart';
import 'package:project_mmh/features/notas/presentation/widgets/purchase_plan_summary.dart';

/// Compara las cotizaciones de una lista: tabla de ítems por proveedor y, con
/// un botón, la mejor combinación de compra.
class ComparadorScreen extends ConsumerStatefulWidget {
  const ComparadorScreen({super.key, required this.listaId});

  final int listaId;

  @override
  ConsumerState<ComparadorScreen> createState() => _ComparadorScreenState();
}

class _ComparadorScreenState extends ConsumerState<ComparadorScreen> {
  bool _combined = false;

  /// Guarda la decisión de un ítem. La fecha es la de la primera decisión.
  Future<void> _decide(PurchasePlan plan, PlanEntry entry) => _save(
    plan.withEntry(
      entry,
      decididoEn: plan.decididoEn ?? DateTime.now().toIso8601String(),
    ),
  );

  Future<void> _save(PurchasePlan plan) async {
    try {
      await ref.read(notasProvider.notifier).savePlan(widget.listaId, plan);
    } catch (e) {
      if (mounted) showAppError(context, e, accion: 'guardar el plan');
    }
  }

  @override
  Widget build(BuildContext context) {
    final listaId = widget.listaId;
    return AppAsyncDetail<Nota>(
      value: ref.watch(notaByIdProvider(listaId)),
      title: 'Comparar cotizaciones',
      notFoundMessage: 'Lista no encontrada.',
      onRetry: () => ref.invalidate(notaByIdProvider(listaId)),
      builder: (context, lista) {
        final cotizaciones = ref.watch(cotizacionesDeListaProvider(listaId));
        if (cotizaciones.length < 2) {
          return const AppScaffold(
            title: 'Comparar cotizaciones',
            body: AppEmptyState(
              icon: Icons.compare_arrows,
              title: 'Necesitas al menos 2 cotizaciones para comparar.',
            ),
          );
        }
        final comparison = CotizacionComparison.build(
          lista: lista,
          cotizaciones: cotizaciones,
        );
        final plan = lista.plan;
        final ids = {for (final c in cotizaciones) c.idNota!};
        final diff = plan.diff(items: lista.items, idsCotizaciones: ids);
        final lost = {for (final e in diff.cotizacionPerdida) e.idItem};
        // Decisiones vigentes: sin las de ítems que ya no están ni las de una
        // cotización que ya no existe.
        final present = {
          for (final i in lista.items)
            if (i.id != null) i.id!,
        };
        final decisions = {
          for (final e in plan.entries)
            if (present.contains(e.idItem) && !lost.contains(e.idItem))
              e.idItem: e,
        };
        final postponed = decisions.values.where(
          (e) => e.estado == PlanEstado.pospuesto,
        );
        var planTotal = 0.0;
        for (final r in comparison.rows) {
          final d = r.item.id == null ? null : decisions[r.item.id];
          if (d?.estado == PlanEstado.asignado) {
            planTotal += r.subtotalFor(d!.idCotizacion!, d.idOferta) ?? 0;
          }
        }
        final names = {
          for (final c in cotizaciones)
            for (final i in c.items)
              if (i.id != null) i.id!: i.nombre,
        };
        final warnings = [
          if (!plan.isEmpty) ...[
            for (final i in diff.sinDecidir) 'Este plan no incluye ${i.nombre}',
            // Sin ninguna cotización que conserve su nombre no hay qué decir.
            for (final e in diff.sobrantes)
              if (names.containsKey(e.idItem))
                '${names[e.idItem]} ya no está en la lista',
            for (final e in diff.cotizacionPerdida)
              'La cotización de ${e.proveedor ?? 'un proveedor'} ya no existe',
          ],
        ];
        return AppScaffold(
          title: 'Comparar cotizaciones',
          body: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppButton.secondary(
                  label: _combined ? 'Ver tabla' : 'Ver mejor combinación',
                  icon: _combined ? Icons.table_chart_outlined : Icons.savings,
                  onPressed: () => setState(() => _combined = !_combined),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (_combined)
                  CombinedView(comparison: comparison)
                else
                  ComparisonTable(
                    comparison: comparison,
                    decisions: decisions,
                    onAssign:
                        (item, cot, {idOferta}) => _decide(
                          plan,
                          PlanEntry(
                            idItem: item.id!,
                            idCotizacion: cot.idNota,
                            proveedor: cot.proveedor,
                            idOferta: idOferta,
                            estado: PlanEstado.asignado,
                          ),
                        ),
                    onPostpone:
                        (item) => _decide(
                          plan,
                          PlanEntry(
                            idItem: item.id!,
                            estado: PlanEstado.pospuesto,
                          ),
                        ),
                    onClear: (item) => _save(plan.withoutEntry(item.id!)),
                  ),
                if (comparison.extras.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const AppSectionHeader('Fuera de la lista'),
                  for (final e in comparison.extras)
                    Text(
                      '${e.item.nombre} · ${e.cotizacion.proveedor ?? '(Sin proveedor)'}',
                    ),
                ],
                if (!_combined && !plan.isEmpty) ...[
                  PurchasePlanSummary(
                    decididoEn: plan.decididoEn,
                    total: planTotal,
                    postponed: postponed.length,
                    warnings: warnings,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
