import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_radii.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';

/// Bloque de filas agrupadas, al estilo de los ajustes de iOS: fondo de
/// superficie con esquinas redondeadas y filas separadas por [GroupedDivider].
class GroupedSection extends StatelessWidget {
  const GroupedSection({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: AppRadii.mdAll,
      ),
      child: Column(children: children),
    );
  }
}

/// Separador entre filas de un [GroupedSection], alineado con el texto de las
/// filas que llevan icono.
class GroupedDivider extends StatelessWidget {
  const GroupedDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 50,
      color: Theme.of(
        context,
      ).dividerColor.withValues(alpha: AppOpacity.subtle),
    );
  }
}

/// Fila "etiqueta … valor" que abre un selector de fecha u otra acción.
class GroupedLinkRow extends StatelessWidget {
  const GroupedLinkRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            // Sangría para alinear con las filas que llevan icono.
            const SizedBox(width: 34),
            Text(label, style: theme.textTheme.bodyLarge),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Encabezado de un [GroupedSection] ("Tratamiento 2", "Sesión inicial"), con
/// icono opcional y, si se da [onRemove], un botón para quitar el bloque.
class GroupedHeaderRow extends StatelessWidget {
  const GroupedHeaderRow({
    super.key,
    required this.title,
    this.icon,
    this.onRemove,
  });

  final String title;
  final IconData? icon;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (onRemove != null)
            GestureDetector(
              onTap: onRemove,
              child: Icon(
                CupertinoIcons.trash,
                color: theme.colorScheme.error,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}

/// Fila de un solo mensaje centrado (cargando, error o deshabilitado).
class GroupedMessageRow extends StatelessWidget {
  const GroupedMessageRow(this.message, {super.key, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: Text(
          message,
          style: TextStyle(
            color: isError ? theme.colorScheme.error : theme.disabledColor,
          ),
        ),
      ),
    );
  }
}
