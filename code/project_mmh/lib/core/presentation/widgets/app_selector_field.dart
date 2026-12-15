import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:project_mmh/core/presentation/widgets/app_selection_sheet.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';

/// Selector único de formularios: una fila "icono · etiqueta · valor ·
/// flechitas" que al tocarla abre `showAppSelectionSheet`. Es un campo de
/// `flutter_form_builder`: debe estar dentro de un `FormBuilder`, valida como
/// los demás campos y deja su valor en `formKey.currentState.value[name]`.
/// Con `enabled: false` se atenúa y muestra `disabledMessage` en lugar del
/// valor (p. ej. "Primero elige una clínica").
/// Depende de: flutter_form_builder, showAppSelectionSheet, tokens de tema.
class AppSelectorField<T> extends StatelessWidget {
  const AppSelectorField({
    super.key,
    required this.name,
    required this.label,
    required this.icon,
    required this.options,
    required this.labelOf,
    this.sublabelOf,
    this.initialValue,
    this.placeholder = 'Seleccionar',
    this.searchable = false,
    this.enabled = true,
    this.disabledMessage,
    this.noneLabel,
    this.validator,
    this.onChanged,
  });

  final String name;
  final String label;
  final IconData icon;
  final List<T> options;
  final String Function(T) labelOf;
  final String? Function(T)? sublabelOf;
  final T? initialValue;
  final String placeholder;
  final bool searchable;
  final bool enabled;
  final String? disabledMessage;

  /// Si no es nulo, la hoja ofrece primero esta opción (p. ej. "Ninguno"); al
  /// elegirla el valor queda en `null` y la fila la muestra en lugar del texto
  /// de ayuda.
  final String? noneLabel;
  final String? Function(T?)? validator;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return FormBuilderField<T>(
      name: name,
      initialValue: initialValue,
      validator: validator,
      onChanged: onChanged,
      enabled: enabled,
      builder: (field) {
        final scheme = Theme.of(context).colorScheme;
        final value = field.value;
        final muted = scheme.onSurface.withValues(alpha: AppOpacity.muted);
        final String shown;
        final bool isPlaceholder;
        if (!enabled) {
          shown = disabledMessage ?? placeholder;
          isPlaceholder = true;
        } else if (value == null) {
          shown = noneLabel ?? placeholder;
          isPlaceholder = true;
        } else {
          shown = labelOf(value);
          isPlaceholder = false;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap:
                  !enabled
                      ? null
                      : () async {
                        if (noneLabel == null) {
                          final picked = await showAppSelectionSheet<T>(
                            context,
                            title: label,
                            options: options,
                            labelOf: labelOf,
                            sublabelOf: sublabelOf,
                            selected: value,
                            searchable: searchable,
                          );
                          if (picked != null) field.didChange(picked);
                          return;
                        }
                        // Con "ninguno": la hoja elige por posición (0 =
                        // ninguno) porque `null` ya significa "cerró sin
                        // elegir".
                        final current =
                            value == null ? 0 : options.indexOf(value) + 1;
                        final index = await showAppSelectionSheet<int>(
                          context,
                          title: label,
                          options: List.generate(options.length + 1, (i) => i),
                          labelOf:
                              (i) =>
                                  i == 0 ? noneLabel! : labelOf(options[i - 1]),
                          sublabelOf:
                              sublabelOf == null
                                  ? null
                                  : (i) =>
                                      i == 0
                                          ? null
                                          : sublabelOf!(options[i - 1]),
                          selected: current,
                          searchable: searchable,
                        );
                        if (index == null) return;
                        field.didChange(index == 0 ? null : options[index - 1]);
                      },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      color: enabled ? scheme.primary : muted,
                      size: 22,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        label,
                        style: AppText.body.copyWith(
                          color: enabled ? null : muted,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        shown,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          color:
                              isPlaceholder
                                  ? muted
                                  : scheme.onSurface.withValues(
                                    alpha: AppOpacity.strong,
                                  ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Icon(
                      CupertinoIcons.chevron_up_chevron_down,
                      size: 14,
                      color: muted,
                    ),
                  ],
                ),
              ),
            ),
            if (field.errorText != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Text(
                  field.errorText!,
                  style: AppText.body.copyWith(color: scheme.error),
                ),
              ),
          ],
        );
      },
    );
  }
}
