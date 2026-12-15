import 'package:flutter/material.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';

/// Credencial para abrir un respaldo: contraseña **o** clave de recuperación.
class RestoreCredentials {
  RestoreCredentials.password(String this.password) : recoveryKey = null;
  RestoreCredentials.recovery(RecoveryKey this.recoveryKey) : password = null;

  final String? password;
  final RecoveryKey? recoveryKey;
}

Future<RestoreCredentials?> showRestoreCredentialsSheet(BuildContext context) {
  return showAppSheet<RestoreCredentials>(
    context,
    title: 'Abrir respaldo',
    builder: (_) => const _RestoreCredentialsForm(),
  );
}

class _RestoreCredentialsForm extends StatefulWidget {
  const _RestoreCredentialsForm();

  @override
  State<_RestoreCredentialsForm> createState() =>
      _RestoreCredentialsFormState();
}

class _RestoreCredentialsFormState extends State<_RestoreCredentialsForm> {
  final _controller = TextEditingController();
  bool _useRecovery = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (_useRecovery) {
      final key = RecoveryKey.tryParse(text);
      if (key == null) {
        setState(() => _error = 'La clave no es válida');
        return;
      }
      Navigator.of(context).pop(RestoreCredentials.recovery(key));
    } else {
      if (_controller.text.isEmpty) {
        setState(() => _error = 'Escribe la contraseña');
        return;
      }
      Navigator.of(context).pop(RestoreCredentials.password(_controller.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _useRecovery
                ? 'Escribe la clave de recuperación que guardaste.'
                : 'Escribe la contraseña con la que creaste el respaldo.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            obscureText: !_useRecovery,
            textCapitalization:
                _useRecovery
                    ? TextCapitalization.characters
                    : TextCapitalization.none,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: _useRecovery ? 'Clave de recuperación' : 'Contraseña',
              errorText: _error,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton.text(
            label:
                _useRecovery ? 'Usar contraseña' : 'Usar clave de recuperación',
            onPressed:
                () => setState(() {
                  _useRecovery = !_useRecovery;
                  _controller.clear();
                  _error = null;
                }),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton.primary(label: 'Continuar', onPressed: _submit),
        ],
      ),
    );
  }
}
