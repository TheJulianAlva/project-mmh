import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_selector_field.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/utils/validators.dart';
import 'package:project_mmh/features/agenda/domain/tratamiento.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/objetivos_providers.dart';
import 'package:project_mmh/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

/// Hoja para editar un tratamiento: paciente, clínica, objetivo y nombre.
Future<void> showTreatmentEditSheet(
  BuildContext context,
  WidgetRef ref,
  Tratamiento tratamiento,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showAppFormSheet<bool>(
    context,
    title: 'Editar tratamiento',
    initialValues: {'nombre_tratamiento': tratamiento.nombreTratamiento},
    fields: (_) => _TreatmentFields(tratamiento: tratamiento),
    onSubmit: (values) async {
      final clinica = values['clinica'] as Clinica;
      final objetivo = values['objetivo_${clinica.idClinica}'] as Objetivo?;
      final updated = tratamiento.copyWith(
        idExpediente: (values['paciente'] as Patient).idExpediente,
        idClinica: clinica.idClinica!,
        idObjetivo: objetivo?.idObjetivo,
        nombreTratamiento: (values['nombre_tratamiento'] as String).trim(),
      );
      await ref.read(agendaRepositoryProvider).updateTratamiento(updated);

      ref.invalidate(tratamientoByIdProvider(tratamiento.idTratamiento!));
      ref.invalidate(allTratamientosRichProvider);
      // updateTratamiento puede recalcular el progreso de los objetivos si se
      // reasignó la clínica u objetivo del tratamiento.
      ref.invalidate(dashboardStatsProvider);
      ref.invalidate(objetivosByClinicaProvider(updated.idClinica));
      if (tratamiento.idClinica != updated.idClinica) {
        ref.invalidate(objetivosByClinicaProvider(tratamiento.idClinica));
      }
      return true;
    },
  );
  if (saved == true) showAppSuccessOn(messenger, 'Tratamiento actualizado');
}

class _TreatmentFields extends ConsumerStatefulWidget {
  const _TreatmentFields({required this.tratamiento});

  final Tratamiento tratamiento;

  @override
  ConsumerState<_TreatmentFields> createState() => _TreatmentFieldsState();
}

class _TreatmentFieldsState extends ConsumerState<_TreatmentFields> {
  late int _clinicaId = widget.tratamiento.idClinica;

  /// El objetivo guardado solo se propone mientras no se cambie de clínica.
  bool get _sameClinic => _clinicaId == widget.tratamiento.idClinica;

  void _setName(String name) =>
      FormBuilder.of(context)?.fields['nombre_tratamiento']?.didChange(name);

  Widget _patient() {
    final patients = ref.watch(patientsProvider).valueOrNull;
    final selected =
        patients
            ?.where((p) => p.idExpediente == widget.tratamiento.idExpediente)
            .firstOrNull;
    return AppSelectorField<Patient>(
      // Se recrea al cargar la lista para mostrar al paciente actual.
      key: ValueKey('paciente_${patients != null}'),
      name: 'paciente',
      label: 'Paciente',
      icon: CupertinoIcons.person_fill,
      options: patients ?? const [],
      labelOf: (p) => '${p.nombre} ${p.primerApellido}',
      sublabelOf: (p) => p.idExpediente,
      initialValue: selected,
      searchable: true,
      validator:
          (p) =>
              requiredValue(p, message: 'Seleccione un paciente de la lista'),
    );
  }

  Widget _clinica(List<Clinica> clinicas) {
    final selected =
        clinicas.where((c) => c.idClinica == _clinicaId).firstOrNull ??
        clinicas.firstOrNull;
    return AppSelectorField<Clinica>(
      name: 'clinica',
      label: 'Clínica',
      icon: CupertinoIcons.building_2_fill,
      options: clinicas,
      labelOf: (c) => c.nombreClinica,
      initialValue: selected,
      validator: requiredValue,
      onChanged: (c) {
        if (c != null) setState(() => _clinicaId = c.idClinica!);
      },
    );
  }

  Widget _objetivo(List<Objetivo> objetivos) {
    final selected =
        _sameClinic
            ? objetivos
                .where((o) => o.idObjetivo == widget.tratamiento.idObjetivo)
                .firstOrNull
            : null;
    return AppSelectorField<Objetivo>(
      // Un campo nuevo por clínica: FormBuilder devuelve el valor anterior a un
      // campo con el mismo nombre.
      key: ValueKey('objetivo_$_clinicaId'),
      name: 'objetivo_$_clinicaId',
      label: 'Objetivo',
      icon: CupertinoIcons.scope,
      options: objetivos,
      labelOf: (o) => '${o.nombreTratamiento} (Meta: ${o.cantidadMeta})',
      initialValue: selected,
      noneLabel: 'Ninguno (Personalizado)',
      onChanged: (o) {
        if (o != null) _setName(o.nombreTratamiento);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final clinicas = ref.watch(clinicasProvider);
    final objetivos = ref.watch(objetivosByClinicaProvider(_clinicaId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _patient(),
        const SizedBox(height: AppSpacing.md),
        clinicas.when(
          data: _clinica,
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const Text('No se pudieron cargar las clínicas.'),
        ),
        const SizedBox(height: AppSpacing.md),
        objetivos.when(
          data: _objetivo,
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const Text('No se pudieron cargar los objetivos.'),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField.singleLine(
          name: 'nombre_tratamiento',
          label: 'Nombre del Tratamiento',
          maxLength: kMaxNombreTratamiento,
          validator: requiredText,
        ),
      ],
    );
  }
}
