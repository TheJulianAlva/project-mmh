import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:project_mmh/core/presentation/widgets/app_selection_sheet.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_radii.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';

/// Botón con el periodo actual; al tocarlo abre la hoja de selección de
/// periodo.
class PeriodSelectorTrigger extends StatelessWidget {
  final List<Periodo> periodos;
  final int? selectedPeriodId;

  /// Se llama solo cuando se elige un periodo distinto del actual.
  final ValueChanged<Periodo> onChanged;

  const PeriodSelectorTrigger({
    super.key,
    required this.periodos,
    this.selectedPeriodId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Periodo? selectedPeriod;

    if (periodos.isNotEmpty) {
      try {
        selectedPeriod = periodos.firstWhere(
          (p) => p.idPeriodo == selectedPeriodId,
        );
      } catch (_) {
        selectedPeriod = periodos.first;
      }
    }

    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () async {
        final picked = await showAppSelectionSheet<Periodo>(
          context,
          title: 'Periodo Académico',
          options: periodos,
          labelOf: (p) => p.nombrePeriodo,
          selected: selectedPeriod,
        );
        if (picked != null && picked.idPeriodo != selectedPeriod?.idPeriodo) {
          onChanged(picked);
        }
      },
      borderRadius: AppRadii.pillAll,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colorScheme.primary.withValues(alpha: AppOpacity.hairline),
          borderRadius: AppRadii.pillAll,
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: AppOpacity.subtle),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.calendar, color: colorScheme.primary, size: 16),
            const SizedBox(width: AppSpacing.sm),
            Text(
              selectedPeriod?.nombrePeriodo ?? 'Seleccionar',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              CupertinoIcons.chevron_down,
              color: colorScheme.primary,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Action Tile (premium list-style buttons) ──────────────────────────────────
