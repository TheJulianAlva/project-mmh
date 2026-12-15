import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_error_view.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/widgets/periodos_section.dart';

/// Gestión académica: periodos, sus clínicas y las metas de cada clínica. La
/// pantalla solo arma la lista; cada sección vive en su propio archivo.
class ClinicasMetasScreen extends ConsumerWidget {
  const ClinicasMetasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periodosAsync = ref.watch(periodosProvider);

    return AppScaffold(
      title: 'Gestión Académica',
      actions: [
        AppButton.text(
          label: 'Añadir',
          onPressed: () => showPeriodoSheet(context, ref),
        ),
      ],
      slivers: [
        periodosAsync.when(
          data: (periodos) {
            if (periodos.isEmpty) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: AppEmptyState(
                  icon: Icons.calendar_today,
                  title: 'No hay periodos registrados',
                  action: AppButton.primary(
                    label: 'Agregar Periodo',
                    onPressed: () => showPeriodoSheet(context, ref),
                  ),
                ),
              );
            }
            return SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final periodo = periodos[index];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: PeriodoTile(periodo: periodo),
                  ),
                );
              }, childCount: periodos.length),
            );
          },
          loading:
              () => const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              ),
          error:
              (err, stack) => SliverFillRemaining(
                child: AppErrorView(
                  message: 'No se pudieron cargar los periodos.',
                  onRetry: () => ref.invalidate(periodosProvider),
                ),
              ),
        ),
        const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
      ],
    );
  }
}
