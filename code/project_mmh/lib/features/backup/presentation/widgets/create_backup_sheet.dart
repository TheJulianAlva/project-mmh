import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_switch.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';

typedef CreateBackupRequest = ({String password, bool includeImages});

/// Pide la contraseña del respaldo y si se incluyen las imágenes.
Future<CreateBackupRequest?> showCreateBackupSheet(BuildContext context) {
  return showAppSheet<CreateBackupRequest>(
    context,
    title: 'Crear respaldo',
    builder: (_) => const _CreateBackupForm(),
  );
}

class _CreateBackupForm extends StatefulWidget {
  const _CreateBackupForm();

  @override
  State<_CreateBackupForm> createState() => _CreateBackupFormState();
}

class _CreateBackupFormState extends State<_CreateBackupForm> {
  final _formKey = GlobalKey<FormBuilderState>();
  bool _includeImages = true;

  void _submit() {
    if (_formKey.currentState?.saveAndValidate() ?? false) {
      final values = _formKey.currentState!.value;
      Navigator.of(context).pop((
        password: values['password'] as String,
        includeImages: _includeImages,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Elige una contraseña para proteger el archivo. '
            'La necesitarás para restaurarlo.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          FormBuilder(
            key: _formKey,
            child: Column(
              children: [
                AppTextField.password(
                  name: 'password',
                  label: 'Contraseña',
                  validator:
                      (v) =>
                          (v == null || v.length < 8)
                              ? 'Mínimo 8 caracteres'
                              : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField.password(
                  name: 'confirm',
                  label: 'Confirmar contraseña',
                  validator:
                      (v) =>
                          v != _formKey.currentState?.fields['password']?.value
                              ? 'Las contraseñas no coinciden'
                              : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text('Incluir imágenes', style: textTheme.titleSmall),
              ),
              AppSwitch(
                value: _includeImages,
                onChanged: (v) => setState(() => _includeImages = v),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _includeImages
                ? 'Completo: expedientes, odontogramas y las fotos y '
                    'radiografías. Puede pesar bastante.'
                : 'Ligero: solo los datos, sin fotos ni radiografías. Pesa '
                    'poco y es fácil de enviar por correo o chat.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.primary(label: 'Continuar', onPressed: _submit),
        ],
      ),
    );
  }
}
