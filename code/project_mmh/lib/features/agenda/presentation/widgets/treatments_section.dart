import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_selector_field.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/appointment_drafts.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/grouped_rows.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';

/// Lista de tratamientos a registrar (objetivo + nombre), todos con el mismo
/// paciente, clínica y sesiones. Siempre hay al menos uno; el primero no se
/// puede quitar. Solo dibuja: la pantalla guarda los borradores y reacciona a
/// los avisos.
class TreatmentsSection extends StatelessWidget {
  const TreatmentsSection({
    super.key,
    required this.drafts,
    required this.objetivos,
    required this.onAdd,
    required this.onRemove,
    required this.onObjetivoChanged,
  });

  final List<TreatmentDraft> drafts;
  final List<Objetivo> objetivos;
  final VoidCallback onAdd;
  final ValueChanged<TreatmentDraft> onRemove;
  final void Function(TreatmentDraft draft, Objetivo? objetivo)
  onObjetivoChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < drafts.length; i++)
          Padding(
            key: ValueKey(drafts[i].key),
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: GroupedSection(
              children: [
                if (drafts.length > 1) ...[
                  GroupedHeaderRow(
                    title: 'Tratamiento ${i + 1}',
                    onRemove: i > 0 ? () => onRemove(drafts[i]) : null,
                  ),
                  const GroupedDivider(),
                ],
                AppSelectorField<Objetivo>(
                  name: 'objetivo_${drafts[i].key}',
                  label: 'Objetivo',
                  icon: CupertinoIcons.scope,
                  options: objetivos,
                  labelOf: (o) => o.nombreTratamiento,
                  initialValue: drafts[i].objetivo,
                  noneLabel: 'Ninguno (Personalizado)',
                  onChanged: (o) => onObjetivoChanged(drafts[i], o),
                ),
                const GroupedDivider(),
                _NameRow(draft: drafts[i]),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        AppButton.primary(
          icon: CupertinoIcons.add,
          label: 'Agregar otro tratamiento',
          onPressed: onAdd,
        ),
      ],
    );
  }
}

class _NameRow extends StatelessWidget {
  const _NameRow({required this.draft});

  final TreatmentDraft draft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Icon(
            CupertinoIcons.doc_text_fill,
            color: theme.colorScheme.primary,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 80,
            child: Text('Nombre', style: theme.textTheme.bodyLarge),
          ),
          Expanded(
            child: TextField(
              controller: draft.nombre,
              textAlign: TextAlign.end,
              maxLength: kMaxNombreTratamiento,
              onChanged: (_) => AppFormScope.of(context).markChanged(),
              decoration: InputDecoration(
                hintText: 'Ej. Endodoncia',
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(
                    alpha: AppOpacity.muted,
                  ),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.zero,
                filled: false,
              ),
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
