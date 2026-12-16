import 'package:project_mmh/core/utils/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_entity_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_error_view.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/clinic_palette.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/widgets/color_picker_field.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/widgets/objetivos_dialog.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/widgets/weekly_schedule_picker.dart';

/// Agregar (`clinica` nula) o editar una clínica del periodo. [existing] son
/// las clínicas del periodo, para rechazar nombres repetidos.
Future<bool?> showClinicaSheet(
  BuildContext context,
  WidgetRef ref, {
  required int idPeriodo,
  required List<Clinica> existing,
  Clinica? clinica,
}) {
  return showAppFormSheet<bool>(
    context,
    title: clinica == null ? 'Nueva Clínica' : 'Editar Clínica',
    initialValues: {
      if (clinica != null) ...{
        'nombre': clinica.nombreClinica,
        'color': clinica.color,
        'horarios': clinica.horarios,
      },
    },
    fields:
        (_) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField.singleLine(
              name: 'nombre',
              label: 'Nombre Clínica',
              maxLength: 30,
              validator: (val) {
                final missing = requiredText(val);
                if (missing != null) return missing;
                if (existing.any(
                  (c) =>
                      c.nombreClinica.toLowerCase() ==
                          val!.trim().toLowerCase() &&
                      c.idClinica != clinica?.idClinica,
                )) {
                  return 'Este nombre ya existe';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            ColorPickerField(
              name: 'color',
              initialValue: clinica?.color ?? '#007AFF',
              label: 'Color',
            ),
            const SizedBox(height: AppSpacing.lg),
            WeeklySchedulePicker(
              name: 'horarios',
              initialValue: clinica?.horarios,
              label: 'Horarios',
            ),
          ],
        ),
    onSubmit: (vals) async {
      final notifier = ref.read(clinicasByPeriodoProvider(idPeriodo).notifier);
      if (clinica == null) {
        await notifier.addClinica(
          nombre: (vals['nombre'] as String).trim(),
          color: vals['color'] ?? '#007AFF',
          horarios: vals['horarios'] ?? '',
        );
      } else {
        await notifier.updateClinica(
          clinica.copyWith(
            nombreClinica: (vals['nombre'] as String).trim(),
            color: vals['color'] ?? clinica.color,
            horarios: vals['horarios'] ?? '',
          ),
        );
      }
      return true;
    },
  );
}

class ClinicasList extends ConsumerWidget {
  final int idPeriodo;
  const ClinicasList({super.key, required this.idPeriodo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clinicasAsync = ref.watch(clinicasByPeriodoProvider(idPeriodo));
    final theme = Theme.of(context);

    return clinicasAsync.when(
      data: (clinicas) {
        if (clinicas.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Column(
              children: [
                Text(
                  'No hay clínicas registradas.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(
                      alpha: AppOpacity.muted,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton.secondary(
                  icon: Icons.add,
                  label: 'Agregar Clínica',
                  onPressed:
                      () => showClinicaSheet(
                        context,
                        ref,
                        idPeriodo: idPeriodo,
                        existing: clinicas,
                      ),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            ...clinicas.map((clinica) {
              final clinicColor = ClinicPalette.parse(clinica.color);
              final hasHorarios =
                  clinica.horarios != null && clinica.horarios!.isNotEmpty;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: AppEntityCard(
                  title: clinica.nombreClinica,
                  onTap:
                      () => showObjetivosSheet(
                        context,
                        idClinica: clinica.idClinica!,
                        nombreClinica: clinica.nombreClinica,
                      ),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: clinicColor.withValues(alpha: AppOpacity.subtle),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.local_hospital, color: clinicColor),
                  ),
                  trailing: IconButton(
                    icon: Icon(
                      Icons.more_horiz,
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: AppOpacity.muted,
                      ),
                    ),
                    onPressed:
                        () => _showClinicOptions(
                          context,
                          ref,
                          clinica,
                          clinicas,
                          idPeriodo,
                        ),
                  ),
                  child:
                      hasHorarios
                          ? Row(
                            children: [
                              Icon(
                                Icons.schedule,
                                size: 14,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: AppOpacity.muted,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  clinica.horarios!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: AppOpacity.muted),
                                  ),
                                ),
                              ),
                            ],
                          )
                          : const SizedBox.shrink(),
                ),
              );
            }),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: AppButton.secondary(
                icon: Icons.add,
                label: 'Agregar Clínica',
                onPressed:
                    () => showClinicaSheet(
                      context,
                      ref,
                      idPeriodo: idPeriodo,
                      existing: clinicas,
                    ),
              ),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (e, s) => const AppErrorView(
            message: 'No se pudieron cargar las clínicas.',
            compact: true,
          ),
    );
  }

  void _showClinicOptions(
    BuildContext context,
    WidgetRef ref,
    Clinica clinica,
    List<Clinica> clinicas,
    int idPeriodo,
  ) {
    showAppSheet<void>(
      context,
      title: clinica.nombreClinica,
      builder:
          (sheetContext) => Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Selecciona una opción'),
                const SizedBox(height: AppSpacing.md),
                AppButton.secondary(
                  icon: Icons.edit,
                  label: 'Editar',
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    showClinicaSheet(
                      context,
                      ref,
                      idPeriodo: idPeriodo,
                      existing: clinicas,
                      clinica: clinica,
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton.destructive(
                  icon: Icons.delete,
                  label: 'Eliminar',
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    final confirm = await showAppConfirm(
                      context,
                      title: 'Eliminar Clínica',
                      message:
                          '¿Estás seguro? Esto eliminará todos los objetivos de esta clínica.',
                      confirmLabel: 'Eliminar',
                      destructive: true,
                    );
                    if (confirm) {
                      await ref
                          .read(clinicasByPeriodoProvider(idPeriodo).notifier)
                          .deleteClinica(clinica.idClinica!);
                    }
                  },
                ),
              ],
            ),
          ),
    );
  }
}
