import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/presentation/widgets/app_selector_field.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/domain/patient_prefill.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

const _sexos = ['Masculino', 'Femenino', 'Otro'];

/// Campos de datos del paciente, los mismos al crear y al editar. Con
/// [initial] (edición) se precargan y el expediente propio no cuenta como
/// repetido. Debe estar dentro de un `FormBuilder`.
class PatientFormFields extends ConsumerWidget {
  const PatientFormFields({super.key, this.initial, this.prefill});

  final Patient? initial;

  /// Datos de partida de un paciente nuevo (p. ej. al convertir un prepaciente).
  final PatientPrefill? prefill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Se observa para que la lista esté cargada al comprobar duplicados.
    final existing = ref.watch(patientsProvider).asData?.value ?? const [];
    final ownId = initial?.idExpediente;

    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Requerido' : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader('Datos Generales'),
        AppTextField.singleLine(
          name: 'id_expediente',
          label:
              initial == null
                  ? 'No. Expediente *'
                  : 'No. Expediente (Ten cuidado al editar)',
          initialValue: ownId,
          maxLength: kMaxIdExpediente,
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Requerido';
            final id = val.trim();
            if (id != ownId && existing.any((p) => p.idExpediente == id)) {
              return 'El expediente ya existe';
            }
            return null;
          },
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField.singleLine(
          name: 'nombre',
          label: 'Nombre(s) *',
          initialValue: initial?.nombre ?? prefill?.nombre,
          maxLength: kMaxNombrePaciente,
          validator: required,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: AppTextField.singleLine(
                name: 'primer_apellido',
                label: 'Primer Apellido *',
                initialValue: initial?.primerApellido,
                maxLength: kMaxNombrePaciente,
                validator: required,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField.singleLine(
                name: 'segundo_apellido',
                label: 'Segundo Apellido',
                initialValue: initial?.segundoApellido,
                maxLength: kMaxNombrePaciente,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField.number(
          name: 'edad',
          label: 'Edad *',
          initialValue: initial?.edad.toString(),
          validator: FormBuilderValidators.compose([
            required,
            FormBuilderValidators.integer(
              errorText: 'Debe ser un número entero',
            ),
            FormBuilderValidators.min(
              kEdadMinPaciente,
              errorText: 'Edad no válida',
            ),
            FormBuilderValidators.max(
              kEdadMaxPaciente,
              errorText: 'Edad no válida',
            ),
          ]),
        ),
        const SizedBox(height: AppSpacing.md),
        AppSelectorField<String>(
          name: 'sexo',
          label: 'Sexo *',
          icon: Icons.wc,
          options: _sexos,
          labelOf: (s) => s,
          initialValue: _sexos.contains(initial?.sexo) ? initial!.sexo : null,
          validator: (v) => v == null ? 'Requerido' : null,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField.phone(
          name: 'telefono',
          label: 'Teléfono',
          initialValue: initial?.telefono ?? prefill?.telefono,
          maxLength: 10,
          // Opcional: vacío es válido.
          validator: (v) {
            if (v == null || v.trim().isEmpty) return null;
            return FormBuilderValidators.compose([
              FormBuilderValidators.match(
                RegExp(r'^\d*$'),
                errorText: 'Solo números permitidos',
              ),
              FormBuilderValidators.maxLength(
                10,
                errorText: 'Máximo 10 dígitos',
              ),
            ])(v);
          },
        ),
        const AppSectionHeader('Información Médica'),
        AppTextField.singleLine(
          name: 'padecimiento_relevante',
          label: 'Padecimiento (Breve)',
          initialValue: initial?.padecimientoRelevante,
          maxLength: 30,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField.multiline(
          name: 'informacion_adicional',
          label: 'Información Detallada',
          initialValue:
              initial?.informacionAdicional ?? prefill?.informacionAdicional,
          maxLines: 5,
          minLines: 3,
        ),
      ],
    );
  }
}
