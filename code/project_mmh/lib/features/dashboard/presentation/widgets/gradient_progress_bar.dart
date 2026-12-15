import 'package:flutter/material.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_radii.dart';

/// Barra de progreso (0..1) con degradado que se anima al aparecer.
class GradientProgressBar extends StatelessWidget {
  final double progress;
  final Color color;

  const GradientProgressBar({
    super.key,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          height: 8,
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: AppOpacity.hairline),
            borderRadius: AppRadii.smAll,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return Container(
                  width: constraints.maxWidth * value,
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.smAll,
                    gradient: LinearGradient(
                      colors: [
                        color.withValues(alpha: AppOpacity.strong),
                        color,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

// ─── Period Picker ──────────────────────────────────────────────────────────────
