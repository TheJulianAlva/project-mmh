import 'package:flutter/material.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';

/// Aviso informativo de un solo botón ("OK"), para decirle al usuario por qué
/// algo no se puede hacer (p. ej. un límite). Para preguntar algo, usa
/// `showAppConfirm`.
/// Depende de: AppButton, dialogTheme.
Future<void> showAppNotice(
  BuildContext context, {
  required String title,
  required String message,
  String buttonLabel = 'OK',
}) {
  return showDialog<void>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actionsPadding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          actions: [
            AppButton.primary(
              label: buttonLabel,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
  );
}
