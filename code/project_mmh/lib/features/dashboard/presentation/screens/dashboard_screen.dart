import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_error_view.dart';
import 'package:project_mmh/core/presentation/widgets/app_notice.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';
import 'package:project_mmh/features/backup/presentation/widgets/backup_reminder_card.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/dashboard/presentation/widgets/action_tile.dart';
import 'package:project_mmh/features/dashboard/presentation/widgets/clinics_horizontal_list.dart';
import 'package:project_mmh/features/dashboard/presentation/widgets/dashboard_stats.dart';
import 'package:project_mmh/features/dashboard/presentation/widgets/period_selector_trigger.dart';

/// Pantalla de inicio: periodo actual, clínicas, progreso de metas y accesos
/// directos. Cada bloque vive en su propio widget.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Listen to data
    final periodosAsync = ref.watch(periodosProvider);
    final selectedPeriodId = ref.watch(
      lastViewedPeriodIdProvider,
    ); // Persistent
    final selectedClinicId = ref.watch(activeClinicIdProvider); // Global
    final colorScheme = Theme.of(context).colorScheme;

    return AppScaffold(
      title: 'Inicio',
      showBack: false,
      slivers: [
        periodosAsync.when(
          data: (periodos) {
            if (periodos.isEmpty) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: AppEmptyState(
                  icon: CupertinoIcons.calendar,
                  title: 'No hay periodos configurados.',
                  action: AppButton.primary(
                    label: 'Configurar Clínicas',
                    onPressed: () => context.go('/settings/clinicas-metas'),
                  ),
                ),
              );
            }

            // Validate if selectedPeriodId exists in the list
            int? validPeriodId = selectedPeriodId;
            if (validPeriodId != null &&
                !periodos.any((p) => p.idPeriodo == validPeriodId)) {
              validPeriodId = null;
            }

            // Auto-select first period if none selected or invalid
            if (validPeriodId == null && periodos.isNotEmpty) {
              Future.microtask(() {
                ref
                    .read(lastViewedPeriodIdProvider.notifier)
                    .setPeriod(periodos.first.idPeriodo);
              });
            }

            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpacing.sm),

                    const BackupReminderCard(),

                    // Period Selector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Periodo Actual',
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface.withValues(
                              alpha: AppOpacity.strong,
                            ),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        PeriodSelectorTrigger(
                          periodos: periodos,
                          selectedPeriodId: validPeriodId,
                          onChanged: (p) {
                            ref
                                .read(lastViewedPeriodIdProvider.notifier)
                                .setPeriod(p.idPeriodo);
                            ref.read(activeClinicIdProvider.notifier).state =
                                null;
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    // Clinics Section
                    Text(
                      'Mis Clínicas',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ClinicsHorizontalList(periodId: validPeriodId),
                    const SizedBox(height: AppSpacing.xxl),

                    // Stats Content
                    if (selectedClinicId == null)
                      const AppEmptyState(
                        icon: CupertinoIcons.chart_bar_alt_fill,
                        title: 'Selecciona una clínica para ver el progreso.',
                      )
                    else
                      const DashboardStats(),

                    const SizedBox(height: AppSpacing.xxl),

                    // Quick Actions
                    Text(
                      'Accesos Directos',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ActionTile(
                      icon: CupertinoIcons.person_add,
                      label: 'Nuevo Paciente',
                      subtitle: 'Registrar paciente',
                      onPressed: () {
                        context.push('/patient-create');
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ActionTile(
                      icon: CupertinoIcons.heart_fill,
                      label: 'Agregar Tratamiento',
                      subtitle: 'Nuevo tratamiento',
                      onPressed: () {
                        final clinicasState = ref.read(clinicasProvider);

                        clinicasState.when(
                          data: (clinicas) {
                            if (clinicas.isEmpty) {
                              showAppNotice(
                                context,
                                title: 'Sin Clínicas',
                                message:
                                    'No se pueden crear tratamientos sin '
                                    'clínicas registradas. Por favor, registre '
                                    'una clínica primero en Configuración.',
                              );
                            } else {
                              context.push('/treatment-create');
                            }
                          },
                          loading: () => context.push('/treatment-create'),
                          error: (_, __) => context.push('/treatment-create'),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ActionTile(
                      icon: Icons.psychology_rounded,
                      label: 'Diagnóstico Pulpar',
                      subtitle: 'Asistente de diagnóstico',
                      onPressed: () {
                        context.push('/diagnosis');
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ActionTile(
                      icon: CupertinoIcons.pencil_outline,
                      label: 'Nota Rápida',
                      subtitle: 'Capturar una nota en segundos',
                      onPressed: () {
                        context.push('/notas/nueva');
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ActionTile(
                      icon: CupertinoIcons.folder,
                      label: 'Notas y Listas',
                      subtitle: 'Prepacientes, materiales y cotizaciones',
                      onPressed: () {
                        context.push('/notas');
                      },
                    ),
                    // Extra padding at the bottom for better scrolling
                    const SizedBox(height: AppSpacing.xxl + AppSpacing.lg),
                  ],
                ),
              ),
            );
          },
          loading:
              () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
          error:
              (e, s) => SliverFillRemaining(
                hasScrollBody: false,
                child: AppErrorView(
                  message: 'No se pudieron cargar los periodos.',
                  onRetry: () => ref.invalidate(periodosProvider),
                ),
              ),
        ),
      ],
    );
  }
}

// ─── Clinics Horizontal List ───────────────────────────────────────────────────
