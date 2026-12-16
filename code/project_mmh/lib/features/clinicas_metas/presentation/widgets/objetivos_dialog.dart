import 'package:project_mmh/core/utils/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_error_view.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/objetivos_providers.dart';

/// Abre la hoja con las metas (objetivos) de una clínica.
void showObjetivosSheet(
  BuildContext context, {
  required int idClinica,
  required String nombreClinica,
}) {
  showAppSheet<void>(
    context,
    title: 'Metas: $nombreClinica',
    builder:
        (_) =>
            ObjetivosDialog(idClinica: idClinica, nombreClinica: nombreClinica),
  );
}

/// Agregar (`objetivo` nulo) o editar una meta de la clínica.
Future<bool?> showObjetivoSheet(
  BuildContext context,
  WidgetRef ref, {
  required int idClinica,
  Objetivo? objetivo,
}) {
  return showAppFormSheet<bool>(
    context,
    title: objetivo == null ? 'Nueva Meta' : 'Editar Meta',
    initialValues: {
      if (objetivo != null) ...{
        'nombre': objetivo.nombreTratamiento,
        'meta': objetivo.cantidadMeta.toString(),
      },
    },
    fields:
        (_) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField.singleLine(
              name: 'nombre',
              label: 'Tratamiento',
              maxLength: 30,
              validator: requiredText,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField.number(
              name: 'meta',
              label: 'Cantidad Meta',
              validator: (val) {
                final missing = requiredText(val);
                if (missing != null) return missing;
                final number = int.tryParse(val!.trim());
                if (number == null || number <= 0) return 'Válido > 0';
                return null;
              },
            ),
          ],
        ),
    onSubmit: (vals) async {
      final notifier = ref.read(objetivosByClinicaProvider(idClinica).notifier);
      if (objetivo == null) {
        await notifier.addObjetivo(
          nombreTratamiento: (vals['nombre'] as String).trim(),
          cantidadMeta: int.parse(vals['meta']),
        );
      } else {
        await notifier.updateObjetivo(
          objetivo.copyWith(
            nombreTratamiento: (vals['nombre'] as String).trim(),
            cantidadMeta: int.parse(vals['meta']),
          ),
        );
      }
      return true;
    },
  );
}

class ObjetivosDialog extends ConsumerWidget {
  final int idClinica;
  final String nombreClinica;

  const ObjetivosDialog({
    super.key,
    required this.idClinica,
    required this.nombreClinica,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final objetivosAsync = ref.watch(objetivosByClinicaProvider(idClinica));
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 300,
            child: objetivosAsync.when(
              data: (objetivos) {
                if (objetivos.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        'No hay metas definidas. ¡Agrega una!',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  itemCount: objetivos.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (ctx, i) {
                    final obj = objetivos[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        obj.nombreTratamiento,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text('Meta: ${obj.cantidadMeta}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${obj.cantidadActual} / ${obj.cantidadMeta}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 20),
                            onPressed:
                                () => showObjetivoSheet(
                                  context,
                                  ref,
                                  idClinica: idClinica,
                                  objetivo: obj,
                                ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.delete,
                              size: 20,
                              color: theme.colorScheme.error,
                            ),
                            onPressed:
                                () => _confirmDeleteObjetivo(
                                  context,
                                  ref,
                                  idClinica,
                                  obj,
                                ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading:
                  () => const SizedBox(
                    height: 100,
                    child: Center(child: CircularProgressIndicator()),
                  ),
              error:
                  (e, s) => const SizedBox(
                    height: 100,
                    child: AppErrorView(
                      message: 'No se pudieron cargar los objetivos.',
                      compact: true,
                    ),
                  ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton.text(
                label: 'Cerrar',
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppButton.primary(
                label: 'Agregar Meta',
                onPressed:
                    () => showObjetivoSheet(context, ref, idClinica: idClinica),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteObjetivo(
    BuildContext context,
    WidgetRef ref,
    int idClinica,
    Objetivo obj,
  ) async {
    final confirmed = await showAppConfirm(
      context,
      title: '¿Eliminar objetivo?',
      message:
          'Se eliminará "${obj.nombreTratamiento}". Los tratamientos ya '
          'registrados para este objetivo se conservarán, pero perderán el '
          'vínculo y su aporte al progreso.',
      confirmLabel: 'Eliminar',
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await ref
          .read(objetivosByClinicaProvider(idClinica).notifier)
          .deleteObjetivo(obj.idObjetivo!);
    } catch (e) {
      if (context.mounted) {
        showAppError(context, e, accion: 'eliminar el objetivo');
      }
    }
  }
}
