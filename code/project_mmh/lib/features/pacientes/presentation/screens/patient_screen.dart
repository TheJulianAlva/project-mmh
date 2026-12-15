import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/pacientes/application/patient_saver.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import 'package:project_mmh/features/pacientes/presentation/widgets/patient_form_fields.dart';
import 'package:project_mmh/features/pacientes/presentation/widgets/patient_images_field.dart';

/// Crear (`patientId` nulo) y editar un paciente son la misma pantalla. Se
/// guarda con el botón "Guardar" (un paciente exige datos obligatorios, así que
/// no se autoguarda).
class PatientScreen extends ConsumerStatefulWidget {
  const PatientScreen({super.key, this.patientId});

  final String? patientId;

  @override
  ConsumerState<PatientScreen> createState() => _PatientScreenState();
}

class _PatientScreenState extends ConsumerState<PatientScreen> {
  final _formKey = GlobalKey<FormBuilderState>();

  /// El paciente tal como estaba al abrir (nulo al crear). Se siembra una sola
  /// vez: el formulario no debe reiniciarse si el proveedor se recarga.
  Patient? _original;
  bool _seeded = false;
  PatientImagesState _images = const PatientImagesState();

  Future<void> _save(Map<String, dynamic> values) async {
    final saver = PatientSaver(
      notifier: ref.read(patientsProvider.notifier),
      images: ref.read(imageServiceProvider),
    );
    final draft = PatientDraft(
      values: values,
      added: _images.added,
      kept: _images.kept,
      removed: _images.removed,
    );
    final original = _original;
    if (original == null) {
      await saver.create(draft);
      if (mounted) context.pop();
      return;
    }
    final newId = await saver.update(original, draft);
    if (!mounted) return;
    if (newId != original.idExpediente) {
      context.go('/pacientes/$newId');
    } else {
      context.pop();
    }
  }

  Future<void> _delete() async {
    await ref
        .read(patientsProvider.notifier)
        .deletePatient(_original!.idExpediente);
    if (mounted) context.go('/pacientes');
  }

  Widget _form() {
    final original = _original;
    return AppFormScreen(
      title: original == null ? 'Nuevo Paciente' : 'Editar Paciente',
      formKey: _formKey,
      handlesNavigation: true,
      onSave: _save,
      onDelete: original == null ? null : _delete,
      deleteTitle: '¿Eliminar Paciente?',
      deleteMessage:
          'Esta acción eliminará al paciente de la lista. '
          'Si tiene tratamientos, estos se conservarán en el historial pero el '
          'paciente no será visible. Si fue un error de registro (sin '
          'tratamientos), se borrará permanentemente.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PatientFormFields(initial: original),
          const SizedBox(height: AppSpacing.md),
          PatientImagesField(
            existing: original?.imagenesPaths ?? const [],
            onChanged: (state) => _images = state,
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.patientId;
    if (id == null) return _form();
    return AppAsyncDetail<Patient>(
      value: ref.watch(patientByIdProvider(id)),
      title: 'Editar Paciente',
      notFoundMessage: 'Paciente no encontrado.',
      onRetry: () => ref.invalidate(patientByIdProvider(id)),
      builder: (context, patient) {
        if (!_seeded) {
          _seeded = true;
          _original = patient;
          _images = PatientImagesState(kept: List.of(patient.imagenesPaths));
        }
        return _form();
      },
    );
  }
}
