import 'package:flutter/material.dart';
import 'package:project_mmh/core/presentation/widgets/app_image_strip.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';

/// Abre el visor de fotos a pantalla completa, en la foto [initial].
Future<void> showAppImageViewer(
  BuildContext context,
  List<AppImageSource> images, {
  int initial = 0,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => AppImageViewer(images: images, initial: initial),
  ),
);

/// Visor de fotos: se pasa entre ellas con el dedo, se amplían pellizcando y
/// el contador dice en cuál va ("2 / 4").
class AppImageViewer extends StatefulWidget {
  const AppImageViewer({super.key, required this.images, this.initial = 0});

  final List<AppImageSource> images;
  final int initial;

  @override
  State<AppImageViewer> createState() => _AppImageViewerState();
}

class _AppImageViewerState extends State<AppImageViewer> {
  late final PageController _controller = PageController(
    initialPage: widget.initial,
  );
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.scrim,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.images.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder:
                (_, i) => InteractiveViewer(
                  maxScale: 5,
                  child: Center(
                    child: Image.file(
                      widget.images[i].file,
                      fit: BoxFit.contain,
                      errorBuilder:
                          (_, __, ___) => Icon(
                            Icons.broken_image_outlined,
                            color: scheme.onInverseSurface,
                            size: 48,
                          ),
                    ),
                  ),
                ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: Icon(Icons.close, color: scheme.onInverseSurface),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  Text(
                    '${_index + 1} / ${widget.images.length}',
                    style: AppText.body.copyWith(
                      color: scheme.onInverseSurface,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
