import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_error_view.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_radii.dart';
import 'package:project_mmh/core/theme/app_semantic_colors.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:project_mmh/features/dashboard/presentation/widgets/gradient_progress_bar.dart';

/// Tarjeta "Progreso de Metas" de la clínica activa.
class DashboardStats extends ConsumerWidget {
  const DashboardStats({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return statsAsync.when(
      data: (objetivos) {
        if (objetivos.isEmpty) {
          return const AppEmptyState(
            icon: CupertinoIcons.chart_bar_alt_fill,
            title: 'No hay metas definidas para esta clínica.',
          );
        }

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(
                        alpha: AppOpacity.subtle,
                      ),
                      borderRadius: AppRadii.smAll,
                    ),
                    child: Icon(
                      CupertinoIcons.chart_bar_alt_fill,
                      color: colorScheme.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Progreso de Metas',
                    style: AppText.cardTitle.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              ...objetivos.map((obj) {
                final progress =
                    obj.cantidadMeta > 0
                        ? (obj.cantidadActual / obj.cantidadMeta).clamp(
                          0.0,
                          1.0,
                        )
                        : 0.0;
                final progressColor = _getProgressColor(context, progress);
                final isComplete = progress >= 1.0;

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              obj.nombreTratamiento,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          if (isComplete)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: context.semantic.success.withValues(
                                  alpha: AppOpacity.subtle,
                                ),
                                borderRadius: AppRadii.smAll,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.checkmark_alt,
                                    color: context.semantic.success,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${obj.cantidadActual}/${obj.cantidadMeta}',
                                    style: AppText.caption.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      fontWeight: FontWeight.w700,
                                      color: context.semantic.success,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Text(
                              '${obj.cantidadActual} / ${obj.cantidadMeta}',
                              style: AppText.caption.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface.withValues(
                                  alpha: AppOpacity.strong,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      GradientProgressBar(
                        progress: progress,
                        color: progressColor,
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
      loading:
          () => const AppCard(
            child: SizedBox(
              height: 250,
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SkeletonBar(width: 120, height: 20),
                  SizedBox(height: AppSpacing.lg),
                  _SkeletonBar(height: 16),
                  SizedBox(height: AppSpacing.sm),
                  _SkeletonBar(height: 8),
                  SizedBox(height: AppSpacing.lg),
                  _SkeletonBar(height: 16),
                  SizedBox(height: AppSpacing.sm),
                  _SkeletonBar(height: 8),
                ],
              ),
            ),
          ),
      error:
          (e, s) => AppErrorView(
            message: 'No se pudieron cargar las estadísticas.',
            compact: true,
            onRetry: () => ref.invalidate(dashboardStatsProvider),
          ),
    );
  }

  Color _getProgressColor(BuildContext context, double progress) {
    final s = context.semantic;
    if (progress >= 1.0) return s.success;
    if (progress >= 0.5) return s.warning;
    return s.info;
  }
}

/// Barra gris de relleno mientras cargan las metas.
class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({this.width = double.infinity, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.onSurface.withValues(alpha: AppOpacity.hairline),
        borderRadius: AppRadii.smAll,
      ),
    );
  }
}
