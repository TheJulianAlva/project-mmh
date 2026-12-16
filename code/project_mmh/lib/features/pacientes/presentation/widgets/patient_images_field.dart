import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/services/image_service.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

/// Estado de las fotografías de un paciente mientras se edita: nada toca el
/// disco hasta guardar.
class PatientImagesState {
  const PatientImagesState({
    this.added = const [],
    this.kept = const [],
    this.removed = const [],
  });

  /// Fotos elegidas ahora, aún sin copiar a la carpeta de la app.
  final List<XFile> added;

  /// Rutas ya guardadas que se conservan.
  final List<String> kept;

  /// Rutas ya guardadas que se borrarán del disco al guardar.
  final List<String> removed;
}

/// Sección "Fotografías" del formulario de paciente: tomar o elegir fotos,
/// verlas y quitarlas. Avisa a [AppFormScreen] de cada cambio.
class PatientImagesField extends ConsumerStatefulWidget {
  const PatientImagesField({
    super.key,
    required this.existing,
    required this.onChanged,
    this.initialAdded = const [],
  });

  /// Rutas ya guardadas del paciente (vacío al crear).
  final List<String> existing;
  final ValueChanged<PatientImagesState> onChanged;

  /// Fotos que ya se presentan como agregadas al abrir (p. ej. las de un
  /// prepaciente que se convierte).
  final List<XFile> initialAdded;

  @override
  ConsumerState<PatientImagesField> createState() => _PatientImagesFieldState();
}

class _PatientImagesFieldState extends ConsumerState<PatientImagesField> {
  late final List<String> _kept = List.of(widget.existing);
  final List<String> _removed = [];
  late final List<XFile> _added = List.of(widget.initialAdded);

  void _emit() {
    widget.onChanged(
      PatientImagesState(
        added: List.of(_added),
        kept: List.of(_kept),
        removed: List.of(_removed),
      ),
    );
    AppFormScope.of(context).markChanged();
  }

  Future<void> _pick(ImageSource source) async {
    final image = await ref.read(imageServiceProvider).pickImage(source);
    if (image == null || !mounted) return;
    setState(() => _added.add(image));
    _emit();
  }

  void _removeKept(int index) {
    setState(() => _removed.add(_kept.removeAt(index)));
    _emit();
  }

  void _removeAdded(int index) {
    setState(() => _added.removeAt(index));
    _emit();
  }

  Widget _thumb(Widget image, VoidCallback onRemove) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.md),
      child: Stack(
        fit: StackFit.expand,
        children: [
          image,
          Positioned(
            right: AppSpacing.xs,
            top: AppSpacing.xs,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: scheme.error,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.close, color: scheme.onError, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final broken = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: const Icon(Icons.broken_image_outlined),
    );
    final thumbs = <Widget>[
      for (var i = 0; i < _kept.length; i++)
        _thumb(
          Image.file(
            ImageService.resolveFile(_kept[i]),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => broken,
          ),
          () => _removeKept(i),
        ),
      for (var i = 0; i < _added.length; i++)
        _thumb(
          Image.file(
            File(_added[i].path),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => broken,
          ),
          () => _removeAdded(i),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader('Fotografías'),
        Row(
          children: [
            Expanded(
              child: AppButton.secondary(
                label: 'Cámara',
                icon: Icons.camera_alt,
                onPressed: () => _pick(ImageSource.camera),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppButton.secondary(
                label: 'Galería',
                icon: Icons.photo_library,
                onPressed: () => _pick(ImageSource.gallery),
              ),
            ),
          ],
        ),
        if (thumbs.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
            children: thumbs,
          ),
        ],
      ],
    );
  }
}
