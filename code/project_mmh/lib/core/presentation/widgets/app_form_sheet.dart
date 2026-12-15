import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';

/// Hoja de formulario única para agregar o editar algo corto (un periodo, una
/// clínica, un objetivo…): título, campos, Cancelar/Guardar y, si se pide,
/// Eliminar con confirmación. Valida antes de enviar; si `onSubmit` falla, la
/// hoja sigue abierta con el aviso de error para reintentar; mientras guarda,
/// los botones están deshabilitados. Devuelve lo que devuelva `onSubmit`, o
/// `null` si se cancela.
/// Depende de: showAppSheet, showAppConfirm, AppButton, app_feedback.
Future<T?> showAppFormSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext) fields,
  required Future<T?> Function(Map<String, dynamic> values) onSubmit,
  Map<String, dynamic> initialValues = const {},
  String submitLabel = 'Guardar',
  Future<void> Function()? onDelete,
  String? deleteTitle,
  String? deleteMessage,
}) {
  return showAppSheet<T>(
    context,
    title: title,
    builder:
        (sheetContext) => _FormSheetBody<T>(
          fields: fields,
          onSubmit: onSubmit,
          initialValues: initialValues,
          submitLabel: submitLabel,
          onDelete: onDelete,
          deleteTitle: deleteTitle,
          deleteMessage: deleteMessage,
        ),
  );
}

class _FormSheetBody<T> extends StatefulWidget {
  const _FormSheetBody({
    required this.fields,
    required this.onSubmit,
    required this.initialValues,
    required this.submitLabel,
    this.onDelete,
    this.deleteTitle,
    this.deleteMessage,
  });

  final Widget Function(BuildContext) fields;
  final Future<T?> Function(Map<String, dynamic>) onSubmit;
  final Map<String, dynamic> initialValues;
  final String submitLabel;
  final Future<void> Function()? onDelete;
  final String? deleteTitle;
  final String? deleteMessage;

  @override
  State<_FormSheetBody<T>> createState() => _FormSheetBodyState<T>();
}

class _FormSheetBodyState<T> extends State<_FormSheetBody<T>> {
  final _formKey = GlobalKey<FormBuilderState>();
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    final form = _formKey.currentState;
    if (form == null || !form.saveAndValidate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final result = await widget.onSubmit(Map<String, dynamic>.of(form.value));
      if (mounted) navigator.pop(result);
    } catch (e, s) {
      showAppErrorOn(messenger, e, accion: 'guardar');
      debugPrintStack(stackTrace: s);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showAppConfirm(
      context,
      title: widget.deleteTitle ?? '¿Eliminar?',
      message: widget.deleteMessage,
      confirmLabel: 'Eliminar',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.onDelete!();
      if (mounted) navigator.pop();
    } catch (e) {
      showAppErrorOn(messenger, e, accion: 'eliminar');
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FormBuilder(
            key: _formKey,
            initialValue: widget.initialValues,
            child: widget.fields(context),
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              if (widget.onDelete != null)
                AppButton.text(
                  label: 'Eliminar',
                  onPressed: _busy ? null : _delete,
                ),
              const Spacer(),
              AppButton.text(
                label: 'Cancelar',
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppButton.primary(
                label: widget.submitLabel,
                loading: _busy,
                onPressed: _busy ? null : _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
