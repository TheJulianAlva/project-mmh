import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_error_view.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/clinic_palette.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';

/// Fila horizontal de clínicas del periodo; la tocada queda como clínica
/// activa, y si la activa ya no existe se activa la primera.
class ClinicsHorizontalList extends ConsumerWidget {
  final int? periodId;
  const ClinicsHorizontalList({super.key, required this.periodId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (periodId == null) {
      return const AppEmptyState(
        icon: CupertinoIcons.calendar,
        title: 'Selecciona un periodo',
      );
    }

    final clinicasAsync = ref.watch(clinicasByPeriodoProvider(periodId!));
    final selectedClinicId = ref.watch(activeClinicIdProvider);
    final scheme = Theme.of(context).colorScheme;

    return clinicasAsync.when(
      data: (clinicas) {
        if (clinicas.isEmpty) {
          return AppEmptyState(
            icon: CupertinoIcons.building_2_fill,
            title: 'No hay clínicas en este periodo',
            action: AppButton.text(
              label: 'Agregar Clínica',
              onPressed: () => context.go('/settings/clinicas-metas'),
            ),
          );
        }

        // Check if selected clinic still exists
        final isSelectedValid =
            selectedClinicId != null &&
            clinicas.any((c) => c.idClinica == selectedClinicId);

        // Auto-select first clinic if available and (none selected OR selected is invalid)
        if (!isSelectedValid && clinicas.isNotEmpty) {
          Future.microtask(() {
            ref.read(activeClinicIdProvider.notifier).state =
                clinicas.first.idClinica;
          });
        }

        return SizedBox(
          height: 160,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: clinicas.length,
            separatorBuilder:
                (context, index) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) {
              final clinica = clinicas[index];
              final isSelected = clinica.idClinica == selectedClinicId;

              final clinicColor = ClinicPalette.parse(clinica.color);

              return SizedBox(
                width: 180,
                child: AppCard(
                  padding: EdgeInsets.zero,
                  onTap: () {
                    ref.read(activeClinicIdProvider.notifier).state =
                        clinica.idClinica;
                  },
                  child: Container(
                    color: isSelected ? clinicColor : null,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.local_hospital,
                          color:
                              isSelected
                                  ? scheme.onPrimary
                                  : scheme.onSurface.withValues(
                                    alpha: AppOpacity.strong,
                                  ),
                          size: 28,
                        ),
                        const Spacer(),
                        Text(
                          clinica.nombreClinica,
                          style: Theme.of(
                            context,
                          ).textTheme.titleSmall?.copyWith(
                            color: isSelected ? scheme.onPrimary : null,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
      loading:
          () => const SizedBox(
            height: 100,
            child: Center(child: CircularProgressIndicator()),
          ),
      error:
          (e, s) => SizedBox(
            height: 120,
            child: AppErrorView(
              message: 'No se pudieron cargar las clínicas.',
              compact: true,
              onRetry:
                  () => ref.invalidate(clinicasByPeriodoProvider(periodId!)),
            ),
          ),
    );
  }
}

// ─── Dashboard Stats (Progress Bars) ───────────────────────────────────────────
