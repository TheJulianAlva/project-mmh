import 'package:flutter/cupertino.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:intl/intl.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_date_time_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/appointment_drafts.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/grouped_rows.dart';

/// Planificación de sesiones: la inicial (campos `fecha_inicio` y `fecha_fin`
/// del formulario) y las adicionales, con su botón para agregar. Solo dibuja:
/// la pantalla guarda los borradores.
class SessionsSection extends StatelessWidget {
  const SessionsSection({
    super.key,
    required this.initialDate,
    required this.additional,
    required this.onAdd,
    required this.onRemove,
    required this.onChanged,
  });

  final DateTime? initialDate;
  final List<SessionDraft> additional;

  /// Pide agregar una sesión; recibe el inicio de la sesión inicial, desde el
  /// que se calcula la fecha de la nueva.
  final ValueChanged<DateTime> onAdd;
  final ValueChanged<SessionDraft> onRemove;

  /// Se llama cuando cambia la fecha de una sesión adicional.
  final VoidCallback onChanged;

  static DateFormat _full() => DateFormat('EEE, d MMM yyyy  HH:mm', 'es_ES');
  static DateFormat _short() => DateFormat('EEE, d MMM HH:mm', 'es_ES');

  Future<void> _pick(
    BuildContext context,
    DateTime initial,
    ValueChanged<DateTime> apply,
  ) async {
    final picked = await AppDateTimeSheet.pick(context, initial: initial);
    if (picked != null) apply(picked);
  }

  Widget _dateField(
    BuildContext context, {
    required String name,
    required String label,
    required DateTime initialValue,
  }) {
    return FormBuilderField<DateTime>(
      name: name,
      initialValue: initialValue,
      builder:
          (field) => GroupedLinkRow(
            label: label,
            value: _full().format(field.value ?? DateTime.now()),
            onTap:
                () => _pick(
                  context,
                  field.value ?? DateTime.now(),
                  field.didChange,
                ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final base = initialDate ?? DateTime.now();
    return Column(
      children: [
        GroupedSection(
          children: [
            const GroupedHeaderRow(
              title: 'Sesión Inicial',
              icon: CupertinoIcons.clock_fill,
            ),
            const GroupedDivider(),
            _dateField(
              context,
              name: 'fecha_inicio',
              label: 'Empieza',
              initialValue: base,
            ),
            const GroupedDivider(),
            _dateField(
              context,
              name: 'fecha_fin',
              label: 'Termina',
              initialValue: base.add(kDuracionSesionDefault),
            ),
          ],
        ),
        if (additional.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          const AppSectionHeader(
            'SESIONES ADICIONALES',
            padding: EdgeInsets.only(
              left: AppSpacing.xl,
              bottom: AppSpacing.sm,
            ),
          ),
          for (var i = 0; i < additional.length; i++)
            Padding(
              key: ValueKey(additional[i].key),
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: GroupedSection(
                children: [
                  GroupedHeaderRow(
                    title: 'Sesión ${i + 2}',
                    onRemove: () => onRemove(additional[i]),
                  ),
                  const GroupedDivider(),
                  GroupedLinkRow(
                    label: 'Empieza',
                    value: _short().format(additional[i].inicio),
                    onTap:
                        () => _pick(context, additional[i].inicio, (val) {
                          final d = additional[i];
                          d.inicio = val;
                          if (!d.fin.isAfter(val)) {
                            d.fin = val.add(kDuracionSesionDefault);
                          }
                          onChanged();
                        }),
                  ),
                  const GroupedDivider(),
                  GroupedLinkRow(
                    label: 'Termina',
                    value: _short().format(additional[i].fin),
                    onTap:
                        () => _pick(context, additional[i].fin, (val) {
                          additional[i].fin = val;
                          onChanged();
                        }),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.xl),
        AppButton.primary(
          icon: CupertinoIcons.add,
          label: 'Agregar Sesión',
          onPressed: () {
            final form = FormBuilder.of(context);
            final inicio = form?.fields['fecha_inicio']?.value as DateTime?;
            onAdd(inicio ?? initialDate ?? DateTime.now());
          },
        ),
      ],
    );
  }
}
