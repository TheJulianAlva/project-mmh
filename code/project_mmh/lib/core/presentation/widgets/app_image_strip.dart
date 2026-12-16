import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_image_viewer.dart';
import 'package:project_mmh/core/services/image_service.dart';
import 'package:project_mmh/core/theme/app_radii.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';

/// De dónde sale una foto: ya guardada en la app (ruta relativa) o recién
/// elegida y aún en su ubicación original.
class AppImageSource {
  const AppImageSource.stored(String this.path) : picked = null;
  const AppImageSource.picked(XFile this.picked) : path = null;

  final String? path;
  final XFile? picked;

  File get file =>
      picked != null ? File(picked!.path) : ImageService.resolveFile(path!);
}

/// Tira de miniaturas con botones para agregar (cámara/galería) y una X por
/// foto que pide confirmación antes de borrar. Al llegar a [max] deja de
/// ofrecer agregar. Tocar una miniatura abre [onOpen] o, si falta, el visor.
/// Depende de: AppButton, showAppConfirm, showAppImageViewer.
class AppImageStrip extends StatelessWidget {
  const AppImageStrip({
    super.key,
    required this.images,
    required this.max,
    required this.onAdd,
    required this.onRemove,
    this.onOpen,
    this.hint,
  });

  final List<AppImageSource> images;
  final int max;
  final ValueChanged<ImageSource> onAdd;
  final ValueChanged<int> onRemove;
  final ValueChanged<int>? onOpen;
  final String? hint;

  Future<void> _confirmRemove(BuildContext context, int index) async {
    final ok = await showAppConfirm(
      context,
      title: '¿Borrar esta foto?',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (ok) onRemove(index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final broken = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: const Icon(Icons.broken_image_outlined),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (images.length < max)
          Row(
            children: [
              Expanded(
                child: AppButton.secondary(
                  label: 'Cámara',
                  icon: Icons.camera_alt,
                  onPressed: () => onAdd(ImageSource.camera),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: AppButton.secondary(
                  label: 'Galería',
                  icon: Icons.photo_library,
                  onPressed: () => onAdd(ImageSource.gallery),
                ),
              ),
            ],
          ),
        if (hint != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            hint!,
            style: AppText.caption.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        if (images.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < images.length; i++)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        onTap:
                            () =>
                                onOpen != null
                                    ? onOpen!(i)
                                    : showAppImageViewer(
                                      context,
                                      images,
                                      initial: i,
                                    ),
                        child: Image.file(
                          images[i].file,
                          fit: BoxFit.cover,
                          cacheWidth: 400,
                          errorBuilder: (_, __, ___) => broken,
                        ),
                      ),
                      Positioned(
                        right: AppSpacing.xs,
                        top: AppSpacing.xs,
                        child: GestureDetector(
                          onTap: () => _confirmRemove(context, i),
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: scheme.error,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close,
                              color: scheme.onError,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
