import 'package:project_mmh/core/utils/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_radii.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/widgets/clinicas_section.dart';

/// Agregar (`periodo` nulo) o editar un periodo. Rechaza nombres repetidos sin
/// importar mayúsculas.
Future<bool?> showPeriodoSheet(
  BuildContext context,
  WidgetRef ref, {
  Periodo? periodo,
}) {
  final existing =
      ref.read(periodosProvider).asData?.value ?? const <Periodo>[];
  return showAppFormSheet<bool>(
    context,
    title: periodo == null ? 'Nuevo Periodo' : 'Editar Periodo',
    initialValues: {if (periodo != null) 'nombre': periodo.nombrePeriodo},
    fields:
        (_) => AppTextField.singleLine(
          name: 'nombre',
          label: 'Nombre del Periodo',
          maxLength: kMaxNombrePeriodo,
          validator: (val) {
            final missing = requiredText(val);
            if (missing != null) return missing;
            if (existing.any(
              (p) =>
                  p.nombrePeriodo.toLowerCase() == val!.trim().toLowerCase() &&
                  p.idPeriodo != periodo?.idPeriodo,
            )) {
              return 'Este nombre ya existe';
            }
            return null;
          },
        ),
    onSubmit: (vals) async {
      final notifier = ref.read(periodosProvider.notifier);
      final nombre = (vals['nombre'] as String).trim();
      if (periodo == null) {
        await notifier.addPeriodo(nombre);
      } else {
        await notifier.updatePeriodo(periodo.idPeriodo!, nombre);
      }
      return true;
    },
  );
}

/// Un periodo desplegable con sus clínicas y las acciones de editar y
/// eliminar.
class PeriodoTile extends ConsumerWidget {
  const PeriodoTile({super.key, required this.periodo});

  final Periodo periodo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(
        periodo.nombrePeriodo,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.onSurface,
        ),
      ),
      leading: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: AppRadii.smAll,
        ),
        child: Icon(
          Icons.calendar_today,
          color: theme.colorScheme.onPrimaryContainer,
          size: 20,
        ),
      ),
      childrenPadding: const EdgeInsets.all(AppSpacing.lg),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            tooltip: 'Editar Periodo',
            onPressed: () => showPeriodoSheet(context, ref, periodo: periodo),
          ),
          IconButton(
            icon: const Icon(Icons.delete, size: 20),
            tooltip: 'Eliminar Periodo',
            onPressed: () async {
              final confirm = await showAppConfirm(
                context,
                title: 'Eliminar Periodo',
                message:
                    '¿Estás seguro? Esto eliminará todas las clínicas y metas asociadas.',
                confirmLabel: 'Eliminar',
                destructive: true,
              );
              if (confirm) {
                await ref
                    .read(periodosProvider.notifier)
                    .deletePeriodo(periodo.idPeriodo!);
              }
            },
          ),
        ],
      ),
      children: [ClinicasList(idPeriodo: periodo.idPeriodo!)],
    );
  }
}
